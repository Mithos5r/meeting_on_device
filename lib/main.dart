import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:flutter_edge_ai_speech/flutter_edge_ai_speech.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/ui/theme/theme.dart';
import 'src/core/router/app_router.dart';
import 'src/core/model/model_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Register the local inference engine (Gemma .litertlm) and the STT backend
  // (Whisper .tflite). Without this, getActiveModel()/getActiveStt() throw.
  await FlutterEdgeAi.initialize(
    inferenceEngines: [LiteRtLmEngine()],
    sttBackends: [LiteRtSttBackend()],
  );

  // Restore any custom model selection BEFORE anything checks, downloads
  // or loads models — the services then converge to what the user chose.
  await ModelPreferences.applyAtStartup();

  runApp(const ProviderScope(child: MainApp()));
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = AppRouter.createRouter(ref);
    return MaterialApp.router(
      title: 'Meeting On Device',
      theme: AppTheme.lightTheme,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
