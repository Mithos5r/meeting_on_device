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

  const ProcessingState({
    this.currentStep = 0,
    this.sttProgress = 0,
    this.stepDurationsMs = const [],
    this.cancelled = false,
    this.finished = false,
  });

  ProcessingState copyWith({
    int? currentStep,
    double? sttProgress,
    List<int>? stepDurationsMs,
    bool? cancelled,
    bool? finished,
  }) {
    return ProcessingState(
      currentStep: currentStep ?? this.currentStep,
      sttProgress: sttProgress ?? this.sttProgress,
      stepDurationsMs: stepDurationsMs ?? this.stepDurationsMs,
      cancelled: cancelled ?? this.cancelled,
      finished: finished ?? this.finished,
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
    if (state.currentStep > 0) return; // already running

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
      try {
        await AiManager.instance.loadModels();
        final analysis = await LlmService().analyzeMeeting(transcript);
        if (analysis.summary.isNotEmpty) summary = analysis.summary;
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
        fullTranscript: transcript,
        summary: summary,
        keyPoints: keyPoints,
        actionItems: actionItems,
        speakerSegments: speakerSegments,
      );
      await ref.read(meetingProvider.notifier).addMeeting(completedMeeting);
      _discard();
    } catch (e) {
      // Save the failed meeting so the user keeps a record of it.
      final failedMeeting = meeting.copyWith(
        status: MeetingStatus.error,
        completedAt: DateTime.now(),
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
    state = state.copyWith(finished: true);
  }

  String _fallbackSummary(String transcript) {
    if (transcript.isEmpty) return 'No speech detected in the recording.';
    final sentences = transcript.split(RegExp(r'[.!?]+\s'));
    final excerpt = sentences.take(3).join('. ').trim();
    return excerpt.isEmpty ? transcript : excerpt;
  }
}

final processingProvider =
    NotifierProvider<ProcessingPipelineNotifier, ProcessingState>(
      ProcessingPipelineNotifier.new,
    );
