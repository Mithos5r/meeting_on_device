import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meeting_session.dart';

class MeetingNotifier extends StateNotifier<List<MeetingSession>> {
  MeetingNotifier() : super([]);

  void addMeeting(MeetingSession meeting) {
    state = [meeting, ...state];
  }

  void updateMeeting(MeetingSession meeting) {
    state = state.map((m) => m.id == meeting.id ? meeting : m).toList();
  }

  void removeMeeting(String id) {
    state = state.where((m) => m.id != id).toList();
  }

  MeetingSession? getMeeting(String id) {
    try {
      return state.firstWhere((m) => m.id == id);
    } catch (e) {
      return null;
    }
  }
}

final meetingProvider = StateNotifierProvider<MeetingNotifier, List<MeetingSession>>((ref) {
  return MeetingNotifier();
});

final currentMeetingProvider = StateProvider<MeetingSession?>((ref) => null);

final recordingStateProvider = StateProvider<bool>((ref) => false);

final processingProgressProvider = StateProvider<double>((ref) => 0.0);
