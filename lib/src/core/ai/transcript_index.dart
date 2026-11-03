import 'dart:math' as math;

/// Lexical (BM25) retrieval index over a meeting transcript.
///
/// Splits the transcript into overlapping sentence-group chunks, scores
/// them against a question's tokens, and knows each chunk's approximate
/// MINUTE (proportional word position × the real audio duration). This is
/// the always-available retrieval layer — no model, no downloads. The
/// optional EmbeddingGemma embedder (EmbedderService) upgrades retrieval
/// to hybrid semantic search when installed.
///
/// Pure Dart, synchronous, cheap: an hour-long meeting (~7k words) builds
/// in milliseconds and is cached per meeting by the caller.
class TranscriptIndex {
  TranscriptIndex._(this._chunks, this._avgChunkLength, this._docFreq);

  /// Target chunk size, in words (sentences are never split).
  static const int _kChunkWords = 50;

  /// How many sentences overlap between neighboring chunks.
  static const int _kOverlapSentences = 1;

  /// BM25 parameters.
  static const double _k1 = 1.5;
  static const double _b = 0.75;

  final List<_Chunk> _chunks;
  final double _avgChunkLength;

  /// Document frequency per term (in how many chunks a term appears).
  final Map<String, int> _docFreq;

  /// Minimal Spanish + English stopwords — enough to keep question words
  /// ("who approved the budget" / "quién aprobó el presupuesto") from
  /// drowning in glue words.
  static const Set<String> _stopwords = {
    'de',
    'la',
    'el',
    'que',
    'y',
    'en',
    'un',
    'una',
    'del',
    'los',
    'las',
    'por',
    'con',
    'para',
    'es',
    'son',
    'se',
    'lo',
    'al',
    'ha',
    'han',
    'su',
    'sus',
    'me',
    'mi',
    'o',
    'u',
    'pero',
    'como',
    'más',
    'muy',
    'ya',
    'si',
    'the',
    'a',
    'an',
    'of',
    'and',
    'to',
    'in',
    'is',
    'are',
    'was',
    'were',
    'on',
    'at',
    'it',
    'this',
    'that',
    'for',
    'with',
    'as',
    'be',
    'been',
    'have',
    'has',
    'had',
    'do',
    'does',
    'did',
    'we',
    'you',
    'i',
    'he',
    'she',
    'they',
    'there',
    'here',
    'what',
    'which',
    'who',
    'when',
    'will',
  };

  /// Builds an index from [transcript]. [durationMs] is the REAL audio
  /// duration (from the recorded file) — chunk minutes are proportional
  /// positions scaled to it.
  factory TranscriptIndex.build(String transcript, {int durationMs = 0}) {
    final sentences = _splitSentences(transcript);
    final totalWords = _tokenize(transcript).length;

    // Group sentences into ~50-word chunks with 1-sentence overlap,
    // tracking each chunk's starting word position (for the minute).
    final chunks = <_Chunk>[];
    var sentenceIndex = 0;
    var wordCursor = 0;
    while (sentenceIndex < sentences.length) {
      var words = 0;
      final text = StringBuffer();
      final startWord = wordCursor;
      var consumed = 0;
      while (sentenceIndex + consumed < sentences.length &&
          (words < _kChunkWords || consumed == 0)) {
        final sentence = sentences[sentenceIndex + consumed];
        final sentenceWords = _tokenize(sentence).length;
        if (words > 0 && words + sentenceWords > _kChunkWords * 2) break;
        if (consumed > 0) text.write(' ');
        text.write(sentence);
        words += sentenceWords;
        consumed++;
      }
      final chunkText = text.toString();
      final minutes = durationMs <= 0
          ? 0
          : ((startWord / (totalWords == 0 ? 1 : totalWords)) *
                    (durationMs / 60000))
                .floor();
      chunks.add(
        _Chunk(text: chunkText, tokens: _tokenize(chunkText), minute: minutes),
      );
      // Advance: everything but the overlap sentences.
      wordCursor += _tokenize(
        sentences
            .skip(sentenceIndex)
            .take(consumed - _kOverlapSentences)
            .join(' '),
      ).length;
      sentenceIndex += consumed > _kOverlapSentences
          ? consumed - _kOverlapSentences
          : consumed;
    }

    final docFreq = <String, int>{};
    for (final chunk in chunks) {
      for (final term in chunk.tokens.toSet()) {
        docFreq[term] = (docFreq[term] ?? 0) + 1;
      }
    }
    final avg = chunks.isEmpty
        ? 0.0
        : chunks.map((c) => c.tokens.length).reduce((a, b) => a + b) /
              chunks.length;
    return TranscriptIndex._(chunks, avg, docFreq);
  }

  bool get isEmpty => _chunks.isEmpty;

  int get chunkCount => _chunks.length;

  /// Ranks chunks against [question] and returns the top [k] with their
  /// scores. Chunks scoring 0 (no shared term) are excluded.
  List<RetrievedChunk> query(String question, {int k = 5}) {
    if (_chunks.isEmpty) return const [];
    final queryTerms = _tokenize(question).toSet();
    if (queryTerms.isEmpty) return const [];

    final n = _chunks.length;
    final scored = <_ScoredChunk>[];
    for (var i = 0; i < n; i++) {
      final chunk = _chunks[i];
      // Term frequency within the chunk.
      final tf = <String, int>{};
      for (final token in chunk.tokens) {
        tf[token] = (tf[token] ?? 0) + 1;
      }
      var score = 0.0;
      final avgLength = _avgChunkLength <= 0 ? 1.0 : _avgChunkLength;
      for (final term in queryTerms) {
        final frequency = tf[term] ?? 0;
        if (frequency == 0) continue;
        final df = _docFreq[term] ?? 0;
        // BM25 IDF (always positive).
        final idf = math.log(1 + (n - df + 0.5) / (df + 0.5));
        final lengthNorm =
            _k1 * (1 - _b + _b * chunk.tokens.length / avgLength);
        score += idf * (frequency * (_k1 + 1)) / (frequency + lengthNorm);
      }
      if (score > 0) {
        scored.add(_ScoredChunk(rank: i, chunk: chunk, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored
        .take(k)
        .map(
          (s) => RetrievedChunk(
            text: s.chunk.text,
            minute: s.chunk.minute,
            score: s.score,
            rank: s.rank,
          ),
        )
        .toList();
  }

  /// The raw chunks in order (for semantic indexing by the embedder).
  List<String> chunkTexts() => _chunks.map((c) => c.text).toList();

  /// The approximate minute of each raw chunk, in order.
  List<int> chunkMinutes() => _chunks.map((c) => c.minute).toList();

  static List<String> _splitSentences(String transcript) {
    final normalized = transcript.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return const [];
    return normalized
        .split(RegExp(r'(?<=[.!?…])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static List<String> _tokenize(String text) {
    return RegExp(r"[a-záéíóúüñà-ÿ]+")
        .allMatches(text.toLowerCase())
        .map((m) => m.group(0)!)
        .where((word) => word.length > 1 && !_stopwords.contains(word))
        .toList();
  }
}

/// One retrieved transcript chunk with its relevance score and the
/// approximate minute it was spoken.
class RetrievedChunk {
  final String text;
  final int minute;
  final double score;

  /// Position of the chunk in the transcript (for rank fusion).
  final int rank;

  const RetrievedChunk({
    required this.text,
    required this.minute,
    required this.score,
    required this.rank,
  });
}

class _Chunk {
  final String text;
  final List<String> tokens;
  final int minute;

  const _Chunk({
    required this.text,
    required this.tokens,
    required this.minute,
  });
}

class _ScoredChunk {
  final int rank;
  final _Chunk chunk;
  final double score;

  const _ScoredChunk({
    required this.rank,
    required this.chunk,
    required this.score,
  });
}
