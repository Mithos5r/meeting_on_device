import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../downloads/http_model_downloader.dart';
import '../downloads/stall_guard.dart';
import 'model_config.dart';

/// Owns the model lifecycle: detection, download, loading into memory and the
/// `InferenceChat` used to stream responses.
///
/// This class is deliberately model-agnostic: everything concrete comes from
/// the injected [config]. It is a singleton because only one copy of the model
/// (multiple GB) should ever live in memory at a time.
class ModelService {
  ModelService._();

  static final ModelService instance = ModelService._();

  /// Active model description. Defaults to [kDefaultModel]; assign another
  /// [ModelConfig] to target a different model.
  ModelConfig config = kDefaultModel;

  InferenceModel? _model;
  InferenceChat? _chat;

  InferenceModel? get model => _model;
  InferenceChat? get chat => _chat;
  bool get hasModel => _model != null;

  Future<bool> isModelInstalled() async {
    return await FlutterEdgeAi.isModelInstalled(config.fileName);
  }

  /// Download and activate the LLM.
  ///
  /// Idempotent AND self-healing in both directions:
  /// - already installed → the file is health-checked (the package only
  ///   verifies existence — a gzip body or a truncated file registers fine
  ///   and explodes at load); a bad file is re-downloaded in place, on the
  ///   path the manager's records point at;
  /// - fresh install → the file is health-checked BEFORE registration
  ///   (bounded retries), so a garbage body can never be registered.
  Future<void> downloadModel({
    required void Function(int progress) onProgress,
    String? huggingFaceToken,
  }) async {
    final modelsDir = await appModelsDirectory();
    final modelFile = File('${modelsDir.path}/${config.fileName}');

    final installed = await isModelInstalled();
    if (installed) {
      if (await isHealthyModelFile(modelFile)) return;
      // Corrupt on disk — fall through and re-download it in place.
    }

    await runInstallWithStallGuard(
      run: (touch, token) async {
        // The LLM lands healthy before it is used or registered; a body
        // that fails the check is discarded and retried.
        await downloadHealthyFile(
          url: Uri.parse(config.url),
          destination: modelFile,
          healthCheck: isHealthyModelFile,
          touch: touch,
          cancelToken: token,
          onProgress: onProgress,
        );
        if (!installed) {
          touch(); // local-file registration stays inside the window
          return FlutterEdgeAi.installModel(
            modelType: config.modelType,
            fileType: config.fileType,
          ).fromFile(modelFile.path).withCancelToken(token).install();
        }
      },
      // Generous window: with byte-level touch() only a truly dead stream
      // can exceed it.
      timeout: const Duration(seconds: 150),
    );
  }

  Future<InferenceModel> loadModel({PreferredBackend? preferredBackend}) async {
    _model = await FlutterEdgeAi.getActiveModel(
      maxTokens: config.contextTokens,
      preferredBackend: preferredBackend ?? config.preferredBackend,
    );
    return _model!;
  }

  /// Switch the active LLM to [newConfig]: download it (instant when its
  /// file is already on disk and healthy), close the live model/chat,
  /// register + activate the new one, then uninstall the OLD model and
  /// delete its file — the package's uninstall works by name and never
  /// touches files installed `fromFile` (they are ours to delete).
  ///
  /// The caller persists the selection (ModelPreferences) once this
  /// returns — a failure leaves the previous model untouched.
  Future<void> swapTo(
    ModelConfig newConfig, {
    required void Function(int progress) onProgress,
  }) async {
    if (newConfig.fileName == config.fileName) {
      // Same model — just make sure it is healthy/installed.
      await downloadModel(onProgress: onProgress);
      return;
    }

    final oldFileName = config.fileName;
    final modelsDir = await appModelsDirectory();
    final newFile = File('${modelsDir.path}/${newConfig.fileName}');

    await runInstallWithStallGuard(
      run: (touch, token) async {
        await downloadHealthyFile(
          url: Uri.parse(newConfig.url),
          destination: newFile,
          healthCheck: isHealthyModelFile,
          touch: touch,
          cancelToken: token,
          onProgress: onProgress,
        );
        // Close OUR live handles first — the old model may stay open in
        // the engine, but nothing of ours references it afterwards.
        await dispose();
        touch(); // registration stays inside the watchdog window
        await FlutterEdgeAi.installModel(
          modelType: newConfig.modelType,
          fileType: newConfig.fileType,
        ).fromFile(newFile.path).withCancelToken(token).install();
        // The new model is active now — uninstalling the old one by name
        // cannot touch it.
        if (oldFileName != newConfig.fileName) {
          if (await FlutterEdgeAi.isModelInstalled(oldFileName)) {
            await FlutterEdgeAi.uninstallModel(oldFileName);
          }
          final oldFile = File('${modelsDir.path}/$oldFileName');
          if (await oldFile.exists()) {
            await oldFile.delete();
          }
        }
      },
      timeout: const Duration(seconds: 150),
    );

    config = newConfig;
  }

  Future<InferenceChat> createChat({required String systemInstruction}) async {
    if (_model == null) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }
    _chat = await _model!.createChat(
      systemInstruction: systemInstruction,
      modelType: config.modelType,
      maxOutputTokens: config.maxOutputTokens,
      topK: config.topK,
    );
    return _chat!;
  }

  /// A FRESH chat session: closes any previous one and creates a new.
  ///
  /// The 2048-token window cannot hold accumulated conversation history on
  /// top of a full prompt — a long Q&A thread eventually overflowed the
  /// prefill ("exceeds available state entries", then a cascading
  /// "Task failed with state 7"). Every request therefore starts a clean,
  /// self-contained session (all context rides in the prompt itself).
  Future<InferenceChat> freshChat({
    String systemInstruction = 'You are a helpful meeting assistant.',
  }) async {
    await resetChat();
    return createChat(systemInstruction: systemInstruction);
  }

  Stream<String> sendMessageStream(InferenceChat chat, String text) async* {
    await chat.addQueryChunk(Message.text(text: text, isUser: true));
    await for (final response in chat.generateChatResponseAsync()) {
      if (response is TextResponse) {
        yield response.token;
      }
    }
  }

  Future<void> cancel() async {
    await _chat?.stopGeneration();
  }

  Future<void> resetChat() async {
    await _chat?.close();
    _chat = null;
  }

  Future<void> dispose() async {
    await _chat?.close();
    _chat = null;
    await _model?.close();
    _model = null;
  }
}
