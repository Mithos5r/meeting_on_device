import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/onboarding/presentation/download_check_screen.dart';
import '../../features/onboarding/presentation/privacy_info_screen.dart';
import '../../features/meeting/presentation/home_screen.dart';
import '../../features/meeting/presentation/recording_screen.dart';
import '../../features/meeting/presentation/processing_screen.dart';
import '../../features/meeting/presentation/meeting_detail_screen.dart';
import '../../features/shell/presentation/models_screen.dart';
import '../../features/shell/presentation/settings_screen.dart';
import '../../features/onboarding/providers/onboarding_provider.dart';
import '../ai/ai_manager.dart';
import 'app_shell.dart';

class AppRouter {
  static const String downloadCheck = '/download-check';
  static const String privacyInfo = '/privacy-info';
  static const String home = '/';
  static const String models = '/models';
  static const String settings = '/settings';
  static const String recording = '/recording';
  static const String processing = '/processing';
  static const String meetingDetail = '/meeting/:id';

  static GoRouter createRouter(WidgetRef ref) {
    return GoRouter(
      initialLocation: home,
      redirect: (context, state) async {
        final onboardingCompleted = ref.read(onboardingProvider);
        final modelsReady = await AiManager.instance.areAllModelsReady();

        final currentPath = state.matchedLocation;

        if (!onboardingCompleted && currentPath != privacyInfo) {
          return privacyInfo;
        }

        if (onboardingCompleted &&
            !modelsReady &&
            currentPath != downloadCheck) {
          return downloadCheck;
        }

        if (onboardingCompleted &&
            modelsReady &&
            (currentPath == privacyInfo || currentPath == downloadCheck)) {
          return home;
        }

        return null;
      },
      routes: [
        // Tab destinations share the bottom-navigation shell.
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: home,
                  name: 'home',
                  builder: (context, state) => const HomeScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: models,
                  name: 'models',
                  builder: (context, state) => const ModelsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: settings,
                  name: 'settings',
                  builder: (context, state) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: downloadCheck,
          name: 'downloadCheck',
          builder: (context, state) => const DownloadCheckScreen(),
        ),
        GoRoute(
          path: privacyInfo,
          name: 'privacyInfo',
          builder: (context, state) => const PrivacyInfoScreen(),
        ),
        GoRoute(
          path: recording,
          name: 'recording',
          builder: (context, state) => const RecordingScreen(),
        ),
        GoRoute(
          path: processing,
          name: 'processing',
          builder: (context, state) => const ProcessingScreen(),
        ),
        GoRoute(
          path: meetingDetail,
          name: 'meetingDetail',
          builder: (context, state) {
            final meetingId = state.pathParameters['id']!;
            return MeetingDetailScreen(meetingId: meetingId);
          },
        ),
      ],
    );
  }
}
