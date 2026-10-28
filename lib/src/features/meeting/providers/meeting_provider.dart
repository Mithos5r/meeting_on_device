import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/meeting_session.dart';
import '../../../core/storage/meeting_storage.dart';

final meetingStorageProvider = Provider<MeetingStorage>((ref) {
  return MeetingStorage();
});

class MeetingNotifier extends StateNotifier<List<MeetingSession>> {
  final MeetingStorage _storage;

  MeetingNotifier(this._storage) : super([]) {
    loadMeetings();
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

final meetingProvider =
    StateNotifierProvider<MeetingNotifier, List<MeetingSession>>((ref) {
      final storage = ref.watch(meetingStorageProvider);
      return MeetingNotifier(storage);
    });

final currentMeetingProvider = StateProvider<MeetingSession?>((ref) => null);

final recordingStateProvider = StateProvider<bool>((ref) => false);

final processingProgressProvider = StateProvider<double>((ref) => 0.0);
