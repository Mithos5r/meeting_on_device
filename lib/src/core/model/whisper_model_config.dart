import 'package:flutter_edge_ai/flutter_edge_ai.dart';

class WhisperModelConfig {
  const WhisperModelConfig();

  String get modelUrl =>
      'https://huggingface.co/litert-community/whisper-tiny/resolve/main/whisper_tiny_30s_f32.tflite';

  String get tokenizerUrl =>
      'https://huggingface.co/openai/whisper-tiny/resolve/main/tokenizer.json';

  String get modelFileName => 'whisper_tiny_30s_f32.tflite';

  String get tokenizerFileName => 'tokenizer.json';

  SttModelType get sttModelType => SttModelType.whisper;

  String get displayName => 'Whisper Tiny';

  String get sizeLabel => '151 MB';
}

const WhisperModelConfig kWhisperModel = WhisperModelConfig();
