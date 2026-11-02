import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/meeting_session.dart';
import '../../../core/storage/meeting_storage.dart';

final meetingStorageProvider = Provider<MeetingStorage>((ref) {
  return MeetingStorage();
});

class MeetingNotifier extends Notifier<List<MeetingSession>> {
  // NOT `late final`: Riverpod re-runs build() on invalidate/refresh with
  // the SAME notifier instance — a late FINAL assigned in build() throws
  // LateInitializationError on the second run (it crashed the app after
  // the delete-all wipe).
  late MeetingStorage _storage;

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
