import 'package:flutter_edge_ai/flutter_edge_ai.dart';

/// The default Whisper model: base, multilingual, noticeably more robust
/// than tiny on longer recordings (tiny's per-chunk language detection
/// drifted on long Spanish audio — base holds it).
class WhisperModelConfig {
  const WhisperModelConfig();

  String get modelUrl =>
      'https://huggingface.co/litert-community/whisper-base/resolve/main/whisper_base_30s_f32.tflite';

  /// The multilingual tokenizer is shared by all Whisper tiny/base/small
  /// models (same vocabulary) — and litert-community/whisper-base ships
  /// none — so this stays the tiny repo's (verified: base/tokenizer.json
  /// is a 404).
  String get tokenizerUrl =>
      'https://huggingface.co/openai/whisper-tiny/resolve/main/tokenizer.json';

  String get modelFileName => 'whisper_base_30s_f32.tflite';

  String get tokenizerFileName => 'tokenizer.json';

  SttModelType get sttModelType => SttModelType.whisper;

  String get displayName => 'Whisper Base';

  String get sizeLabel => '290 MB';

  /// The default before base. Installs that already have tiny keep working
  /// — recognized as installed, self-healed in place — until the user
  /// deliberately swaps models from the Models screen (Fase 6 del plan).
  String get legacyTinyFileName => 'whisper_tiny_30s_f32.tflite';

  String get legacyTinyUrl =>
      'https://huggingface.co/litert-community/whisper-tiny/resolve/main/whisper_tiny_30s_f32.tflite';
}

const WhisperModelConfig kWhisperModel = WhisperModelConfig();
