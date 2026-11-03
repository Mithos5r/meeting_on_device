import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../downloads/http_model_downloader.dart';
import '../downloads/stall_guard.dart';
import '../model/embedder_model_config.dart';

/// Optional semantic-search embedder (EmbeddingGemma 2). Additive — it
/// coexists with the STT and the LLM, installs and uninstalls on its own,
/// and only holds memory while embedding (loaded per use, closed after,
/// exactly like the STT recognizer).
class EmbedderService {
  EmbedderService._();

  static final EmbedderService instance = EmbedderService._();

  Future<bool> isInstalled() {
    return FlutterEdgeAi.isModelInstalled(kEmbedderModel.fileName);
  }

  /// Download and activate the embedder — idempotent AND self-healing,
  /// like every other model in the app: an installed model gets its file
  /// health-checked (a corrupt file is re-downloaded in place, same
  /// records); a fresh install health-checks BEFORE registration.
  Future<void> install({void Function(int progress)? onProgress}) async {
    final modelsDir = await appModelsDirectory();
    final modelFile = File('${modelsDir.path}/${kEmbedderModel.fileName}');

    final installed = await isInstalled();
    if (installed) {
      if (await isHealthyModelFile(modelFile)) return;
      // Corrupt on disk — re-download in place, records stay.
    }

    await runInstallWithStallGuard(
      run: (touch, token) async {
        await downloadHealthyFile(
          url: Uri.parse(kEmbedderModel.url),
          destination: modelFile,
          healthCheck: isHealthyModelFile,
          touch: touch,
          cancelToken: token,
          onProgress: onProgress,
        );
        if (!installed) {
          touch(); // registration stays inside the watchdog window
          // A .litertlm embedder installs alone — no separate tokenizer.
          return FlutterEdgeAi.installEmbedder()
              .modelFromFile(modelFile.path)
              .install();
        }
      },
      timeout: const Duration(seconds: 150),
    );
  }

  /// Unregisters the embedder and deletes its file (fromFile files are
  /// ours to delete).
  Future<void> uninstall() async {
    if (await isInstalled()) {
      await FlutterEdgeAi.uninstallEmbedder();
    }
    final modelsDir = await appModelsDirectory();
    final file = File('${modelsDir.path}/${kEmbedderModel.fileName}');
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Embeds [texts] with the given [taskType] (retrievalQuery for
  /// questions, retrievalDocument for indexed chunks — the official
  /// EmbeddingGemma task prefixes). The embedder loads once, embeds
  /// everything, and closes: no permanent RAM.
  Future<List<List<double>>> embedAll(
    List<String> texts, {
    required TaskType taskType,
  }) async {
    final embedder = await FlutterEdgeAi.getActiveEmbedder();
    try {
      final vectors = <List<double>>[];
      for (final text in texts) {
        vectors.add(
          await embedder.embed(EmbeddingInput.text(text), taskType: taskType),
        );
      }
      return vectors;
    } finally {
      await embedder.close();
    }
  }
}
