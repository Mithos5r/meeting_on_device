import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../ui/theme/theme.dart';
import '../../../ui/components/components.dart';
import '../../../core/router/app_router.dart';
import '../../../core/audio/audio_recorder.dart';
import '../../../core/model/whisper_languages.dart';
import '../../../core/permissions/permission_service.dart';
import '../providers/meeting_provider.dart';
import '../models/meeting_session.dart';

const _kLanguagePrefKey = 'recording_language';

class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _noteToastTimer;
  int _seconds = 0;
  bool _isPaused = false;

  /// True only once the recorder is actually running — the UI must not
  /// pretend to record while the mic permission is still unresolved.
  bool _recordingStarted = false;
  final AudioRecorderService _recorder = AudioRecorderService();
  String? _recordingFileName;

  String _meetingTitle = 'New Meeting';
  WhisperLanguage _language = kWhisperLanguages.first;
  String? _pinnedNoteTime;

  /// Set when the mic permission was refused — returning from Settings
  /// (app resume) retries the start once.
  bool _permissionRefused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    _loadSavedLanguage();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startRecording();
    });
    // No _startTimer() here: the timer must only tick once the recorder is
    // truly running — not while a mic permission prompt is unresolved.
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _noteToastTimer?.cancel();
    WakelockPlus.disable();
    _recorder.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Returning from system Settings with the mic now allowed: retry.
    if (state == AppLifecycleState.resumed &&
        _permissionRefused &&
        !_recorder.isRecording) {
      _permissionRefused = false;
      _startRecording();
    }
  }

  Future<void> _loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLanguagePrefKey);
    if (code != null && mounted) {
      setState(() => _language = whisperLanguageFor(code));
    }
  }

  Future<void> _saveLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguagePrefKey, code);
  }

  Future<void> _startRecording() async {
    if (!mounted) return;

    // Cross-platform gate through the record package itself: on iOS and
    // Android it requests the runtime permission, on macOS it fires the
    // system TCC prompt. permission_handler has NO macOS implementation —
    // gating on it there never prompts and the app never even appears in
    // System Settings > Microphone.
    if (!await _recorder.hasPermission()) {
      if (!mounted) return;
      _permissionRefused = true;
      _showMicrophoneDialog();
      return;
    }
    _permissionRefused = false;

    _recordingFileName = 'meeting_${DateTime.now().millisecondsSinceEpoch}.wav';
    try {
      await _recorder.startRecording(_recordingFileName!);
      // Recording is real from here on — only now may the timer and the
      // REC UI reflect it.
      if (mounted) {
        setState(() => _recordingStarted = true);
      }
      _startTimer();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start recording: $e')),
        );
      }
    }
  }

  Future<void> _showMicrophoneDialog() async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Microphone access required'),
        content: const Text(
          'This app needs microphone access to record meetings. '
          'If no permission prompt appeared, allow it in Settings and come '
          'back — recording will start automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
              PermissionService.instance.openSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
    if (retry != true && mounted) {
      // Stay on the screen — the app-resume observer retries once the user
      // grants the permission and returns.
      _permissionRefused = true;
    }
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
    final secs = _seconds % 3600;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _stopRecording() async {
    // Stop pressed before the recorder ever started (permission prompt
    // still open, or refused): there is no audio and no meeting to create.
    if (!_recordingStarted) {
      _timer?.cancel();
      if (mounted) {
        setState(() {
          _seconds = 0;
          _isPaused = false;
        });
        if (_permissionRefused) _showMicrophoneDialog();
      }
      return;
    }
    final path = await _recorder.stopRecording();
    _timer?.cancel();
    if (mounted) {
      setState(() => _recordingStarted = false);
    }

    if (path != null) {
      final meeting = MeetingSession(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: _meetingTitle,
        createdAt: DateTime.now(),
        durationMs: _seconds * 1000,
        language: _language.code,
        audioPath: path,
        status: MeetingStatus.processing,
      );

      ref.read(currentMeetingProvider.notifier).value = meeting;
      if (mounted) {
        context.push(AppRouter.processing);
      }
    }
  }

  void _pinNote() {
    _noteToastTimer?.cancel();
    setState(() => _pinnedNoteTime = _formattedTime);
    _noteToastTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _pinnedNoteTime = null);
    });
  }

  Future<void> _editTitle() async {
    final controller = TextEditingController(text: _meetingTitle);
    final edited = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit meeting title'),
        content: TextField(
          controller: controller,
          autofocus: true,
          inputFormatters: [DeadKeySanitizingFormatter()],
          decoration: const InputDecoration(hintText: 'Meeting title'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (edited != null && edited.isNotEmpty && mounted) {
      setState(() => _meetingTitle = edited);
    }
  }

  Future<void> _pickLanguage() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  'Transcription language',
                  style: AppTypography.headlineSm.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  "Whisper writes the transcript in this language. 'Auto' uses "
                  'the Whisper default, which outputs English.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              ...kWhisperLanguages.map((language) {
                final selected = language.code == _language.code;
                return ListTile(
                  leading: Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: selected
                        ? AppColors.primary
                        : AppColors.outlineVariant,
                  ),
                  title: Text(
                    language.label,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  onTap: () {
                    setState(() => _language = language);
                    _saveLanguage(language.code);
                    Navigator.pop(context);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Live Record',
          style: AppTypography.headlineSm.copyWith(color: AppColors.onSurface),
        ),
        actions: [
          Padding(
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
                  Icon(Icons.lock_outline, size: 13, color: AppColors.tertiary),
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
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.paddingMd,
            AppSpacing.spaceSm,
            AppSpacing.paddingMd,
            AppSpacing.paddingLg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildKeepAwakeBanner(),
              const SizedBox(height: AppSpacing.spaceMd),
              _buildTitleRow(),
              const SizedBox(height: AppSpacing.spaceMd),
              _buildTimerRow(),
              const SizedBox(height: AppSpacing.spaceSm),
              _buildWaveformCard(),
              if (_pinnedNoteTime != null) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                _buildNoteToast(),
              ],
              const SizedBox(height: AppSpacing.spaceMd),
              _buildControlsPanel(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeepAwakeBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: AppRounded.borderRadiusFull,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          PulsingDot(size: 8, color: AppColors.tertiaryContainer),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Screen lock disabled • Local audio buffer active',
              style: AppTypography.labelSm.copyWith(color: AppColors.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.shield_outlined, size: 14, color: AppColors.tertiary),
          const SizedBox(width: 4),
          Text(
            'Protected',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.tertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleRow() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _editTitle,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _meetingTitle,
                    style: AppTypography.headlineSm.copyWith(
                      color: AppColors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        GestureDetector(
          onTap: _pickLanguage,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: AppRounded.borderRadiusFull,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.translate,
                  size: 13,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  _language.shortLabel,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  size: 14,
                  color: AppColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimerRow() {
    // Honest pill: READY until the recorder is truly running, then
    // RECORDING/PAUSED as before.
    final recording = _recordingStarted;
    final paused = recording && _isPaused;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          _formattedTime,
          style: AppTypography.displayLg.copyWith(
            color: AppColors.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        Text(
          'REC TIME',
          style: AppTypography.labelSm.copyWith(
            color: AppColors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: paused || !recording
                ? AppColors.surfaceContainerHigh
                : AppColors.errorContainer,
            borderRadius: AppRounded.borderRadiusFull,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PulsingDot(
                size: 8,
                color: paused || !recording
                    ? AppColors.outline
                    : AppColors.error,
                animate: recording && !paused,
              ),
              const SizedBox(width: 6),
              Text(
                !recording ? 'READY' : (paused ? 'PAUSED' : 'RECORDING'),
                style: AppTypography.labelSm.copyWith(
                  color: paused || !recording
                      ? AppColors.onSurfaceVariant
                      : AppColors.onErrorContainer,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWaveformCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.paddingMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: AppRounded.borderRadiusXxl,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.graphic_eq,
                size: 18,
                color: AppColors.primaryContainer,
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  'AudioWaveformWidget',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PulsingDot(size: 6, color: AppColors.tertiary),
                    const SizedBox(width: 4),
                    Text(
                      '-18 dB • Good Clarity',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.tertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AudioWaveformWidget(
            isAnimating: _recordingStarted && !_isPaused,
            height: 80,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          Row(
            children: [
              Icon(Icons.memory, size: 13, color: AppColors.tertiary),
              const SizedBox(width: 4),
              Text(
                'LiteRT 4-bit Engine',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.check_circle_outline,
                size: 13,
                color: AppColors.tertiary,
              ),
              const SizedBox(width: 4),
              Text(
                'Zero Cloud Packets',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.tertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoteToast() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: AppRounded.borderRadiusLg,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.bookmark_added,
            size: 16,
            color: AppColors.onSecondaryFixed,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Timestamp pinned at $_pinnedNoteTime',
              style: AppTypography.labelMd.copyWith(
                color: AppColors.onSecondaryFixed,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _pinnedNoteTime = null),
            child: Text(
              'Dismiss',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSecondaryFixed,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: AppRounded.borderRadiusXxl,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Note / bookmark button — pins the current timestamp.
          SizedBox(
            width: 48,
            height: 48,
            child: Material(
              color: AppColors.surfaceContainer,
              borderRadius: AppRounded.borderRadiusXl,
              child: InkWell(
                onTap: _pinNote,
                borderRadius: AppRounded.borderRadiusXl,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.star_outline,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                    Text(
                      'Note',
                      style: AppTypography.labelSm.copyWith(
                        fontSize: 9,
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Pause / Resume — lilac per the design.
          Expanded(
            flex: 1,
            child: SizedBox(
              height: 48,
              child: Material(
                color: AppColors.secondaryFixed,
                borderRadius: AppRounded.borderRadiusXl,
                child: InkWell(
                  onTap: () async {
                    if (!_recordingStarted) return; // nothing to pause yet
                    if (_isPaused) {
                      await _recorder.resumeRecording();
                    } else {
                      await _recorder.pauseRecording();
                    }
                    setState(() => _isPaused = !_isPaused);
                  },
                  borderRadius: AppRounded.borderRadiusXl,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isPaused
                              ? Icons.play_circle_outline
                              : Icons.pause_circle_outline,
                          size: 20,
                          color: AppColors.onSecondaryFixed,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _isPaused ? 'Resume' : 'Pause',
                            style: AppTypography.labelLg.copyWith(
                              color: AppColors.onSecondaryFixed,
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
          ),
          const SizedBox(width: 10),
          // Stop & Process — wider than Pause (flex 1 : 1.4).
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 48,
              child: Material(
                color: AppColors.primaryContainer,
                borderRadius: AppRounded.borderRadiusXl,
                child: InkWell(
                  onTap: _stopRecording,
                  borderRadius: AppRounded.borderRadiusXl,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 18,
                          color: AppColors.onPrimary,
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.stop,
                          size: 18,
                          color: AppColors.onPrimary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Stop & Process',
                            style: AppTypography.labelLg.copyWith(
                              color: AppColors.onPrimary,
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
          ),
        ],
      ),
    );
  }
}
