import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../features/meeting/models/meeting_session.dart';

/// One JSON file per meeting, under `Documents/meetings/<id>.json`.
///
/// Replaces the single `meetings.json` array that used to hold every
/// meeting: a corrupted write could take the WHOLE history down, and every
/// save re-read and re-wrote the entire file (transcripts included). Now a
/// save touches exactly one small file, and a bad file costs exactly one
/// meeting.
///
/// Writes are atomic (write to `<id>.json.tmp`, then rename over the
/// target — rename replaces atomically), so a crash mid-write can never
/// leave a truncated JSON where a good one used to be.
///
/// The legacy single file is migrated once, on the first load: every
/// meeting becomes its own file and the old file is renamed to
/// `meetings.json.bak` — never read again, kept as an on-disk safety net.
class MeetingStorage {
  static const String _legacyFileName = 'meetings.json';
  static const String _legacyBackupName = 'meetings.json.bak';
  static const String _meetingsDirName = 'meetings';

  Future<Directory> _meetingsDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final dir = Directory('${documents.path}/$_meetingsDirName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  File _meetingFile(Directory dir, String id) => File('${dir.path}/$id.json');

  Future<List<MeetingSession>> loadMeetings() async {
    await _migrateLegacyFileIfNeeded();
    final dir = await _meetingsDirectory();

    final meetings = <MeetingSession>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final decoded = json.decode(await entity.readAsString());
        if (decoded is Map<String, dynamic>) {
          meetings.add(MeetingSession.fromJson(decoded));
        }
      } catch (_) {
        // A corrupt file costs one meeting, not the whole history.
      }
    }
    // Newest first.
    meetings.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return meetings;
  }

  Future<void> saveMeeting(MeetingSession meeting) async {
    final dir = await _meetingsDirectory();
    final file = _meetingFile(dir, meeting.id);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(json.encode(meeting.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  Future<void> deleteMeeting(String id) async {
    final dir = await _meetingsDirectory();
    final file = _meetingFile(dir, id);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// One-time import of the pre-per-file `meetings.json`: each meeting
  /// becomes its own file (existing files win), and the legacy file is
  /// renamed to `.bak` so it is never read again. Unreadable legacy data
  /// is left untouched — per-meeting storage works regardless.
  Future<void> _migrateLegacyFileIfNeeded() async {
    final documents = await getApplicationDocumentsDirectory();
    final legacy = File('${documents.path}/$_legacyFileName');
    if (!await legacy.exists()) return;

    try {
      final List<dynamic> jsonList = json.decode(await legacy.readAsString());
      final dir = await _meetingsDirectory();
      for (final item in jsonList) {
        if (item is! Map<String, dynamic>) continue;
        final meeting = MeetingSession.fromJson(item);
        final file = _meetingFile(dir, meeting.id);
        if (!await file.exists()) {
          await file.writeAsString(json.encode(meeting.toJson()), flush: true);
        }
      }
      await legacy.rename('${documents.path}/$_legacyBackupName');
    } catch (_) {
      // Corrupt legacy file: leave it, retry on the next load (cheap).
    }
  }
}
