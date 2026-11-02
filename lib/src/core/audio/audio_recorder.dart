import 'dart:async';
import 'dart:io';

import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String? _currentRecordingPath;

  bool get isRecording => _isRecording;
  String? get currentRecordingPath => _currentRecordingPath;

  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  Future<void> startRecording(String fileName) async {
    if (!await hasPermission()) {
      throw Exception('Microphone permission not granted');
    }

    final directory = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${directory.path}/audio');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }

    _currentRecordingPath = '${audioDir.path}/$fileName.wav';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 256000,
      ),
      path: _currentRecordingPath!,
    );

    _isRecording = true;
  }

  Future<String?> stopRecording() async {
    if (!_isRecording) return null;

    final path = await _recorder.stop();
    _isRecording = false;
    return path ?? _currentRecordingPath;
  }

  Future<void> pauseRecording() async {
    if (_isRecording) {
      await _recorder.pause();
    }
  }

  Future<void> resumeRecording() async {
    if (_isRecording) {
      await _recorder.resume();
    }
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }

  Stream<RecordState> get recordStateStream => _recorder.onStateChanged();

  /// Normalized live loudness while recording (0.0 = silence, 1.0 =
  /// clipping), sampled every [interval] and mapped from dBFS (~[-45, 0]).
  /// Feeds the live waveform — the bars are the sound actually heard.
  Stream<double> loudnessStream([
    Duration interval = const Duration(milliseconds: 160),
  ]) {
    return _recorder.onAmplitudeChanged(interval).map((amplitude) {
      final db = amplitude.current;
      if (db.isNaN || db.isInfinite) return 0.0;
      return ((db + 45) / 45).clamp(0.0, 1.0);
    });
  }
}
