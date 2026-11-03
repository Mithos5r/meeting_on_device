import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../audio/chunk_processor.dart';
import '../audio/wav_utils.dart';
import '../downloads/http_model_downloader.dart';
import '../downloads/stall_guard.dart';
import '../model/whisper_model_config.dart';
import 'transcript_cleaner.dart';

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

  /// Custom STT target swapped in from the Models screen (persisted via
  /// ModelPreferences). When set, it is what install()/self-heal converge
  /// to and what transcribeAudio uses; null = the default (Whisper Base).
  /// The tokenizer URL accompanies it — custom models may ship their own.
  String? customModelUrl;
  String? customTokenizerUrl;

  String? get customModelFileName => customModelUrl?.split('/').last;

  /// Whether a Whisper model is installed — the custom selection, the
  /// current default (base) OR the legacy tiny from pre-base installs.
  Future<bool> isInstalled() async => await installedModelFileName() != null;

  /// The installed STT model file name: the custom selection (when
  /// registered), the current default (base) or the legacy tiny. `null`
  /// when none is installed.
  Future<String?> installedModelFileName() async {
    final custom = customModelFileName;
    if (custom != null && await FlutterEdgeAi.isModelInstalled(custom)) {
      return custom;
    }
    if (await FlutterEdgeAi.isModelInstalled(kWhisperModel.modelFileName)) {
      return kWhisperModel.modelFileName;
    }
    if (await FlutterEdgeAi.isModelInstalled(
      kWhisperModel.legacyTinyFileName,
    )) {
      return kWhisperModel.legacyTinyFileName;
    }
    return null;
  }

  /// The (fileName, url) this install converges to: the custom selection
  /// when set; otherwise the model actually installed (an existing tiny
  /// keeps self-healing in place); the current default for fresh installs.
  Future<(String, String)> _activeTarget() async {
    final custom = customModelFileName;
    if (custom != null) return (custom, customModelUrl!);
    final installed = await installedModelFileName();
    if (installed != null && installed == kWhisperModel.legacyTinyFileName) {
      return (installed, kWhisperModel.legacyTinyUrl);
    }
    return (kWhisperModel.modelFileName, kWhisperModel.modelUrl);
  }

  String get _activeTokenizerUrl =>
      customTokenizerUrl ?? kWhisperModel.tokenizerUrl;

  /// Download and activate the Whisper model + tokenizer.
  ///
  /// Idempotent AND self-healing in both directions:
  /// - target already installed → the files are health-checked (the
  ///   package only verifies existence, so a corrupt file registers fine
  ///   and explodes at load time); a bad file is re-downloaded **in
  ///   place**, on the path the manager's records point at — no reinstall,
  ///   no record surgery;
  /// - target not installed (fresh install, or a swap interrupted after
  ///   the old model was unregistered) → every file is health-checked
  ///   BEFORE registration (bounded retries), so a garbage body can never
  ///   be registered.
  Future<void> install({
    void Function(int progress)? onModelProgress,
    void Function(int progress)? onTokenizerProgress,
  }) async {
    final modelsDir = await appModelsDirectory();
    final (targetFile, targetUrl) = await _activeTarget();
    final modelFile = File('${modelsDir.path}/$targetFile');
    final tokenizerFile = File(
      '${modelsDir.path}/${kWhisperModel.tokenizerFileName}',
    );

    final targetInstalled = await FlutterEdgeAi.isModelInstalled(targetFile);
    var needModel = !targetInstalled;
    var needTokenizer = !targetInstalled;
    if (targetInstalled) {
      needModel = !(await isHealthyModelFile(modelFile));
      needTokenizer = !(await isHealthyTokenizerFile(tokenizerFile));
      if (!needModel && !needTokenizer) return;
    }

    await runInstallWithStallGuard(
      run: (touch, token) async {
        // Every file lands healthy before it is used or registered: a
        // completed download that fails its check (a compressed body, a
        // garbage 200 page) is discarded and retried.
        Future<void> fetch(
          File file,
          Uri url,
          Future<bool> Function(File file) healthy,
          void Function(int progress)? onProgress,
        ) {
          return downloadHealthyFile(
            url: url,
            destination: file,
            healthCheck: healthy,
            touch: touch,
            cancelToken: token,
            onProgress: onProgress,
          );
        }

        if (needModel) {
          await fetch(
            modelFile,
            Uri.parse(targetUrl),
            isHealthyModelFile,
            onModelProgress,
          );
        }
        if (needTokenizer) {
          await fetch(
            tokenizerFile,
            Uri.parse(_activeTokenizerUrl),
            isHealthyTokenizerFile,
            onTokenizerProgress,
          );
        }
        if (!targetInstalled) {
          touch(); // local-file registration stays inside the window
          return FlutterEdgeAi.installStt()
              .modelFromFile(modelFile.path)
              .tokenizerFromFile(tokenizerFile.path)
              .ofType(kWhisperModel.sttModelType)
              .install();
        }
      },
    );
  }

  /// Switch the active STT model: download the new model + tokenizer
  /// (instant when already healthy on disk; the tokenizer only
  /// re-downloads when its URL changes), UNINSTALL the currently active
  /// one — the package only removes the ACTIVE STT, so this MUST happen
  /// before the new one is registered — then register + activate the new
  /// model and delete the old model FILE (fromFile files are ours).
  ///
  /// The caller persists the selection (ModelPreferences) once this
  /// returns — a failure leaves the previous model active.
  Future<void> swapTo({
    required String modelUrl,
    required String tokenizerUrl,
    void Function(int progress)? onModelProgress,
    void Function(int progress)? onTokenizerProgress,
  }) async {
    final newFile = modelUrl.split('/').last;
    final oldFile = await installedModelFileName();
    final modelsDir = await appModelsDirectory();
    final modelFile = File('${modelsDir.path}/$newFile');
    final tokenizerFile = File(
      '${modelsDir.path}/${kWhisperModel.tokenizerFileName}',
    );
    // The shared multilingual tokenizer covers tiny/base; a custom model
    // may ship its own — only fetch it when the URL actually changes (or
    // the current one is unhealthy).
    final tokenizerChanges =
        tokenizerUrl != _activeTokenizerUrl ||
        !(await isHealthyTokenizerFile(tokenizerFile));

    await runInstallWithStallGuard(
      run: (touch, token) async {
        Future<void> fetch(
          File file,
          Uri url,
          Future<bool> Function(File file) healthy,
          void Function(int progress)? onProgress,
        ) {
          return downloadHealthyFile(
            url: url,
            destination: file,
            healthCheck: healthy,
            touch: touch,
            cancelToken: token,
            onProgress: onProgress,
          );
        }

        await fetch(
          modelFile,
          Uri.parse(modelUrl),
          isHealthyModelFile,
          onModelProgress,
        );
        if (tokenizerChanges) {
          await fetch(
            tokenizerFile,
            Uri.parse(tokenizerUrl),
            isHealthyTokenizerFile,
            onTokenizerProgress,
          );
        }

        // Remove the ACTIVE (old) STT first: its records — old model AND
        // tokenizer — go, while fromFile files stay on disk (ours). The
        // install below re-registers the (possibly replaced) tokenizer.
        await FlutterEdgeAi.uninstallStt();

        touch(); // registration stays inside the watchdog window
        await FlutterEdgeAi.installStt()
            .modelFromFile(modelFile.path)
            .tokenizerFromFile(tokenizerFile.path)
            .ofType(kWhisperModel.sttModelType)
            .install();

        // Delete the old model file (never the shared tokenizer slot).
        if (oldFile != null && oldFile != newFile) {
          final old = File('${modelsDir.path}/$oldFile');
          if (await old.exists()) {
            await old.delete();
          }
        }
      },
      // STT models are large (290 MB) — same generous window as the LLM.
      timeout: const Duration(seconds: 150),
    );

    // Default again, or a custom selection?
    final isDefault =
        modelUrl == kWhisperModel.modelUrl &&
        tokenizerUrl == kWhisperModel.tokenizerUrl;
    customModelUrl = isDefault ? null : modelUrl;
    customTokenizerUrl = isDefault ? null : tokenizerUrl;
  }

  /// Transcribe a recorded 16 kHz mono 16-bit WAV meeting file.
  ///
  /// [language] is a bare lowercase Whisper code ('en', 'es', …). 'auto' is
  /// not a Whisper code — it maps to `null`, the model default. [onProgress]
  /// reports 0.0-1.0 as chunks complete.
  ///
  /// The recognizer is closed in `finally`: `close()` frees the ~300 MB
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
    var effectiveLanguage = _normalizeLanguage(language);
    SpeechRecognizer recognizer;
    try {
      recognizer = await FlutterEdgeAi.getActiveStt(
        language: effectiveLanguage,
      );
    } on ArgumentError {
      // Device locale is not a Whisper language token — fall back to the
      // recognizer's bare default.
      effectiveLanguage = null;
      recognizer = await FlutterEdgeAi.getActiveStt();
    }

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

    // 4. Merge, dropping the duplicated 5 s overlap between neighbors, then
    //    clean Whisper's hallucination artifacts (non-speech tags, repetition
    //    loops) BEFORE the transcript is persisted — the analysis, the RAG
    //    chunks and the chat all consume the cleaned text.
    return TranscriptCleaner.clean(_mergeTranscripts(transcripts));
  }

  /// Whisper codes are bare and lowercase ('en', 'de', …). 'auto' is NOT
  /// Whisper auto-detection — the bare default transcribes into English
  /// (empirically confirmed: Spanish speech force-decoded as garbled English
  /// plus "(speaking in foreign language)" markers) — so it resolves to the
  /// DEVICE language instead. A malformed code is passed through:
  /// `getActiveStt` throws the informative ArgumentError, and the caller
  /// falls back to the bare default.
  String? _normalizeLanguage(String language) {
    if (language.isEmpty || language.toLowerCase() == 'auto') {
      return _deviceLanguage();
    }
    return language.toLowerCase();
  }

  /// Primary subtag of the device locale ('es_ES' → 'es'), or null when it
  /// does not look like a 2-letter language code.
  String? _deviceLanguage() {
    final locale = Platform.localeName;
    final primary = locale.split('_').first.split('-').first.trim();
    return primary.length == 2 ? primary.toLowerCase() : null;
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
