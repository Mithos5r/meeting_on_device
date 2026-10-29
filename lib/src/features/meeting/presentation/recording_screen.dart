import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../../../core/audio/audio_recorder.dart';
import '../../../core/permissions/permission_service.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> {
  Timer? _timer;
  int _seconds = 0;
  bool _isPaused = false;
  final AudioRecorderService _recorder = AudioRecorderService();
  String? _recordingFileName;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startRecording();
    });
    _startTimer();
  }

  Future<void> _startRecording() async {
    if (!mounted) return;

    PermissionStatus status = await Permission.microphone.status;

    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }

    if (!mounted) return;

    if (status.isGranted) {
      _recordingFileName =
          'meeting_${DateTime.now().millisecondsSinceEpoch}.wav';
      try {
        await _recorder.startRecording(_recordingFileName!);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to start recording: $e')),
          );
        }
      }
      return;
    }

    if (status.isPermanentlyDenied) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Microphone permission required'),
          content: const Text(
            'Microphone access has been permanently denied. Please enable it in Settings to record meetings.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                PermissionService.instance.openSettings();
                context.pop();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
      return;
    }

    if (status.isDenied) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Microphone permission required'),
          content: const Text(
            'This app needs microphone access to record meetings.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _startRecording();
              },
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Microphone permission required')),
    );
    context.pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WakelockPlus.disable();
    _recorder.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPaused) {
        setState(() {
          _seconds++;
        });
      }
    });
  }

  String get _formattedTime {
    final hours = _seconds ~/ 3600;
    final minutes = (_seconds % 3600) ~/ 60;
    final secs = _seconds % 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _stopRecording() async {
    final path = await _recorder.stopRecording();
    _timer?.cancel();

    if (path != null) {
      final meeting = MeetingSession(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'Meeting ${DateTime.now().toString().substring(0, 16)}',
        createdAt: DateTime.now(),
        durationMs: _seconds * 1000,
        language: 'auto',
        audioPath: path,
        status: MeetingStatus.processing,
      );

      ref.read(currentMeetingProvider.notifier).value = meeting;
      if (mounted) {
        context.push(AppRouter.processing);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'New Meeting',
          style: AppTypography.headlineSm.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: AppSpacing.paddingMd),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceMd,
              vertical: AppSpacing.spaceXs,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: AppRounded.borderRadiusFull,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Text(
              'Auto-detect',
              style: AppTypography.labelMd.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.paddingMd),
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.spaceLg),
            Text(
              _formattedTime,
              style: AppTypography.displayLg.copyWith(
                color: AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXl),
            const Expanded(
              child: Center(
                child: AudioWaveformWidget(isAnimating: true, height: 150),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.paddingMd),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: AppRounded.borderRadiusXl,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Text(
                _isPaused ? 'Paused' : 'Recording...',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceLg),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: _isPaused ? 'Resume' : 'Pause',
                    variant: AppButtonVariant.secondary,
                    icon: _isPaused ? Icons.play_arrow : Icons.pause,
                    onPressed: () async {
                      if (_isPaused) {
                        await _recorder.resumeRecording();
                      } else {
                        await _recorder.pauseRecording();
                      }
                      setState(() {
                        _isPaused = !_isPaused;
                      });
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceMd),
                Expanded(
                  child: AppButton(
                    text: 'Stop & Process',
                    variant: AppButtonVariant.primary,
                    icon: Icons.stop,
                    onPressed: _stopRecording,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceMd),
          ],
        ),
      ),
    );
  }
}
