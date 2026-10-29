import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../../../core/ai/ai_manager.dart';
import '../../../core/ai/llm_service.dart';
import '../../../core/ai/stt_service.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

class ProcessingScreen extends ConsumerStatefulWidget {
  const ProcessingScreen({super.key});

  @override
  ConsumerState<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ConsumerState<ProcessingScreen> {
  int _currentStep = 0;
  String? _sttProgressLabel;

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

  void _setStep(int step) {
    if (!mounted) return;
    setState(() => _currentStep = step);
  }

  Future<void> _processMeeting() async {
    final meeting = ref.read(currentMeetingProvider);

    if (meeting == null) {
      if (mounted) context.go(AppRouter.home);
      return;
    }

    try {
      // Step 1: segmentation (30 s windows, 5 s overlap) — instant, it runs
      // inside the STT call below; the tile flips to completed right away.
      _setStep(1);

      // Step 2: transcription — real per-chunk progress.
      _setStep(2);
      var transcript = '';
      final audioPath = meeting.audioPath;
      if (audioPath != null) {
        transcript = await SttService.instance.transcribeAudio(
          audioPath,
          language: meeting.language,
          onProgress: (progress) {
            if (!mounted) return;
            final chunksDone = (progress * 100).round();
            setState(() {
              _sttProgressLabel =
                  'Transcribing… $chunksDone% (audio never leaves this device)';
            });
          },
        );
      }

      // Steps 3-4: LLM diarization + structured minutes. Falls back to a
      // transcript excerpt when the LLM is not downloaded/loaded.
      _setStep(3);
      var summary = _fallbackSummary(transcript);
      var actionItems = <ActionItem>[];
      try {
        await AiManager.instance.loadModels();
        final analysis = await LlmService().analyzeMeeting(transcript);
        if (analysis.summary.isNotEmpty) {
          summary = analysis.summary;
        }
        actionItems = analysis.actionItems
            .asMap()
            .entries
            .map(
              (e) => ActionItem(
                id: '${meeting.id}-action-${e.key}',
                description: e.value,
              ),
            )
            .toList();
      } catch (_) {
        // LLM unavailable — the transcript is still saved with its fallback
        // summary; the Q&A tab will report the missing model.
      }

      // Analysis covers both LLM steps — mark everything completed.
      _setStep(_steps.length);
      await Future.delayed(const Duration(milliseconds: 600));

      final completedMeeting = meeting.copyWith(
        status: MeetingStatus.completed,
        completedAt: DateTime.now(),
        fullTranscript: transcript,
        summary: summary,
        actionItems: actionItems,
      );
      await ref.read(meetingProvider.notifier).addMeeting(completedMeeting);
      ref.read(currentMeetingProvider.notifier).value = null;

      if (mounted) {
        context.go(AppRouter.home);
      }
    } catch (e) {
      // Save the failed meeting so the user keeps a record of it.
      final failedMeeting = meeting.copyWith(
        status: MeetingStatus.error,
        completedAt: DateTime.now(),
        summary: 'Processing failed: $e',
      );
      await ref.read(meetingProvider.notifier).addMeeting(failedMeeting);
      ref.read(currentMeetingProvider.notifier).value = null;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Meeting processing failed: $e')),
        );
        context.go(AppRouter.home);
      }
    }
  }

  /// First few sentences of the transcript, used when the LLM is unavailable.
  String _fallbackSummary(String transcript) {
    if (transcript.isEmpty) return 'No speech detected in the recording.';
    final sentences = transcript.split(RegExp(r'[.!?]+\s'));
    final excerpt = sentences.take(3).join('. ').trim();
    return excerpt.isEmpty ? transcript : excerpt;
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
                    subtitle: index == _currentStep
                        ? (_sttProgressLabel ?? _steps[index]['subtitle'])
                        : _steps[index]['subtitle'],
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
