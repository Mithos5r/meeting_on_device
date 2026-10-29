import '../model/model_service.dart';
import 'stt_service.dart';

/// Model orchestration: readiness checks + lazy loading of the LLM used for
/// post-transcription analysis. STT stays owned by [SttService].
class AiManager {
  static final AiManager instance = AiManager._();
  AiManager._();

  final ModelService _modelService = ModelService.instance;
  final SttService _sttService = SttService.instance;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  bool get hasModels => _modelService.hasModel;

  Future<void> initialize() async {
    if (_initialized) return;
    // Backends (LiteRtLmEngine, LiteRtSttBackend) are registered once in
    // main.dart before runApp; nothing else to do here.
    _initialized = true;
  }

  /// Whether both the LLM and the Whisper STT model are on disk.
  Future<bool> checkModels() async {
    final llmInstalled = await _modelService.isModelInstalled();
    final sttInstalled = await _sttService.isInstalled();
    return llmInstalled && sttInstalled;
  }

  Future<bool> areAllModelsReady() => checkModels();

  /// Load the LLM into memory and create its chat session. No-op when
  /// already loaded; throws when the model was never downloaded.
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
