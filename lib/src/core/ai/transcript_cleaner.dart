/// Post-STT transcript cleanup: Whisper hallucination control.
///
/// On-device Whisper (base) hallucinates on silence and non-speech: it emits
/// non-verbal tags ([ Silence ], [Music], [BLANK_AUDIO], "(footsteps)",
/// "(speaking in foreign language)"…) and immediate repetition loops
/// ("the appropriate medication, the appropriate medication, …"). Both were
/// observed in real transcripts and pollute everything downstream — the LLM
/// analysis, the RAG chunks and the chat context.
///
/// This is a deterministic, offline pass run right after the chunk merge,
/// BEFORE the transcript is persisted. Pure Dart, no dependencies.
class TranscriptCleaner {
  TranscriptCleaner._();

  /// Cleans [transcript]: strips non-speech tags, collapses exact
  /// consecutive duplicate sentences and comma fragments (runs of 3+), and
  /// tidies whitespace. Legitimate 2x repeats (emphasis, "sí, sí") survive.
  static String clean(String transcript) {
    if (transcript.trim().isEmpty) return transcript;
    var text = _stripNonSpeechTags(transcript);
    text = _collapseLoops(text);
    return _tidyWhitespace(text);
  }

  /// Bracketed Whisper non-verbal outputs and parenthesized sound events.
  /// Case-insensitive; surrounding spaces collapse in [_tidyWhitespace].
  static final RegExp _nonSpeechTags = RegExp(
    r'\[\s*(?:silence|music(?:\s+in\s+background)?|blank_audio|laughter|'
    r'applause|cough|noise)\s*\]'
    r'|\(\s*(?:speaking\s+in\s+foreign\s+language|footsteps|laughter|'
    r'applause|cough|silence|music|noise|inhales|exhales|breathing|'
    r'keyboard\s+typing|wind|water|crying|sigh|clears\s+throat)\s*\)',
    caseSensitive: false,
  );

  static String _stripNonSpeechTags(String text) {
    return text.replaceAllMapped(_nonSpeechTags, (m) => ' ');
  }

  /// Collapses exact consecutive duplicates:
  /// - repeated SENTENCES ("X. X. X." → "X.")
  /// - repeated comma FRAGMENTS inside a sentence
  ///   ("A, A, A, B" → "A, B")
  /// A maximal run must reach 3 identical neighbors before anything is
  /// dropped — legitimate double repeats ("sí, sí") stay untouched. The LAST
  /// original of a collapsed run is kept: it carries the punctuation.
  static String _collapseLoops(String text) {
    final sentences = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .split(RegExp(r'(?<=[.!?…])\s+'));
    final normalized = sentences
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map((s) => (original: s, norm: _normalizeForCompare(s)))
        .where((s) => s.norm.isNotEmpty)
        .toList();
    final kept = <String>[];
    var i = 0;
    while (i < normalized.length) {
      var j = i;
      while (j + 1 < normalized.length &&
          normalized[j + 1].norm == normalized[i].norm) {
        j++;
      }
      kept.add(
        j - i + 1 >= 3
            ? normalized[j]
                  .original // collapsed run: last copy (punctuation)
            : normalized[i].original,
      );
      if (j - i + 1 < 3) {
        for (var k = i + 1; k <= j; k++) {
          kept.add(normalized[k].original);
        }
      }
      i = j + 1;
    }
    // Fragment-level loops need the sentence context — collapse per kept
    // sentence (a fragment run never spans the sentence split).
    return kept.map(_collapseFragmentLoops).join(' ');
  }

  /// Comma-fragment loop collapse inside one sentence, same maximal-run
  /// rule: runs of 3+ identical fragments collapse to their last copy.
  static String _collapseFragmentLoops(String sentence) {
    // Sentences without commas cannot have comma-fragment loops.
    if (!sentence.contains(',')) return sentence;
    final fragments = sentence
        .split(',')
        .map((f) => f.trim())
        .map((f) => (original: f, norm: _normalizeForCompare(f)))
        .where((f) => f.original.isNotEmpty && f.norm.isNotEmpty)
        .toList();
    if (fragments.isEmpty) return sentence;
    final kept = <String>[];
    var i = 0;
    while (i < fragments.length) {
      var j = i;
      while (j + 1 < fragments.length &&
          fragments[j + 1].norm == fragments[i].norm) {
        j++;
      }
      if (j - i + 1 >= 3) {
        kept.add(fragments[j].original);
      } else {
        for (var k = i; k <= j; k++) {
          kept.add(fragments[k].original);
        }
      }
      i = j + 1;
    }
    if (kept.length == 1) return kept.first;
    return kept.join(', ');
  }

  /// Lowercase, letters+digits only — punctuation/whitespace-insensitive
  /// comparison key.
  static String _normalizeForCompare(String text) {
    return text.toLowerCase().replaceAll(RegExp('[^a-z0-9áéíóúüñà-ÿ]'), '');
  }

  static String _tidyWhitespace(String text) {
    return text
        .replaceAll(RegExp(r'\s+([,.;:!?])'), r'$1')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'([,;])\s*([.!?])'), r'$2')
        // Whisper sometimes leaves a bare dangling function word at the very
        // end after the loop collapse ("…medication, the") — strip it.
        .replaceAll(
          RegExp(
            r'[,;]?\s+(the|a|an|and|of|to|de|la|el|los|las|y|que|en)$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }
}
