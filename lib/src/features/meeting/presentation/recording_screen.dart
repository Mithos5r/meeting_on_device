import 'dart:async';
import 'dart:io';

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

class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  int _seconds = 0;
  bool _isPaused = false;

  /// True only once the recorder is actually running — the UI must not
  /// pretend to record while the mic permission is still unresolved.
  bool _recordingStarted = false;
  final AudioRecorderService _recorder = AudioRecorderService();
  String? _recordingFileName;

  /// Live waveform feed: normalized mic loudness, rolling buffer (newest
  /// last, capped at 64 bars — the widget shows the newest on the right).
  StreamSubscription<double>? _loudnessSub;
  final List<double> _liveLevels = [];

  /// Notes written during the recording; they ride along with the meeting
  /// when recording stops (only notes with content are kept).
  final List<String> _pendingNotes = [];

  WhisperLanguage _language = kWhisperLanguages.first;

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
    _loudnessSub?.cancel();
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
    final code = prefs.getString(kRecordingLanguagePrefKey);
    if (code != null && mounted) {
      setState(() => _language = whisperLanguageFor(code));
    }
  }

  Future<void> _saveLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kRecordingLanguagePrefKey, code);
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
      // A FRESH run: this screen instance survives between recordings (the
      // shell keeps tab state), so the previous run's counter, pause state
      // and notes must never leak into this one — the timer used to start
      // from the previous total, which is exactly the misbehaving counter
      // that was reported.
      if (mounted) {
        setState(() {
          _recordingStarted = true;
          _seconds = 0;
          _isPaused = false;
          _pendingNotes.clear();
        });
      }
      _startTimer();
      _listenToLoudness();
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
    // A second start must never double-speed the clock (two periodic
    // timers ticking the same counter).
    _timer?.cancel();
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

  /// Real duration from the recorded WAV: 16 kHz mono 16-bit → 32,000
  /// bytes/second after the 44-byte header. Falls back to the UI timer's
  /// count only if the file cannot be read.
  Future<int> _audioDurationMs(String path) async {
    try {
      final bytes = await File(path).length();
      final samples = (bytes - 44) / 2;
      return (samples / 16000 * 1000).round();
    } catch (_) {
      return _seconds * 1000;
    }
  }

  Future<void> _stopRecording() async {
    // Stop pressed before the recorder ever started (permission prompt
    // still open, or refused): there is no audio and no meeting to create.
    if (!_recordingStarted) {
      _timer?.cancel();
      _loudnessSub?.cancel();
      if (mounted) {
        setState(() {
          _seconds = 0;
          _isPaused = false;
          _liveLevels.clear();
          _pendingNotes.clear();
        });
        if (_permissionRefused) _showMicrophoneDialog();
      }
      return;
    }
    final path = await _recorder.stopRecording();
    _timer?.cancel();
    _loudnessSub?.cancel();
    if (mounted) {
      setState(() => _recordingStarted = false);
    }

    if (path != null) {
      final meeting = MeetingSession(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'New Meeting', // the pipeline replaces it (LLM title/date)
        createdAt: DateTime.now(),
        // Real duration from the recorded file, not from the UI timer:
        // the timer can lose ticks while the app is unfocused — the WAV
        // on disk cannot lie.
        durationMs: await _audioDurationMs(path),
        language: _language.code,
        audioPath: path,
        notes: _pendingNotes,
        status: MeetingStatus.processing,
      );

      ref.read(currentMeetingProvider.notifier).value = meeting;
      if (mounted) {
        context.push(AppRouter.processing);
      }
    }
  }

  /// Live waveform: normalized mic loudness feeds a rolling buffer. Values
  /// are ignored while paused so resuming continues the visual flow.
  void _listenToLoudness() {
    _loudnessSub?.cancel();
    _liveLevels.clear();
    _loudnessSub = _recorder.loudnessStream().listen((level) {
      if (!mounted || _isPaused) return;
      setState(() {
        _liveLevels.add(level);
        if (_liveLevels.length > 64) {
          _liveLevels.removeAt(0);
        }
      });
    });
  }

  /// Note button: a fresh writable box per tap; only notes with content
  /// are kept, and they ride along with the meeting when recording stops.
  Future<void> _addNote() async {
    final controller = TextEditingController();
    final note = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        void submit() => Navigator.pop(sheetContext, controller.text.trim());
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.paddingMd,
            right: AppSpacing.paddingMd,
            top: AppSpacing.paddingLg,
            bottom:
                MediaQuery.of(sheetContext).viewInsets.bottom +
                AppSpacing.paddingLg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add note',
                style: AppTypography.headlineSm.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              Text(
                'Saved with the meeting when you stop recording.',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                inputFormatters: [DeadKeySanitizingFormatter()],
                decoration: const InputDecoration(
                  hintText: 'Write a note…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurface,
                ),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  TextButton(onPressed: submit, child: const Text('Save')),
                ],
              ),
            ],
          ),
        );
      },
    );
    if (note != null && note.isNotEmpty && mounted) {
      setState(() => _pendingNotes.add(note));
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
                  'Used when transcribing this recording. Auto uses the '
                  "device's language.",
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              // Flexible + shrinkWrap: sizes to content when it fits, scrolls
              // when the options exceed the sheet's max height (7 tiles + a
              // header overflow a non-scrollable Column by ~44 px).
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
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
                  ],
                ),
              ),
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
          // Language picker lives here now (moved from the old
          // editable-title row, which is gone — the LLM titles meetings).
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.spaceSm),
            child: GestureDetector(
              onTap: _pickLanguage,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppRounded.borderRadiusFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.translate, size: 13, color: AppColors.tertiary),
                    const SizedBox(width: 4),
                    Text(
                      _language.shortLabel,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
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
          ),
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
              _buildTimerRow(),
              const SizedBox(height: AppSpacing.spaceSm),
              _buildWaveformCard(),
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
            // Real mic loudness while recording; decorative (collapsed)
            // bars otherwise. A FRESH list on every rebuild — the widget
            // repaints on identity change, so an in-place mutation would
            // never be seen (that is exactly what froze the bars).
            levels: _recordingStarted ? List<double>.of(_liveLevels) : null,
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
                onTap: _addNote,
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
                      _pendingNotes.isEmpty
                          ? 'Note'
                          : 'Note · ${_pendingNotes.length}',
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
