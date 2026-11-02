import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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

  /// Per-sample decay of the rolling peak (~160 ms apart): ~11 s half-life.
  static const double _kPeakDecay = 0.99;

  /// Peak floor, -40 dB in linear amplitude: the loudest gain the
  /// normalization will ever apply. Room noise below this never gets
  /// amplified into a full-looking waveform.
  static const double _kPeakFloor = 0.01;

  /// Normalized live loudness while recording (0.0 = silence, 1.0 = at the
  /// recent peak), sampled every [interval]. Feeds the live waveform —
  /// the bars are the sound actually heard.
  ///
  /// ADAPTIVE: dBFS becomes linear amplitude and is divided by a
  /// slowly-decaying recent PEAK, so the bars keep good contrast at any
  /// input level — a quiet mic (normal speech far below -30 dBFS) still
  /// fills the display instead of hugging the floor, while anything well
  /// under the recent peak (pauses, room noise) stays visibly low.
  Stream<double> loudnessStream([
    Duration interval = const Duration(milliseconds: 160),
  ]) {
    var peak = _kPeakFloor;
    return _recorder.onAmplitudeChanged(interval).map((amplitude) {
      final db = amplitude.current;
      if (db.isNaN || db.isInfinite) return 0.0;
      final amp = math.pow(10.0, db / 20.0).toDouble();
      peak = math.max(math.max(peak * _kPeakDecay, amp), _kPeakFloor);
      return (amp / peak).clamp(0.0, 1.0);
    });
  }
}
