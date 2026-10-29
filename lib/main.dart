import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:flutter_edge_ai_speech/flutter_edge_ai_speech.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/ui/theme/theme.dart';
import 'src/core/router/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Register the local inference engine (Gemma .litertlm) and the STT backend
  // (Whisper .tflite). Without this, getActiveModel()/getActiveStt() throw.
  await FlutterEdgeAi.initialize(
    inferenceEngines: [LiteRtLmEngine()],
    sttBackends: [LiteRtSttBackend()],
  );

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
