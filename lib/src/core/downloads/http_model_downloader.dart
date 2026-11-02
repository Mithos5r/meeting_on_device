import 'dart:async';
import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads a model file with a plain `dart:io` [HttpClient], bypassing
/// `background_downloader` entirely.
///
/// Why this exists: on iOS 18.4+/26 a background_downloader task can sit
/// `TaskStatus.enqueued` forever (issue #529), and cancelling + re-enqueuing
/// does not un-stick the URLSession — the Whisper STT model (second download
/// of the setup flow) stalled every time. A direct streaming download is
/// immune to that queue bug and reports real byte-level progress.
///
/// The loop cooperates with [runInstallWithStallGuard]: every chunk calls
/// [touch] (keeping the activity watchdog fed), and the guard's cancellation
/// is honoured by checking [cancelToken] between chunks.
Future<void> downloadFileWithProgress({
  required Uri url,
  required File destination,
  required void Function() touch,
  required CancelToken cancelToken,
  void Function(int progress)? onProgress,
  Duration connectTimeout = const Duration(seconds: 30),
}) async {
  final client = HttpClient()
    ..connectionTimeout = connectTimeout
    ..autoUncompress = false;

  try {
    final request = await client.getUrl(url);
    request.followRedirects = true;
    request.maxRedirects = 10;
    final response = await request.close();

    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'HTTP ${response.statusCode} downloading ${url.host}',
        uri: url,
      );
    }

    final total = response.contentLength;
    var received = 0;
    var lastReported = -1;

    await destination.parent.create(recursive: true);
    final sink = destination.openWrite();

    try {
      await for (final chunk in response) {
        if (cancelToken.isCancelled) {
          throw const HttpException('Download cancelled');
        }
        touch();
        received += chunk.length;
        sink.add(chunk);

        if (onProgress != null && total > 0) {
          final percent = ((received / total) * 100).floor().clamp(0, 100);
          if (percent != lastReported) {
            lastReported = percent;
            onProgress(percent);
          }
        }
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      // Never leave a partial file behind — a retry must start clean.
      await sink.close().catchError((Object _) {});
      if (await destination.exists()) {
        await destination.delete();
      }
      rethrow;
    }

    if (total > 0 && received != total) {
      await destination.delete();
      throw HttpException(
        'Truncated download: $received of $total bytes',
        uri: url,
      );
    }
  } finally {
    client.close(force: true);
  }
}

/// Directory for app-managed model files (kept apart from the model
/// manager's own Documents/ targets so the two never collide).
Future<Directory> appModelsDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}/models');
}
