// ignore_for_file: unused_import
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/onboarding/presentation/download_check_screen.dart';
import '../../features/onboarding/presentation/privacy_info_screen.dart';
import '../../features/meeting/presentation/home_screen.dart';
import '../../features/meeting/presentation/recording_screen.dart';
import '../../features/meeting/presentation/processing_screen.dart';
import '../../features/meeting/presentation/meeting_detail_screen.dart';

class AppRouter {
  static const String downloadCheck = '/download-check';
  static const String privacyInfo = '/privacy-info';
  static const String home = '/';
  static const String recording = '/recording';
  static const String processing = '/processing';
  static const String meetingDetail = '/meeting/:id';

  static final GoRouter router = GoRouter(
    initialLocation: downloadCheck,
    routes: [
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
        path: home,
        name: 'home',
        builder: (context, state) => const HomeScreen(),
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
