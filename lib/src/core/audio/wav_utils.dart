import 'dart:typed_data';

/// WAV parsing for the STT pipeline.
///
/// `SpeechRecognizer.transcribe` takes raw PCM — 16 kHz, mono, 16-bit
/// little-endian — NOT a WAV file. [AudioRecorderService] already records in
/// exactly that format, so this class only has to locate the `data` chunk and
/// validate the format declared in the `fmt ` chunk.
///
/// The header is not always 44 bytes: macOS Core Audio inserts extra chunks,
/// so the parser walks the chunk list instead of assuming a fixed offset.
class WavUtils {
  /// Format required by Whisper STT.
  static const int targetSampleRate = 16000;
  static const int targetChannels = 1;
  static const int targetBitsPerSample = 16;

  /// Parsed WAV metadata + raw PCM payload.
  static const int formatPcm = 1;

  /// Extracts the raw PCM samples of a 16 kHz mono 16-bit WAV file.
  ///
  /// Throws [FormatException] when the file is not a WAV, has no `data`
  /// chunk, or was not recorded in the format STT requires (the recorder
  /// configuration guarantees it, so anything else is a bug worth surfacing).
  static Uint8List pcmFromWav(Uint8List wav) {
    final parsed = parseWav(wav);

    if (parsed.sampleRate != targetSampleRate ||
        parsed.channels != targetChannels ||
        parsed.bitsPerSample != targetBitsPerSample) {
      throw FormatException(
        'WAV must be $targetSampleRate Hz, $targetChannels channel(s), '
        '$targetBitsPerSample-bit for STT — got ${parsed.sampleRate} Hz, '
        '${parsed.channels} channel(s), ${parsed.bitsPerSample}-bit.',
      );
    }

    return parsed.pcmData;
  }

  /// Walks the RIFF chunk list of a WAV file.
  ///
  /// Returns the `fmt ` metadata and the `data` payload. Handles chunk
  /// ordering variations and odd-sized chunks (padded to an even byte count).
  static WavData parseWav(Uint8List wav) {
    if (wav.length < 12) {
      throw const FormatException('Invalid WAV data: too short');
    }

    final view = ByteData.sublistView(wav);
    if (String.fromCharCodes(wav, 0, 4) != 'RIFF' ||
        String.fromCharCodes(wav, 8, 12) != 'WAVE') {
      throw const FormatException('Invalid WAV: missing RIFF/WAVE header');
    }

    var offset = 12; // after 'RIFF', the size and 'WAVE'
    var sampleRate = 0;
    var channels = 0;
    var bitsPerSample = 0;
    var audioFormat = 0;
    Uint8List? pcmData;

    while (offset + 8 <= wav.length) {
      final id = String.fromCharCodes(wav, offset, offset + 4);
      final size = view.getUint32(offset + 4, Endian.little);
      final start = offset + 8;

      if (id == 'fmt ') {
        audioFormat = view.getUint16(start, Endian.little);
        channels = view.getUint16(start + 2, Endian.little);
        sampleRate = view.getUint32(start + 4, Endian.little);
        bitsPerSample = view.getUint16(start + 14, Endian.little);
      } else if (id == 'data') {
        // The declared size can exceed the actual buffer on truncated files.
        final end = start + size > wav.length ? wav.length : start + size;
        pcmData = Uint8List.sublistView(wav, start, end);
      }

      // Chunks are padded to an even byte size.
      offset = start + size + (size & 1);
    }

    if (pcmData == null) {
      throw const FormatException('WAV file has no data chunk');
    }
    if (sampleRate == 0 || channels == 0) {
      throw const FormatException('WAV file has no valid fmt chunk');
    }
    if (audioFormat != formatPcm && audioFormat != 0xFFFE) {
      throw FormatException('WAV audio format $audioFormat is not PCM');
    }

    return WavData(
      pcmData: pcmData,
      sampleRate: sampleRate,
      channels: channels,
      bitsPerSample: bitsPerSample,
    );
  }
}

/// Immutable result of [WavUtils.parseWav].
class WavData {
  final Uint8List pcmData;
  final int sampleRate;
  final int channels;
  final int bitsPerSample;

  const WavData({
    required this.pcmData,
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
  });

  /// Duration of the payload, in milliseconds.
  int get durationMs =>
      (pcmData.length / (sampleRate * channels * (bitsPerSample ~/ 8)) * 1000)
          .toInt();
}
