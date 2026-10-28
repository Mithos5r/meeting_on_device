import '../model/model_service.dart';
import '../model/model_config.dart';

class AiManager {
  static final AiManager instance = AiManager._();
  AiManager._();

  final ModelService _modelService = ModelService.instance;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  bool get hasModels => _modelService.hasModel;

  Future<void> initialize() async {
    if (_initialized) return;

    // Check for Whisper model
    final whisperInstalled = await _modelService.isModelInstalled();

    // For now, we'll work with what we have
    _initialized = true;
  }

  Future<bool> checkModels() async {
    final llmInstalled = await _modelService.isModelInstalled();
    // Check Whisper separately - would need separate config
    return llmInstalled;
  }

  Future<void> loadModels() async {
    if (!_modelService.hasModel) {
      await _modelService.loadModel();
      await _modelService.createChat(
        systemInstruction: 'You are a helpful meeting assistant.',
      );
    }
  }

  Future<void> dispose() async {
    await _modelService.dispose();
    _initialized = false;
  }
}
