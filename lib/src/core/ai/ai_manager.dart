// cleaned
import '../model/model_service.dart';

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

    // For now, we'll work with what we have
    _initialized = true;
  }

  Future<bool> checkModels() async {
    final llmInstalled = await _modelService.isModelInstalled();
    // Check Whisper separately - would need separate config
    return llmInstalled;
  }

  Future<bool> areAllModelsReady() async {
    final llmInstalled = await _modelService.isModelInstalled();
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
