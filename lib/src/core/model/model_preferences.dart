import 'package:shared_preferences/shared_preferences.dart';

import '../ai/stt_service.dart';
import 'model_config.dart';
import 'model_service.dart';

/// Persisted custom-model selection: which LLM / STT file URLs the user
/// swapped in from the Models screen. Applied once at startup, BEFORE any
/// model check/install, so every service self-heals and activates exactly
/// what the user chose (the defaults when nothing is stored).
class ModelPreferences {
  static const String _llmUrlKey = 'custom_llm_url';
  static const String _sttModelUrlKey = 'custom_stt_model_url';
  static const String _sttTokenizerUrlKey = 'custom_stt_tokenizer_url';

  /// Stored custom LLM file URL, null = default (Gemma).
  static Future<String?> llmUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_llmUrlKey);
  }

  /// Persist (or clear with null) the custom LLM selection.
  static Future<void> setLlmUrl(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    if (url == null) {
      await prefs.remove(_llmUrlKey);
    } else {
      await prefs.setString(_llmUrlKey, url);
    }
  }

  /// Stored custom STT model + tokenizer URLs, null = default (Whisper
  /// Base + the shared multilingual tokenizer).
  static Future<({String model, String tokenizer})?> sttUrls() async {
    final prefs = await SharedPreferences.getInstance();
    final model = prefs.getString(_sttModelUrlKey);
    final tokenizer = prefs.getString(_sttTokenizerUrlKey);
    if (model == null || tokenizer == null) return null;
    return (model: model, tokenizer: tokenizer);
  }

  /// Persist (or clear with nulls) the custom STT selection.
  static Future<void> setSttUrls({String? model, String? tokenizer}) async {
    final prefs = await SharedPreferences.getInstance();
    if (model == null || tokenizer == null) {
      await prefs.remove(_sttModelUrlKey);
      await prefs.remove(_sttTokenizerUrlKey);
    } else {
      await prefs.setString(_sttModelUrlKey, model);
      await prefs.setString(_sttTokenizerUrlKey, tokenizer);
    }
  }

  /// Restore the persisted selection into the services. Idempotent; call
  /// once at startup before anything installs or loads models.
  static Future<void> applyAtStartup() async {
    final llm = await llmUrl();
    if (llm != null) {
      ModelService.instance.config = CustomLlmModel(url: llm);
    }
    final stt = await sttUrls();
    if (stt != null) {
      SttService.instance.customModelUrl = stt.model;
      SttService.instance.customTokenizerUrl = stt.tokenizer;
    }
  }
}
