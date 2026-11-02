import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ai/ai_manager.dart';
import '../../../core/ai/llm_service.dart';
import '../../../core/ai/stt_service.dart';
import '../models/meeting_session.dart';
import 'meeting_provider.dart';

/// Live state of the meeting processing pipeline (app-scoped so it survives
/// "Run in background" — the screen is pure UI over this).
class ProcessingState {
  /// 0 = idle, 1-4 = that step in progress, 5 = all completed.
  final int currentStep;

  /// 0.0-1.0 STT chunk progress (step 2).
  final double sttProgress;

  /// Elapsed milliseconds per completed step, indexed 0-3.
  final List<int> stepDurationsMs;

  final bool cancelled;
  final bool finished;

  /// True only while a pipeline run is actually in flight. A FINISHED run
  /// must not block the next one (it used to: `currentStep` stayed at 5
  /// after `_discard`, so a second recording never processed and the
  /// screen kept showing the stale finished state).
  final bool running;

  const ProcessingState({
    this.currentStep = 0,
    this.sttProgress = 0,
    this.stepDurationsMs = const [],
    this.cancelled = false,
    this.finished = false,
    this.running = false,
  });

  ProcessingState copyWith({
    int? currentStep,
    double? sttProgress,
    List<int>? stepDurationsMs,
    bool? cancelled,
    bool? finished,
    bool? running,
  }) {
    return ProcessingState(
      currentStep: currentStep ?? this.currentStep,
      sttProgress: sttProgress ?? this.sttProgress,
      stepDurationsMs: stepDurationsMs ?? this.stepDurationsMs,
      cancelled: cancelled ?? this.cancelled,
      finished: finished ?? this.finished,
      running: running ?? this.running,
    );
  }
}

/// Runs the post-recording pipeline: chunk → Whisper STT → LLM analysis →
/// save. Owned by Riverpod (not the screen) so it keeps running in the
/// background and can be cancelled from anywhere.
class ProcessingPipelineNotifier extends Notifier<ProcessingState> {
  DateTime? _stepStart;

  @override
  ProcessingState build() => const ProcessingState();

  void cancel() {
    state = state.copyWith(cancelled: true);
  }

  Future<void> run(MeetingSession meeting) async {
    if (state.running) return; // a run is already in flight
    // Fresh, clean state for every run — the previous run's steps,
    // progress and cancellation flags must not leak into this one.
    state = const ProcessingState(running: true);

    _setStep(1);
    // Step 1 (segmentation) is instant — it runs inside the STT call.
    _setStep(2);

    try {
      var transcript = '';
      final audioPath = meeting.audioPath;
      if (audioPath != null) {
        transcript = await SttService.instance.transcribeAudio(
          audioPath,
          language: meeting.language,
          onProgress: (progress) {
            if (!state.cancelled) {
              state = state.copyWith(sttProgress: progress);
            }
          },
        );
      }
      if (state.cancelled) {
        _discard();
        return;
      }

      // Steps 3-4: LLM diarization + structured minutes, with a transcript
      // excerpt fallback when the LLM is unavailable.
      _setStep(3);
      var summary = _fallbackSummary(transcript);
      var keyPoints = <String>[];
      var actionItems = <ActionItem>[];
      var speakerSegments = <SpeakerSegment>[];
      var speakerRoles = <SpeakerRole>[];
      var llmTitle = '';
      try {
        await AiManager.instance.loadModels();
        final analysis = await LlmService().analyzeMeeting(transcript);
        if (analysis.summary.isNotEmpty) summary = analysis.summary;
        llmTitle = analysis.title;
        speakerRoles = analysis.speakers
            .map((s) => SpeakerRole(name: s.name, role: s.role))
            .toList();
        keyPoints = analysis.keyPoints;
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
        speakerSegments = analysis.speakerSegments
            .asMap()
            .entries
            .map(
              (e) => SpeakerSegment(
                speakerId: e.value.speaker,
                text: e.value.text,
                startTimeMs: 0,
                endTimeMs: 0,
              ),
            )
            .toList();
      } catch (_) {
        // LLM unavailable — transcript + fallback summary still get saved.
      }
      if (state.cancelled) {
        _discard();
        return;
      }

      _setStep(5);

      final completedMeeting = meeting.copyWith(
        status: MeetingStatus.completed,
        completedAt: DateTime.now(),
        title: llmTitle.isNotEmpty ? llmTitle : _fallbackTitle(meeting),
        fullTranscript: transcript,
        summary: summary,
        keyPoints: keyPoints,
        actionItems: actionItems,
        speakerSegments: speakerSegments,
        speakerRoles: speakerRoles,
      );
      await ref.read(meetingProvider.notifier).addMeeting(completedMeeting);
      _discard();
    } catch (e) {
      // Save the failed meeting so the user keeps a record of it.
      final failedMeeting = meeting.copyWith(
        status: MeetingStatus.error,
        completedAt: DateTime.now(),
        title: _fallbackTitle(meeting),
        summary: 'Processing failed: $e',
      );
      await ref.read(meetingProvider.notifier).addMeeting(failedMeeting);
      _discard();
    }
  }

  void _setStep(int step) {
    final now = DateTime.now();
    final durations = [...state.stepDurationsMs];
    if (_stepStart != null && state.currentStep >= 1) {
      final index = state.currentStep - 1;
      while (durations.length <= index) {
        durations.add(0);
      }
      durations[index] = now.difference(_stepStart!).inMilliseconds;
    }
    _stepStart = now;
    state = state.copyWith(currentStep: step, stepDurationsMs: durations);
  }

  /// Clears the current meeting and marks the run finished.
  void _discard() {
    ref.read(currentMeetingProvider.notifier).value = null;
    state = state.copyWith(finished: true, running: false);
  }

  String _fallbackSummary(String transcript) {
    if (transcript.isEmpty) return 'No speech detected in the recording.';
    final sentences = transcript.split(RegExp(r'[.!?]+\s'));
    final excerpt = sentences.take(3).join('. ').trim();
    return excerpt.isEmpty ? transcript : excerpt;
  }

  /// Date-based title when the LLM gives none (empty transcript or LLM
  /// unavailable) — more useful in the list than a bare "New Meeting".
  String _fallbackTitle(MeetingSession meeting) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final d = meeting.createdAt;
    return 'Meeting — ${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

final processingProvider =
    NotifierProvider<ProcessingPipelineNotifier, ProcessingState>(
      ProcessingPipelineNotifier.new,
    );
