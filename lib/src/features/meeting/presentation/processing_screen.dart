import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../models/meeting_session.dart';
import '../providers/meeting_provider.dart';
import '../providers/processing_provider.dart';

class ProcessingScreen extends ConsumerStatefulWidget {
  const ProcessingScreen({super.key});

  @override
  ConsumerState<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ConsumerState<ProcessingScreen> {
  bool _started = false;

  static const _stepTitles = [
    '1. Audio Segmentation',
    '2. Whisper STT Transcription',
    '3. Speaker Diarization & Overlap Removal',
    '4. Local LLM Executive Synthesis',
  ];

  static const _stepSubtitles = [
    'Overlapping 30 s windows with 5 s overlap (16 kHz PCM).',
    'Converting speech to text entirely on-device.',
    'Attributing speaker turns and removing chunk overlap duplicates.',
    'Extracting key decisions, structured action items, and meeting takeaways.',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startIfNeeded());
  }

  void _startIfNeeded() {
    if (_started || !mounted) return;
    final meeting = ref.read(currentMeetingProvider);
    if (meeting == null) {
      context.go(AppRouter.home);
      return;
    }
    _started = true;
    ref.read(processingProvider.notifier).run(meeting);
  }

  void _confirmCancel() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel local processing?'),
        content: const Text('Progress will not be saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Processing'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(processingProvider.notifier).cancel();
              context.go(AppRouter.home);
            },
            child: const Text('Cancel Processing'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meeting = ref.watch(currentMeetingProvider);
    final processing = ref.watch(processingProvider);

    // Leave automatically when the run ends (and we are still here).
    ref.listen(processingProvider, (previous, next) {
      if (next.finished && mounted) {
        context.go(AppRouter.home);
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => context.go(AppRouter.home),
        ),
        title: Text(
          'Live Record',
          style: AppTypography.headlineSm.copyWith(color: AppColors.onSurface),
        ),
        actions: [_buildOfflinePill()],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.paddingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroCard(meeting, processing),
              const SizedBox(height: AppSpacing.spaceLg),
              _buildOverallProgress(processing),
              const SizedBox(height: AppSpacing.spaceLg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'PIPELINE STAGES',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              ...List.generate(4, (index) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == 3 ? 0 : AppSpacing.spaceSm,
                  ),
                  child: _buildStep(index, processing),
                );
              }),
              const SizedBox(height: AppSpacing.spaceLg),
              _buildButtons(processing),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfflinePill() {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.paddingMd),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerHigh,
          borderRadius: AppRounded.borderRadiusFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulsingDot(size: 6, color: AppColors.tertiaryContainer),
            const SizedBox(width: 4),
            const Icon(Icons.lock_outline, size: 13, color: AppColors.tertiary),
            const SizedBox(width: 4),
            Text(
              'Offline',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.tertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(MeetingSession? meeting, ProcessingState processing) {
    final activeStep = processing.currentStep.clamp(1, 4);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: AppRounded.borderRadiusXl,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tertiaryFixed,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PulsingDot(size: 6, color: AppColors.tertiaryContainer),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.memory,
                      size: 14,
                      color: AppColors.onTertiaryFixedVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Active NPU Synthesis',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onTertiaryFixedVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                'Step $activeStep of 4',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          Text(
            'Processing Meeting Locally',
            style: AppTypography.headlineMd.copyWith(
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            'Please keep the app open while local neural engines execute inference.',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (meeting != null) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerHighest.withValues(alpha: 0.8),
                borderRadius: AppRounded.borderRadiusLg,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.graphic_eq,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      meeting.title,
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceXs),
                  Text(
                    '• ${_audioLabel(meeting)}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _audioLabel(MeetingSession meeting) {
    final minutes = (meeting.durationMs / 60000).floor();
    final seconds = ((meeting.durationMs % 60000) / 1000).floor();
    return '${minutes}m ${seconds}s audio';
  }

  Widget _buildOverallProgress(ProcessingState processing) {
    final fraction = _overallFraction(processing);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Overall Progress',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '${(fraction * 100).round()}%',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        ClipRRect(
          borderRadius: AppRounded.borderRadiusFull,
          child: SizedBox(
            height: 8,
            child: Stack(
              children: [
                Container(color: AppColors.surfaceContainerHigh),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.secondary],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Rough overall progress: completed steps + STT fraction of step 2.
  double _overallFraction(ProcessingState processing) {
    final completed = (processing.currentStep - 1).clamp(0, 4);
    final inStep = processing.currentStep == 2
        ? processing.sttProgress.clamp(0.0, 1.0)
        : processing.currentStep > 2
        ? 1.0
        : 0.0;
    return ((completed + inStep) / 4).clamp(0.0, 1.0);
  }

  Widget _buildStep(int index, ProcessingState processing) {
    final stepNumber = index + 1;
    ProcessingStepStatus status;
    if (processing.currentStep == 0 || processing.cancelled) {
      status = ProcessingStepStatus.pending;
    } else if (processing.currentStep > stepNumber ||
        processing.currentStep == 5) {
      status = ProcessingStepStatus.completed;
    } else if (processing.currentStep == stepNumber) {
      status = ProcessingStepStatus.inProgress;
    } else {
      status = ProcessingStepStatus.pending;
    }

    return ProcessingStepTile(
      title: _stepTitles[index],
      subtitle: _stepSubtitles[index],
      status: status,
      statusChip: _chipText(index, status, processing),
    );
  }

  String? _chipText(
    int index,
    ProcessingStepStatus status,
    ProcessingState processing,
  ) {
    switch (status) {
      case ProcessingStepStatus.completed:
        final ms = index < processing.stepDurationsMs.length
            ? processing.stepDurationsMs[index]
            : 0;
        return 'Done • ${(ms / 1000).toStringAsFixed(1)}s';
      case ProcessingStepStatus.inProgress:
        return index == 1 && processing.sttProgress > 0
            ? 'Processing ${(processing.sttProgress * 100).round()}%'
            : 'Processing';
      case ProcessingStepStatus.pending:
        return 'Queued';
    }
  }

  Widget _buildButtons(ProcessingState processing) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: Material(
            color: AppColors.surfaceContainerHigh,
            borderRadius: AppRounded.borderRadiusXl,
            child: InkWell(
              // The pipeline lives in Riverpod — leaving the screen is safe.
              onTap: () => context.go(AppRouter.home),
              borderRadius: AppRounded.borderRadiusXl,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.open_in_new,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Flexible(
                      child: Text(
                        'Run in background (limited by OS)',
                        style: AppTypography.labelLg.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: TextButton.icon(
            onPressed: processing.cancelled ? null : _confirmCancel,
            icon: const Icon(Icons.close, size: 18, color: AppColors.error),
            label: Text(
              'Cancel Processing',
              style: AppTypography.labelMd.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
