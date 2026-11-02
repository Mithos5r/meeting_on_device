import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../features/meeting/models/meeting_session.dart';

class MeetingStorage {
  static const String _fileName = 'meetings.json';

  Future<File> get _localFile async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<List<MeetingSession>> loadMeetings() async {
    try {
      final file = await _localFile;
      if (!await file.exists()) {
        return [];
      }
      final contents = await file.readAsString();
      final List<dynamic> jsonList = json.decode(contents);
      // Newest first: saves append to the end of the array, so the file
      // order is oldest-first without this sort.
      return jsonList.map((json) => MeetingSession.fromJson(json)).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      return [];
    }
  }

  Future<void> saveMeetings(List<MeetingSession> meetings) async {
    try {
      final file = await _localFile;
      final jsonList = meetings.map((m) => m.toJson()).toList();
      await file.writeAsString(json.encode(jsonList));
    } catch (e) {
      // Ignore errors
    }
  }

  Future<void> saveMeeting(MeetingSession meeting) async {
    final meetings = await loadMeetings();
    final index = meetings.indexWhere((m) => m.id == meeting.id);
    if (index >= 0) {
      meetings[index] = meeting;
    } else {
      meetings.add(meeting);
    }
    await saveMeetings(meetings);
  }

  Future<void> deleteMeeting(String id) async {
    final meetings = await loadMeetings();
    meetings.removeWhere((m) => m.id == id);
    await saveMeetings(meetings);
  }

  Future<String> getAudioDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${directory.path}/audio');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    return audioDir.path;
  }
}
