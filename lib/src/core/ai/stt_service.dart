import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../audio/chunk_processor.dart';
import '../audio/wav_utils.dart';
import '../downloads/http_model_downloader.dart';
import '../downloads/stall_guard.dart';
import '../model/whisper_model_config.dart';

/// Speech-to-text with the local Whisper model (flutter_edge_ai_speech).
///
/// Pipeline: WAV file → raw PCM → 30 s overlapping chunks → per-chunk
/// [SpeechRecognizer.transcribe] → overlap-aware merge.
///
/// Singleton, like [ModelService]: `getActiveStt` hands out a process-wide
/// recognizer, so two instances would buy nothing.
class SttService {
  SttService._({ChunkProcessor? chunkProcessor})
    : _chunkProcessor = chunkProcessor ?? ChunkProcessor();

  static final SttService instance = SttService._();

  final ChunkProcessor _chunkProcessor;

  /// Whether the Whisper model file is already on disk.
  Future<bool> isInstalled() {
    return FlutterEdgeAi.isModelInstalled(kWhisperModel.modelFileName);
  }

  /// Download and activate the Whisper model + tokenizer.
  ///
  /// Idempotent: returns immediately when the model is already installed —
  /// which also protects an app-file (`fromFile`) install from ever being
  /// re-attempted over the network (that combination throws
  /// `ModelStorageException` in the package).
  ///
  /// The files are fetched with our own HTTP client — NOT
  /// background_downloader — because on iOS 18.4+/26 a downloader task can
  /// sit `enqueued` forever as the second download of a session (issue #529;
  /// verified: cancel + re-enqueue does not un-stick it). Installing from
  /// the downloaded files registers the model (`isInstalled` becomes true)
  /// and sets it active; the active model restores across app restarts.
  Future<void> install({
    void Function(int progress)? onModelProgress,
    void Function(int progress)? onTokenizerProgress,
  }) async {
    if (await isInstalled()) return;

    final modelsDir = await appModelsDirectory();
    final modelFile = File('${modelsDir.path}/${kWhisperModel.modelFileName}');
    final tokenizerFile = File(
      '${modelsDir.path}/${kWhisperModel.tokenizerFileName}',
    );

    await runInstallWithStallGuard(
      run: (touch, token) async {
        await downloadFileWithProgress(
          url: Uri.parse(kWhisperModel.modelUrl),
          destination: modelFile,
          touch: touch,
          cancelToken: token,
          onProgress: onModelProgress,
        );
        await downloadFileWithProgress(
          url: Uri.parse(kWhisperModel.tokenizerUrl),
          destination: tokenizerFile,
          touch: touch,
          cancelToken: token,
          onProgress: onTokenizerProgress,
        );
        touch(); // registration of local files stays inside the window
        return FlutterEdgeAi.installStt()
            .modelFromFile(modelFile.path)
            .tokenizerFromFile(tokenizerFile.path)
            .ofType(kWhisperModel.sttModelType)
            .install();
      },
    );
  }

  /// Transcribe a recorded 16 kHz mono 16-bit WAV meeting file.
  ///
  /// [language] is a bare lowercase Whisper code ('en', 'es', …). 'auto' is
  /// not a Whisper code — it maps to `null`, the model default. [onProgress]
  /// reports 0.0-1.0 as chunks complete.
  ///
  /// The recognizer is closed in `finally`: `close()` frees the ~150 MB
  /// native model, and the next call rebuilds it from the active spec.
  Future<String> transcribeAudio(
    String audioPath, {
    String language = 'auto',
    void Function(double progress)? onProgress,
  }) async {
    // 1. WAV → raw PCM (throws a clear FormatException on wrong format).
    final wavBytes = await File(audioPath).readAsBytes();
    final pcm = WavUtils.pcmFromWav(wavBytes);
    if (pcm.isEmpty) return '';

    // 2. 30 s windows with 5 s overlap — Whisper truncates beyond 30 s.
    final chunks = _chunkProcessor.chunkPcm(pcm);
    if (chunks.isEmpty) return '';

    // 3. Make sure the model is installed and active (idempotent), then
    //    transcribe every chunk.
    await install();
    final effectiveLanguage = _normalizeLanguage(language);
    final recognizer = await FlutterEdgeAi.getActiveStt(
      language: effectiveLanguage,
    );

    final transcripts = <String>[];
    try {
      for (var i = 0; i < chunks.length; i++) {
        final text = await recognizer.transcribe(
          chunks[i].data,
          language: effectiveLanguage,
        );
        final trimmed = text.trim();
        if (trimmed.isNotEmpty) transcripts.add(trimmed);
        onProgress?.call((i + 1) / chunks.length);
      }
    } finally {
      await recognizer.close();
    }

    // 4. Merge, dropping the duplicated 5 s overlap between neighbors.
    return _mergeTranscripts(transcripts);
  }

  /// Whisper codes are bare and lowercase ('en', 'de', …). 'auto' is not one
  /// — map it to null so the recognizer default ('en') applies. A malformed
  /// code is passed through: `getActiveStt` throws the informative
  /// ArgumentError.
  String? _normalizeLanguage(String language) {
    if (language.isEmpty || language.toLowerCase() == 'auto') return null;
    return language.toLowerCase();
  }

  /// Join chunk transcripts while removing the duplicated overlap.
  ///
  /// Neighboring chunks share 5 s of audio, so the tail of one transcript
  /// typically reappears as the head of the next. The longest common
  /// word-sequence (capped at what 5 s of speech can hold) is dropped; the
  /// LLM pass afterwards does the finer cleanup. Worst case (no match) this
  /// degrades to plain concatenation.
  String _mergeTranscripts(List<String> transcripts) {
    if (transcripts.isEmpty) return '';
    if (transcripts.length == 1) return transcripts.first;

    final buffer = StringBuffer(transcripts.first);
    for (var i = 1; i < transcripts.length; i++) {
      final previous = transcripts[i - 1];
      final next = transcripts[i];
      final overlapWords = _longestOverlapWords(previous, next, maxWords: 30);
      final remainder = _dropLeadingWords(next, overlapWords);
      if (remainder.isNotEmpty) {
        buffer.write(' $remainder');
      }
    }
    return buffer.toString();
  }

  /// Largest k (≤ [maxWords]) such that the last k words of [previous] equal
  /// the first k words of [next], compared case-insensitively.
  int _longestOverlapWords(String previous, String next, {int maxWords = 30}) {
    final a = _words(previous);
    final b = _words(next);
    if (a.isEmpty || b.isEmpty) return 0;

    final maxK = math.min(math.min(a.length, b.length), maxWords);
    for (var k = maxK; k > 0; k--) {
      var matches = true;
      for (var j = 0; j < k; j++) {
        if (a[a.length - k + j] != b[j]) {
          matches = false;
          break;
        }
      }
      if (matches) return k;
    }
    return 0;
  }

  String _dropLeadingWords(String text, int count) {
    if (count <= 0) return text;
    return _words(text).skip(count).join(' ');
  }

  List<String> _words(String text) {
    return text
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }
}
