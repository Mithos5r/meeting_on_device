import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/stt_service.dart';
import '../model/model_config.dart';
import '../model/model_service.dart';

/// Nukes EVERYTHING user-generated and downloaded, leaving the app as a
/// fresh install: meetings (per-meeting JSONs, the legacy single-file
/// store and its .bak safety net), audio recordings, model files, model
/// registrations, and every preference (language, onboarding flag, custom
/// model selection). In-memory service state is reset to the defaults.
///
/// The order matters: live model handles close first, then registrations
/// (so nothing references the files), then the files, then preferences.
class AppReset {
  static Future<void> wipeAll() async {
    // 1. Our live LLM handles — the package's uninstall closes its own
    //    copies, but ours are ours to close.
    await ModelService.instance.dispose();

    // 2. Uninstall every registered model: the LLM by NAME (the active
    //    one — possibly a custom — and the default), the STT one via
    //    uninstallStt() (it always targets the ACTIVE model).
    final activeLlm = ModelService.instance.config.fileName;
    for (final name in {activeLlm, kDefaultModel.fileName}) {
      if (await FlutterEdgeAi.isModelInstalled(name)) {
        await FlutterEdgeAi.uninstallModel(name);
      }
    }
    await FlutterEdgeAi.uninstallStt();

    // 3. In-memory service state back to the defaults.
    ModelService.instance.config = kDefaultModel;
    SttService.instance.customModelUrl = null;
    SttService.instance.customTokenizerUrl = null;

    // 4. The files themselves: models, audio, per-meeting JSONs and the
    //    legacy single-file store (a FULL wipe includes the .bak safety
    //    net).
    final docs = await getApplicationDocumentsDirectory();
    for (final name in ['models', 'audio', 'meetings']) {
      final dir = Directory('${docs.path}/$name');
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
    for (final legacy in ['meetings.json', 'meetings.json.bak']) {
      final file = File('${docs.path}/$legacy');
      if (await file.exists()) {
        await file.delete();
      }
    }

    // 5. Every preference: language, onboarding, custom model selection.
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
