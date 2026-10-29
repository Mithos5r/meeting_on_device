import 'dart:io';
import 'dart:typed_data';

import 'wav_utils.dart';

/// Processes audio into overlapping chunks.
/// Default: 30 second windows with 5 second overlap (matches Whisper's
/// 30-second input window — longer audio is silently truncated by the model,
/// so splitting is the caller's job).
class ChunkProcessor {
  final int chunkDurationMs;
  final int overlapDurationMs;
  final int sampleRate;
  final int bytesPerSample;

  ChunkProcessor({
    this.chunkDurationMs = 30000, // 30 seconds
    this.overlapDurationMs = 5000, // 5 seconds
    this.sampleRate = 16000, // 16kHz for Whisper
    this.bytesPerSample = 2, // 16-bit
  });

  /// Calculate chunk size in bytes.
  int get chunkSizeBytes {
    final samplesPerChunk = (sampleRate * chunkDurationMs) ~/ 1000;
    return samplesPerChunk * bytesPerSample;
  }

  /// Calculate overlap size in bytes.
  int get overlapSizeBytes {
    final samplesPerOverlap = (sampleRate * overlapDurationMs) ~/ 1000;
    return samplesPerOverlap * bytesPerSample;
  }

  /// Split raw 16 kHz mono 16-bit PCM into overlapping chunks.
  ///
  /// Consecutive chunks advance by `chunk - overlap`, so a 5 s slice of audio
  /// is present in two neighboring chunks and no words spanning the boundary
  /// are lost.
  List<ChunkInfo> chunkPcm(Uint8List pcm) {
    final chunks = <ChunkInfo>[];
    if (pcm.isEmpty) return chunks;

    var offset = 0;
    var chunkIndex = 0;
    final stride = chunkSizeBytes - overlapSizeBytes;

    while (offset < pcm.length) {
      final endOffset = (offset + chunkSizeBytes).clamp(0, pcm.length);
      final chunkBytes = Uint8List.sublistView(pcm, offset, endOffset);

      chunks.add(
        ChunkInfo(
          index: chunkIndex,
          startOffset: offset,
          endOffset: endOffset,
          data: chunkBytes,
          startTimeMs: (offset / (sampleRate * bytesPerSample) * 1000).toInt(),
          endTimeMs: (endOffset / (sampleRate * bytesPerSample) * 1000).toInt(),
        ),
      );
      chunkIndex++;

      if (endOffset >= pcm.length) break;
      offset += stride;
    }

    return chunks;
  }

  /// Split a 16 kHz mono 16-bit WAV file into overlapping PCM chunks.
  ///
  /// The WAV header is parsed away first — never feed header bytes to STT.
  Future<List<ChunkInfo>> processAudioFile(String audioPath) async {
    final bytes = await File(audioPath).readAsBytes();
    final pcm = WavUtils.pcmFromWav(bytes);
    return chunkPcm(pcm);
  }
}

class ChunkInfo {
  final int index;
  final int startOffset;
  final int endOffset;
  final Uint8List data;
  final int startTimeMs;
  final int endTimeMs;

  ChunkInfo({
    required this.index,
    required this.startOffset,
    required this.endOffset,
    required this.data,
    required this.startTimeMs,
    required this.endTimeMs,
  });
}
