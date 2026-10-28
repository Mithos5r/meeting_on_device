import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/meeting_session.dart';
import '../../../core/storage/meeting_storage.dart';

final meetingStorageProvider = Provider<MeetingStorage>((ref) {
  return MeetingStorage();
});

class MeetingNotifier extends Notifier<List<MeetingSession>> {
  late final MeetingStorage _storage;

  @override
  List<MeetingSession> build() {
    _storage = ref.watch(meetingStorageProvider);
    _init();
    return [];
  }

  Future<void> _init() async {
    final meetings = await _storage.loadMeetings();
    state = meetings;
  }

  Future<void> loadMeetings() async {
    final meetings = await _storage.loadMeetings();
    state = meetings;
  }

  Future<void> addMeeting(MeetingSession meeting) async {
    state = [meeting, ...state];
    await _storage.saveMeeting(meeting);
  }

  Future<void> updateMeeting(MeetingSession meeting) async {
    state = state.map((m) => m.id == meeting.id ? meeting : m).toList();
    await _storage.saveMeeting(meeting);
  }

  Future<void> removeMeeting(String id) async {
    state = state.where((m) => m.id != id).toList();
    await _storage.deleteMeeting(id);
  }

  MeetingSession? getMeeting(String id) {
    try {
      return state.firstWhere((m) => m.id == id);
    } catch (e) {
      return null;
    }
  }
}

final meetingProvider = NotifierProvider<MeetingNotifier, List<MeetingSession>>(
  MeetingNotifier.new,
);

class CurrentMeetingNotifier extends Notifier<MeetingSession?> {
  @override
  MeetingSession? build() => null;

  set value(MeetingSession? meeting) => state = meeting;
}

final currentMeetingProvider =
    NotifierProvider<CurrentMeetingNotifier, MeetingSession?>(
      CurrentMeetingNotifier.new,
    );

class RecordingStateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void setRecording(bool recording) => state = recording;
}

final recordingStateProvider = NotifierProvider<RecordingStateNotifier, bool>(
  RecordingStateNotifier.new,
);

class ProcessingProgressNotifier extends Notifier<double> {
  @override
  double build() => 0.0;

  void setProgress(double progress) => state = progress;
}

final processingProgressProvider =
    NotifierProvider<ProcessingProgressNotifier, double>(
      ProcessingProgressNotifier.new,
    );
