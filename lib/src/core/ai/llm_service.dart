import 'dart:convert';

import '../model/model_service.dart';

/// Local-LLM post-processing: structured meeting analysis + Q&A.
class LlmService {
  final ModelService _modelService = ModelService.instance;

  /// Analyze a transcript into summary / key points / action items / speaker
  /// segments. The model is prompted for strict JSON; [MeetingAnalysisParser]
  /// tolerates fences, prose around the JSON and shape drift.
  Future<MeetingAnalysis> analyzeMeeting(String transcript) async {
    if (transcript.trim().isEmpty) {
      return MeetingAnalysis.empty();
    }

    final chat = _modelService.chat;
    if (chat == null) {
      throw Exception('LLM model not loaded');
    }

    final prompt =
        '''
You are a meeting-minutes assistant. Analyze the transcript below and respond
with ONLY a valid JSON object — no markdown fences, no extra text — with
exactly this shape:

{
  "summary": "2-3 sentence executive summary",
  "keyPoints": ["short takeaway", "..."],
  "actionItems": ["Assignee: task (if no assignee is mentioned, just the task)", "..."],
  "speakerSegments": [{"speaker": "Speaker 1", "text": "what they said"}]
}

Transcript:
$transcript
''';

    final response = StringBuffer();
    await for (final token in _modelService.sendMessageStream(chat, prompt)) {
      response.write(token);
    }

    return MeetingAnalysisParser.parse(response.toString());
  }

  /// Answer a free-form question about a meeting, grounded in its transcript.
  Future<String> answerQuestion(String question, String meetingContext) async {
    if (!_modelService.hasModel) {
      throw Exception('LLM model not loaded');
    }

    final prompt =
        '''
You are answering questions about a meeting. Use only the information from the meeting context below.

Meeting Context:
$meetingContext

Question: $question

Answer concisely and accurately based only on the meeting context.
''';

    final chat = _modelService.chat;
    if (chat == null) {
      throw Exception('Chat not initialized');
    }

    final response = StringBuffer();
    await for (final token in _modelService.sendMessageStream(chat, prompt)) {
      response.write(token);
    }

    return response.toString();
  }
}

/// Structured analysis result.
class MeetingAnalysis {
  final String summary;
  final List<String> keyPoints;
  final List<String> actionItems;
  final List<SpeakerSegmentResult> speakerSegments;

  const MeetingAnalysis({
    required this.summary,
    required this.keyPoints,
    required this.actionItems,
    required this.speakerSegments,
  });

  const MeetingAnalysis.empty()
    : summary = '',
      keyPoints = const [],
      actionItems = const [],
      speakerSegments = const [];
}

/// One attributed speaker turn, as produced by the LLM.
class SpeakerSegmentResult {
  final String speaker;
  final String text;

  const SpeakerSegmentResult({required this.speaker, required this.text});
}

/// Tolerant parser for the LLM's analysis response.
///
/// Small local models frequently wrap JSON in code fences or add prose, and
/// may drift on field shapes (strings vs objects). The parser extracts the
/// outermost JSON object, coerces each field, and degrades gracefully: a
/// missing/broken field becomes empty, a totally unparseable response becomes
/// a summary excerpt so the pipeline still saves something useful.
class MeetingAnalysisParser {
  static MeetingAnalysis parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const MeetingAnalysis.empty();

    final Map<String, dynamic>? json = _decodeJson(trimmed);
    if (json == null) {
      return MeetingAnalysis(
        summary: _excerpt(trimmed),
        keyPoints: const [],
        actionItems: const [],
        speakerSegments: const [],
      );
    }

    return MeetingAnalysis(
      summary: _coerceString(json['summary']) ?? _excerpt(trimmed),
      keyPoints: _coerceStringList(json['keyPoints']),
      actionItems: _coerceActionItems(json['actionItems']),
      speakerSegments: _coerceSpeakerSegments(json['speakerSegments']),
    );
  }

  /// Decodes the first valid JSON object, ignoring fences and surrounding
  /// prose. Returns null when nothing decodes.
  static Map<String, dynamic>? _decodeJson(String raw) {
    var candidate = raw;

    // Prefer the content of a ``` / ```json fence when present.
    final fence = RegExp(
      r'```(?:json)?\s*([\s\S]*?)\s*```',
      caseSensitive: false,
    ).firstMatch(raw);
    if (fence != null) {
      candidate = fence.group(1) ?? candidate;
    }

    // Fall back to the outermost { … } span.
    final start = candidate.indexOf('{');
    final end = candidate.lastIndexOf('}');
    if (start >= 0 && end > start) {
      candidate = candidate.substring(start, end + 1);
    }

    try {
      final decoded = jsonDecode(candidate);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  static String? _coerceString(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }

  static List<String> _coerceStringList(Object? value) {
    if (value is! List) return const [];
    return value
        .map(_coerceListItem)
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .toList();
  }

  /// Accepts plain strings or objects carrying one of the common text keys.
  static String? _coerceListItem(Object? item) {
    if (item is String) return item.trim();
    if (item is Map) {
      for (final key in ['point', 'text', 'description', 'title', 'name']) {
        final value = _coerceString(item[key]);
        if (value != null) return value;
      }
    }
    return null;
  }

  static List<String> _coerceActionItems(Object? value) {
    if (value is! List) return const [];
    final results = <String>[];
    for (final item in value) {
      if (item is String) {
        if (item.trim().isNotEmpty) results.add(item.trim());
      } else if (item is Map) {
        final task =
            _coerceString(item['task']) ??
            _coerceString(item['description']) ??
            _coerceString(item['action']) ??
            _coerceString(item['text']);
        final assignee =
            _coerceString(item['assignee']) ?? _coerceString(item['owner']);
        if (task != null) {
          results.add(assignee != null ? '$assignee: $task' : task);
        }
      }
    }
    return results;
  }

  static List<SpeakerSegmentResult> _coerceSpeakerSegments(Object? value) {
    if (value is! List) return const [];
    final results = <SpeakerSegmentResult>[];
    for (final item in value) {
      if (item is Map) {
        final speaker =
            _coerceString(item['speaker']) ??
            _coerceString(item['name']) ??
            'Speaker';
        final text =
            _coerceString(item['text']) ?? _coerceString(item['content']);
        if (text != null) {
          results.add(SpeakerSegmentResult(speaker: speaker, text: text));
        }
      } else if (item is String && item.trim().isNotEmpty) {
        results.add(SpeakerSegmentResult(speaker: 'Speaker', text: item));
      }
    }
    return results;
  }

  /// Short prose excerpt used when the response is not JSON at all.
  static String _excerpt(String text) {
    final cleaned = text.replaceAll(RegExp(r'```[a-z]*'), '').trim();
    if (cleaned.length <= 320) return cleaned;
    final cut = cleaned.substring(0, 320);
    final lastStop = cut.lastIndexOf(RegExp(r'[.!?]\s'));
    return lastStop > 80 ? cut.substring(0, lastStop + 1) : '$cut…';
  }
}
