import 'dart:math' as math;

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import 'embedder_service.dart';
import 'transcript_index.dart';

/// Hybrid retrieval for meeting Q&A: BM25 lexical search always available,
/// upgraded with EmbeddingGemma semantic similarity when the embedder is
/// installed (reciprocal rank fusion). Per-meeting indexes are cached in
/// memory for the session — the semantic vectors are computed lazily on
/// the first question and reused afterwards.
class RetrievalService {
  RetrievalService._();

  static final RetrievalService instance = RetrievalService._();

  final _cache = <String, _MeetingRetrieval>{};

  /// How many chunks ride in the Q&A context.
  static const int _kTopK = 5;

  /// Reciprocal rank fusion constant.
  static const int _kRrfK = 60;

  /// The Q&A context: the distilled fields first (most signal per token),
  /// then the transcript chunks relevant to THIS question — each tagged
  /// with its approximate minute, e.g. `[~23] …`. The reasoning LLM's
  /// 2048-token window then holds exactly what the question needs instead
  /// of the transcript's opening.
  ///
  /// Falls back to the transcript's opening when nothing scores (short
  /// meetings, greetings, off-topic questions).
  Future<String> buildContext({
    required String cacheKey,
    required String question,
    required String transcript,
    required int durationMs,
    required String summary,
    required List<String> keyPoints,
    required List<String> actionItems,
  }) async {
    final buffer = StringBuffer();
    if (durationMs > 0) {
      // Grounds the minute tags: the model knows the valid range (a [~4]
      // tag means 4 minutes into a 7-minute meeting) and stops inventing
      // out-of-range citations.
      final minutes = (durationMs / 60000).round();
      buffer.writeln('The meeting lasted about $minutes minutes.');
    }
    if (summary.isNotEmpty) {
      buffer.writeln('Summary: $summary');
    }
    if (keyPoints.isNotEmpty) {
      buffer.writeln('Key points: ${keyPoints.join('; ')}');
    }
    if (actionItems.isNotEmpty) {
      buffer.writeln('Action items: ${actionItems.join('; ')}');
    }

    final relevant = await relevantChunks(
      cacheKey: cacheKey,
      question: question,
      transcript: transcript,
      durationMs: durationMs,
    );
    if (relevant.isNotEmpty) {
      buffer.writeln('Relevant transcript excerpts:');
      for (final chunk in relevant) {
        buffer.writeln('[~${chunk.minute}] ${chunk.text}');
      }
    } else if (transcript.trim().isNotEmpty) {
      buffer.writeln('Transcript (excerpt): $transcript');
    }
    return buffer.toString();
  }

  /// The chunks that answer [question], hybrid-ranked. Empty when nothing
  /// matches at all.
  Future<List<RetrievedChunk>> relevantChunks({
    required String cacheKey,
    required String question,
    required String transcript,
    required int durationMs,
  }) async {
    final trimmed = transcript.trim();
    if (trimmed.isEmpty) return const [];

    final retrieval = _cache.putIfAbsent(cacheKey, _MeetingRetrieval.new);
    retrieval.index ??= TranscriptIndex.build(trimmed, durationMs: durationMs);
    final index = retrieval.index!;
    if (index.isEmpty) return const [];

    final lexical = index.query(question, k: _kTopK);

    // Semantic layer — only when the optional embedder is installed. Note
    // it runs even when the LEXICAL ranking is empty: a paraphrased or
    // cross-language question shares no keyword with the transcript, and
    // that is exactly the case semantic search solves. Any embedder
    // hiccup degrades to whatever the lexical layer found.
    final embedderInstalled = await EmbedderService.instance.isInstalled();
    if (lexical.isEmpty && !embedderInstalled) return const [];

    if (embedderInstalled) {
      try {
        await _ensureVectors(retrieval, index);
        final vectors = retrieval.vectors;
        final queryVectors = await EmbedderService.instance.embedAll([
          question,
        ], taskType: TaskType.retrievalQuery);
        if (vectors != null && vectors.isNotEmpty && queryVectors.isNotEmpty) {
          final queryVector = queryVectors.first;
          // Cosine similarity per chunk.
          final similarities = List<double>.generate(vectors.length, (i) {
            return _cosine(queryVector, vectors[i]);
          });
          final semanticRanking = List<int>.generate(vectors.length, (i) => i)
            ..sort((a, b) => similarities[b].compareTo(similarities[a]));

          // Reciprocal rank fusion of both lists.
          final fused = <int, double>{};
          void addRanks(List<int> ranked) {
            for (var position = 0; position < ranked.length; position++) {
              final chunkIndex = ranked[position];
              fused[chunkIndex] =
                  (fused[chunkIndex] ?? 0) + 1 / (_kRrfK + position + 1);
            }
          }

          addRanks(semanticRanking);
          addRanks(lexical.map((c) => c.rank).toList());
          final texts = index.chunkTexts();
          final minutes = index.chunkMinutes();
          final top = fused.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          return top
              .take(_kTopK)
              .map(
                (entry) => RetrievedChunk(
                  text: texts[entry.key],
                  minute: minutes[entry.key],
                  score: entry.value,
                  rank: entry.key,
                ),
              )
              .toList();
        }
      } catch (_) {
        // Embedder failed to load/embed — lexical ranking stands.
      }
    }
    return lexical;
  }

  /// Drops every cached index (e.g. after a delete-all wipe).
  void clearCache() => _cache.clear();

  Future<void> _ensureVectors(
    _MeetingRetrieval retrieval,
    TranscriptIndex index,
  ) async {
    if (retrieval.vectors != null) return;
    final texts = index.chunkTexts();
    if (texts.isEmpty) {
      retrieval.vectors = const [];
      return;
    }
    retrieval.vectors = await EmbedderService.instance.embedAll(
      texts,
      taskType: TaskType.retrievalDocument,
    );
  }

  static double _cosine(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA == 0 || normB == 0) return 0;
    return dot / (math.sqrt(normA) * math.sqrt(normB));
  }
}

class _MeetingRetrieval {
  TranscriptIndex? index;
  List<List<double>>? vectors;
}
