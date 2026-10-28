import 'dart:io';
import 'dart:typed_data';

/// Processes audio into overlapping chunks
/// Default: 30 second windows with 5 second overlap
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

  /// Calculate chunk size in bytes
  int get chunkSizeBytes {
    final samplesPerChunk = (sampleRate * chunkDurationMs) ~/ 1000;
    return samplesPerChunk * bytesPerSample;
  }

  /// Calculate overlap size in bytes
  int get overlapSizeBytes {
    final samplesPerOverlap = (sampleRate * overlapDurationMs) ~/ 1000;
    return samplesPerOverlap * bytesPerSample;
  }

  /// Split audio file into overlapping chunks
  Future<List<ChunkInfo>> processAudioFile(String audioPath) async {
    final file = File(audioPath);
    final bytes = await file.readAsBytes();

    final chunks = <ChunkInfo>[];
    int offset = 0;
    int chunkIndex = 0;

    while (offset < bytes.length) {
      final endOffset = (offset + chunkSizeBytes).clamp(0, bytes.length);
      final chunkBytes = bytes.sublist(offset, endOffset);

      if (chunkBytes.isNotEmpty) {
        chunks.add(
          ChunkInfo(
            index: chunkIndex,
            startOffset: offset,
            endOffset: endOffset,
            data: Uint8List.fromList(chunkBytes),
            startTimeMs: (offset / (sampleRate * bytesPerSample) * 1000)
                .toInt(),
            endTimeMs: (endOffset / (sampleRate * bytesPerSample) * 1000)
                .toInt(),
          ),
        );
        chunkIndex++;
      }

      // Move forward by chunk size minus overlap
      if (endOffset >= bytes.length) break;
      offset += chunkSizeBytes - overlapSizeBytes;
    }

    return chunks;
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
