import 'dart:convert';
import 'dart:math' as math;

import '../model/model_service.dart';

/// Local-LLM post-processing: structured meeting analysis + Q&A.
class LlmService {
  /// Gemma 4 E2B on LiteRT has a **2048-token context shared between the
  /// prompt (prefill) and the generated text**. Feeding a whole meeting
  /// transcript leaves no room to answer: the model either truncates the
  /// JSON mid-string (observed: `"summary": the speaker argue...`) or the
  /// prefill overflows outright ("Prefill input length exceeds available
  /// state entries"). At ~4 characters per token these budgets keep the
  /// prefill small enough to leave generation capacity — long meetings are
  /// analyzed/Q&A'd over their opening (the full transcript is still saved
  /// and searchable). Bigger contexts arrive with custom models (Fase 6).
  static const int _kAnalysisTranscriptChars = 4000;

  /// Budget for the map-reduce FUSION input (the partial summaries): with
  /// ~12 sections (≈1 h of speech) at 3-5 bullets each it fits; longer
  /// meetings clamp the tail (hierarchical compression is a future
  /// improvement).
  static const int _kFusionSummaryChars = 3000;
  static const int _kQaContextChars = 3500;

  final ModelService _modelService = ModelService.instance;

  /// Analyze a transcript into title / summary / key points / action items /
  /// speaker roles / speaker segments. The model is prompted for strict
  /// JSON; [MeetingAnalysisParser] tolerates fences, prose around the JSON,
  /// shape drift and truncated output.
  ///
  /// Long meetings use **map-reduce**: the transcript is split into
  /// sentence-boundary sections, each section gets a short partial summary
  /// (every call fits the 2048-token window), and the final analysis is
  /// produced from the partials — the whole meeting is analyzed instead of
  /// just its opening. Short transcripts (≤ [_kAnalysisTranscriptChars])
  /// go through the direct single call, unchanged.
  Future<MeetingAnalysis> analyzeMeeting(String transcript) async {
    if (transcript.trim().isEmpty) {
      return MeetingAnalysis.empty();
    }

    if (!_modelService.hasModel) {
      throw Exception('LLM model not loaded');
    }

    final trimmed = transcript.trim();
    if (trimmed.length <= _kAnalysisTranscriptChars) {
      return _runAnalysis(_analysisPrompt('Transcript', trimmed));
    }

    // --- Map: one partial summary per section. ---
    final sections = _splitIntoSections(trimmed, _kAnalysisTranscriptChars);
    final partials = <String>[];
    for (final section in sections) {
      partials.add(await _summarizeSection(section));
    }

    // --- Reduce: the structured analysis over the partial summaries. ---
    final fused = partials
        .asMap()
        .entries
        .map((entry) => 'Section ${entry.key + 1}:\n${entry.value}')
        .join('\n\n');
    return _runAnalysis(
      _analysisPrompt(
        'Meeting section summaries (chronological)',
        _clampFromStart(fused, _kFusionSummaryChars),
      ),
    );
  }

  /// The structured-analysis prompt: [bodyLabel] names what [body] holds
  /// (a transcript, or the map-reduce section summaries) and drives the
  /// output language.
  String _analysisPrompt(String bodyLabel, String body) {
    return '''
You are a meeting-minutes assistant. Reply with ONLY a valid JSON object — no markdown fences, no extra text — exactly this shape:

{"title": "short meeting title (3-6 words)", "summary": "2-3 sentence executive summary", "keyPoints": ["short takeaway", "..."], "actionItems": ["Assignee: task (if none mentioned, just the task)", "..."], "speakers": [{"name": "Speaker 1", "role": "their role in the conversation"}], "speakerSegments": [{"speaker": "Speaker 1", "text": "what they said"}]}

Write the title, summary, keyPoints, actionItems, speaker names and roles in the SAME LANGUAGE as the $bodyLabel (only the JSON keys stay in English).

Cover the WHOLE $bodyLabel: the title, summary and keyPoints must reflect the beginning, the middle AND the end — do not focus only on the opening.

$bodyLabel:
$body
''';
  }

  /// Runs [prompt] in a fresh chat session and parses the structured
  /// analysis out of the response.
  Future<MeetingAnalysis> _runAnalysis(String prompt) async {
    // Fresh session: the prompt is self-contained, and accumulated
    // history would overflow the 2048-token window.
    final chat = await _modelService.freshChat();
    final response = StringBuffer();
    await for (final token in _modelService.sendMessageStream(chat, prompt)) {
      response.write(token);
    }

    return MeetingAnalysisParser.parse(response.toString());
  }

  /// One map step: a compact partial summary of a transcript section.
  Future<String> _summarizeSection(String section) async {
    final chat = await _modelService.freshChat();
    final prompt =
        '''
Summarize this meeting excerpt in 3-5 short bullet points (max 15 words each): decisions, action items with owners, key facts and numbers, and who argued what. Write in the excerpt's language. No preamble — just the bullets.

Excerpt:
$section
''';
    final response = StringBuffer();
    await for (final token in _modelService.sendMessageStream(chat, prompt)) {
      response.write(token);
    }
    final summary = response.toString().trim();
    return summary.isEmpty ? '(no content)' : summary;
  }

  /// Splits [transcript] into sections of at most [budget] characters,
  /// cutting at sentence boundaries (never mid-sentence unless a single
  /// sentence exceeds the budget).
  static List<String> _splitIntoSections(String transcript, int budget) {
    final sections = <String>[];
    var start = 0;
    while (start < transcript.length) {
      var end = math.min(start + budget, transcript.length);
      if (end < transcript.length) {
        // Look back to the nearest sentence end within the last 20% of
        // the section, so cuts land between sentences.
        final windowStart = start + (budget * 0.8).floor();
        var cut = -1;
        for (var i = end - 1; i >= windowStart; i--) {
          final char = transcript[i];
          if (char == '.' || char == '!' || char == '?' || char == '…') {
            cut = i + 1;
            break;
          }
        }
        if (cut > start) end = cut;
      }
      final section = transcript.substring(start, end).trim();
      if (section.isNotEmpty) sections.add(section);
      start = end;
    }
    return sections;
  }

  /// Answer a free-form question about a meeting, grounded in its transcript.
  Future<String> answerQuestion(String question, String meetingContext) async {
    if (!_modelService.hasModel) {
      throw Exception('LLM model not loaded');
    }

    // Last line of defense: the caller composes a compact context, but the
    // model's 2048-token window must never see more than this.
    final context = _clampFromStart(meetingContext, _kQaContextChars);
    final prompt =
        '''
You are answering questions about a meeting. Use only the information from the meeting context below.

Meeting Context:
$context

Question: $question

Answer rules:
- Write the answer in the SAME LANGUAGE as the question.
- Give a complete answer in 2-4 sentences: the direct answer first, then
  relevant context from the excerpts (who said it, why it matters, any
  numbers) when available.
- Some transcript excerpts are tagged with the minute they were spoken,
  like [~12]. When a sentence rests on a tagged excerpt, copy that tag
  exactly to the end of the sentence.
- Square brackets are ONLY for these minute tags, and only for tags that
  appear in the excerpts above. Never put words, labels or headings in
  square brackets. Never invent minute numbers. If no tag matches, write
  the sentence without any brackets.
''';

    // Fresh session: self-contained prompt (context + question); a shared
    // session would accumulate turns until the prefill overflows.
    final chat = await _modelService.freshChat();

    final response = StringBuffer();
    await for (final token in _modelService.sendMessageStream(chat, prompt)) {
      response.write(token);
    }

    return response.toString();
  }

  /// Keeps the first [budget] characters (a meeting's opening carries the
  /// topic and most of the signal) and marks the cut, so the model knows
  /// the text was shortened on purpose.
  static String _clampFromStart(String text, int budget) {
    final trimmed = text.trim();
    if (trimmed.length <= budget) return trimmed;
    return '${trimmed.substring(0, budget)}'
        '\n[... text truncated to fit the on-device model context ...]';
  }
}

/// Structured analysis result.
class MeetingAnalysis {
  final String title;
  final String summary;
  final List<String> keyPoints;
  final List<String> actionItems;
  final List<SpeakerRoleResult> speakers;
  final List<SpeakerSegmentResult> speakerSegments;

  const MeetingAnalysis({
    required this.title,
    required this.summary,
    required this.keyPoints,
    required this.actionItems,
    required this.speakers,
    required this.speakerSegments,
  });

  const MeetingAnalysis.empty()
    : title = '',
      summary = '',
      keyPoints = const [],
      actionItems = const [],
      speakers = const [],
      speakerSegments = const [];
}

/// One speaker and their role in the conversation, as produced by the LLM.
class SpeakerRoleResult {
  final String name;
  final String role;

  const SpeakerRoleResult({required this.name, required this.role});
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
      // The model may have truncated the JSON mid-string (tight context
      // budget) — rescue the fields that DID complete instead of losing
      // the whole analysis to a raw excerpt of the broken text.
      final salvaged = _salvageFields(trimmed);
      if (salvaged != null) return salvaged;
      return MeetingAnalysis(
        title: '',
        summary: _excerpt(trimmed),
        keyPoints: const [],
        actionItems: const [],
        speakers: const [],
        speakerSegments: const [],
      );
    }

    return MeetingAnalysis(
      title: _coerceString(json['title']) ?? '',
      summary: _coerceString(json['summary']) ?? _excerpt(trimmed),
      keyPoints: _coerceStringList(json['keyPoints']),
      actionItems: _coerceActionItems(json['actionItems']),
      speakers: _coerceSpeakerRoles(json['speakers']),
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

  static List<SpeakerRoleResult> _coerceSpeakerRoles(Object? value) {
    if (value is! List) return const [];
    final results = <SpeakerRoleResult>[];
    for (final item in value) {
      if (item is Map) {
        final name =
            _coerceString(item['name']) ??
            _coerceString(item['speaker']) ??
            'Speaker';
        final role = _coerceString(item['role']) ?? '';
        results.add(SpeakerRoleResult(name: name, role: role));
      } else if (item is String && item.trim().isNotEmpty) {
        results.add(SpeakerRoleResult(name: item.trim(), role: ''));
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

  /// Field rescue from a truncated/malformed JSON object: extracts the
  /// fields that completed cleanly. Returns null when nothing of value
  /// survived (caller falls back to the excerpt).
  static MeetingAnalysis? _salvageFields(String raw) {
    final title = _salvageString(raw, 'title');
    final summary = _salvageString(raw, 'summary');
    if (title == null && summary == null) return null;
    return MeetingAnalysis(
      // Empty (not excerpt) on missing fields: the pipeline then falls
      // back to its own date-title / first-sentences summary, which reads
      // far better than raw JSON fragments.
      title: title ?? '',
      summary: summary ?? '',
      keyPoints: _salvageList(raw, 'keyPoints'),
      actionItems: _salvageList(raw, 'actionItems'),
      speakers: const [],
      speakerSegments: const [],
    );
  }

  /// A complete `"key": "value"` pair (escaped characters honored) — a
  /// value whose closing quote never arrived does not match.
  static String? _salvageString(String raw, String key) {
    final match = RegExp(
      '"$key"'
      r'\s*:\s*"((?:[^"\\]|\\.)*)"',
    ).firstMatch(raw);
    var value = match?.group(1)?.trim();
    if (value == null || value.isEmpty) return null;
    // jsonDecode is not available here (the whole point is that the JSON
    // is broken) — unescape the common cases by hand.
    value = value
        .replaceAll(r'\"', '"')
        .replaceAll(r'\\', '\\')
        .replaceAll(r'\n', '\n');
    return value;
  }

  /// Every complete string item inside a `"key": [...]` span, even when
  /// the array itself never closed.
  static List<String> _salvageList(String raw, String key) {
    final span = RegExp(
      '"$key"'
      r'\s*:\s*\[([\s\S]*?)(\]|$)',
    ).firstMatch(raw);
    if (span == null) return const [];
    return RegExp(r'"((?:[^"\\]|\\.)*)"')
        .allMatches(span.group(1) ?? '')
        .map((m) => m.group(1)?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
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
