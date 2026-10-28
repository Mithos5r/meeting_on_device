import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

class ProcessingScreen extends ConsumerStatefulWidget {
  const ProcessingScreen({super.key});

  @override
  ConsumerState<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ConsumerState<ProcessingScreen> {
  int _currentStep = 0;

  final List<Map<String, String>> _steps = [
    {
      'title': 'Segmenting audio into 30s overlapping chunks',
      'subtitle': 'Processing audio segments',
    },
    {
      'title': 'Transcribing audio with Whisper STT',
      'subtitle': 'Converting speech to text',
    },
    {
      'title': 'Removing overlaps & attributing speakers with Local LLM',
      'subtitle': 'Speaker diarization in progress',
    },
    {
      'title': 'Generating structured minutes',
      'subtitle': 'Creating summary and action items',
    },
  ];

  @override
  void initState() {
    super.initState();
    _processMeeting();
  }

  void _processMeeting() async {
    for (int i = 0; i < _steps.length; i++) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() {
          _currentStep = i + 1;
        });
      }
    }
    await Future.delayed(const Duration(seconds: 1));

    final currentMeeting = ref.read(currentMeetingProvider);
    if (currentMeeting != null && mounted) {
      final completedMeeting = currentMeeting.copyWith(
        status: MeetingStatus.completed,
        completedAt: DateTime.now(),
        summary: 'Meeting discussed key topics and action items were assigned.',
        fullTranscript: 'Full transcript would be generated here...',
      );
      await ref.read(meetingProvider.notifier).addMeeting(completedMeeting);
      ref.read(currentMeetingProvider.notifier).value = null;
    }

    if (mounted) {
      context.go(AppRouter.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Processing Meeting',
          style: AppTypography.headlineMd.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Processing Meeting Locally',
              style: AppTypography.headlineLg.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              'Please keep the app open',
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXl),
            Container(
              padding: const EdgeInsets.all(AppSpacing.paddingLg),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRounded.borderRadiusXl,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: List.generate(_steps.length, (index) {
                  ProcessingStepStatus status;
                  if (index < _currentStep) {
                    status = ProcessingStepStatus.completed;
                  } else if (index == _currentStep) {
                    status = ProcessingStepStatus.inProgress;
                  } else {
                    status = ProcessingStepStatus.pending;
                  }
                  return ProcessingStepTile(
                    title: _steps[index]['title']!,
                    subtitle: _steps[index]['subtitle'],
                    status: status,
                    isLast: index == _steps.length - 1,
                  );
                }),
              ),
            ),
            const Spacer(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.paddingMd),
              decoration: BoxDecoration(
                color: AppColors.lilacBg,
                borderRadius: AppRounded.borderRadiusXl,
                border: Border.all(
                  color: AppColors.intelligenceLilac.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.psychology, color: AppColors.intelligenceLilac),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Text(
                      'AI processing runs entirely on your device',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
