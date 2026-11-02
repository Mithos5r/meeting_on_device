import 'dart:async';
import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads a model file with a plain `dart:io` [HttpClient], bypassing
/// `background_downloader` entirely.
///
/// Why this exists: on iOS 18.4+/26 background_downloader tasks were
/// repeatedly observed sitting `TaskStatus.enqueued` forever — as the second
/// download of a session AND (fresh simulator, restarted) as the first —
/// which matches the open conditions-dependent issue
/// [background_downloader#529] (large files, iOS 18.4+). Cancel + re-enqueue
/// does not un-stick the URLSession, and the package's deterministic task
/// IDs make a retried task a duplicate of the cancelled one. A direct
/// streaming download is immune to all of that.
///
/// Downloads go to `<destination>.part` and support **Range resume**: a
/// stall/cancel keeps the partial file, so the next attempt continues where
/// the previous one stopped (the LLM is 2.59 GB — restarting from zero on
/// every retry would be painful). Only an HTTP-level error that invalidates
/// the partial (e.g. 416, or a 206 from an unexpected offset) deletes it.
///
/// **Redirects are followed manually.** Dart's HttpClient pre-populates
/// every request with `accept-encoding: gzip` (SDK
/// `_HttpClientConnection.send`) and `_openUrlFromRequest` only copies a
/// user header onto the redirected request when that request does not
/// already carry the header — so a user-set `Accept-Encoding: identity`
/// (and `Range`) is silently dropped after the first hop. Hugging Face then
/// gzips SMALL files (observed in the wild: a 662,073-byte gzip body saved
/// where a 2,480,466-byte tokenizer.json was expected; the package
/// registers it because the file merely exists, and Whisper explodes at
/// load time with a utf-8 decode error). Re-applying the headers on every
/// hop is the only way they survive. As a net under all of that, a body
/// that STILL arrives gzip-compressed (magic `1f 8b`) is decompressed into
/// the destination instead of ever being persisted.
///
/// The loop cooperates with [runInstallWithStallGuard]: every chunk calls
/// [touch] (keeping the activity watchdog fed), and the guard's
/// cancellation is honoured by checking [cancelToken] between chunks and
/// between redirect hops.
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

  final partial = File('${destination.path}.part');
  await destination.parent.create(recursive: true);

  try {
    var startByte = 0;
    if (await partial.exists()) {
      // A gzip partial cannot be Range-resumed (two gzip runs of the same
      // content are not byte-identical) — restart from zero instead.
      if (await looksLikeGzip(partial)) {
        await partial.delete();
      } else {
        startByte = await partial.length();
      }
    }

    final response = await _openFollowingRedirectsManually(
      client: client,
      url: url,
      startByte: startByte,
      touch: touch,
      cancelToken: cancelToken,
    );

    final resumed = response.statusCode == HttpStatus.partialContent;
    if (resumed) {
      // A 206 must continue exactly where the partial ends; anything else
      // would append bytes that are not a continuation of it.
      final rangeStart = _contentRangeStart(
        response.headers.value(HttpHeaders.contentRangeHeader),
      );
      if (rangeStart == null || rangeStart != startByte) {
        if (await partial.exists()) {
          await partial.delete();
        }
        throw HttpException(
          'Server resumed at $rangeStart but the partial ends at '
          '$startByte — dropped, will restart',
          uri: url,
        );
      }
    } else if (response.statusCode == HttpStatus.ok) {
      // 200: the server ignored the range (or none was sent) — a fresh
      // full-body download; any earlier partial is worthless.
      if (startByte > 0) {
        startByte = 0;
        await partial.delete();
      }
    } else {
      // 416 (range not satisfiable — partial already complete?) or any
      // other error: drop the partial and let the caller retry from zero.
      if (await partial.exists()) {
        await partial.delete();
      }
      throw HttpException(
        'HTTP ${response.statusCode} downloading ${url.host}',
        uri: url,
      );
    }

    final remaining = response.contentLength;
    final total = remaining > 0 ? startByte + remaining : -1;
    var received = startByte;
    var lastReported = -1;

    final sink = partial.openWrite(
      mode: resumed ? FileMode.append : FileMode.write,
    );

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
      // Never leave a half-open sink. The partial KEEPS its bytes — they
      // are a valid prefix the next attempt resumes from.
      await sink.close().catchError((Object _) {});
      rethrow;
    }

    if (remaining > 0 && received - startByte != remaining) {
      // Short read, but the partial is still a valid prefix: keep it, fail
      // this attempt, resume on the next one.
      throw HttpException(
        'Truncated download: ${received - startByte} of $remaining bytes',
        uri: url,
      );
    }

    if (await looksLikeGzip(partial)) {
      // identity lost to an intermediary after all — decompress rather
      // than persist a compressed model file.
      try {
        await _decompressInto(partial, destination);
      } catch (_) {
        // A corrupt gzip stream is worthless — drop it so the next attempt
        // starts clean instead of resuming these bytes.
        if (await partial.exists()) {
          await partial.delete();
        }
        rethrow;
      }
      await partial.delete();
    } else {
      // Complete: the partial becomes the model file.
      if (await destination.exists()) {
        await destination.delete();
      }
      await partial.rename(destination.path);
    }
  } finally {
    client.close(force: true);
  }
}

/// Opens [url], following 3xx redirects **by hand** so that
/// `Accept-Encoding: identity` and `Range` are re-applied on every hop.
///
/// Auto-follow cannot work here: the SDK pre-adds `accept-encoding: gzip`
/// to each new request and never overwrites it with the previous request's
/// value (see the file comment) — the redirect target would receive
/// gzip-preference and Hugging Face happily compresses small files. Every
/// hop also honours [cancelToken] and feeds [touch], keeping the stall
/// watchdog armed while redirects resolve.
Future<HttpClientResponse> _openFollowingRedirectsManually({
  required HttpClient client,
  required Uri url,
  required int startByte,
  required void Function() touch,
  required CancelToken cancelToken,
  int maxRedirects = 10,
}) async {
  var currentUrl = url;
  final visited = <Uri>{url};
  var redirectsLeft = maxRedirects;

  while (true) {
    if (cancelToken.isCancelled) {
      throw const HttpException('Download cancelled');
    }
    touch();

    final request = await client.getUrl(currentUrl);
    request.followRedirects = false;
    if (startByte > 0) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$startByte-');
    }
    // Hugging Face gzips SMALL files whenever the client accepts gzip —
    // and Dart's HttpClient advertises gzip by default even with
    // autoUncompress off. Ask for the bytes as they are, the same fix the
    // package's own size probe applies; Content-Length then equals the
    // real size, keeping the truncation check and the Range resume exact.
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final response = await request.close();

    final location = response.headers.value(HttpHeaders.locationHeader);
    if (!response.isRedirect || location == null) {
      return response;
    }
    if (redirectsLeft == 0) {
      await response.drain();
      throw HttpException(
        'Too many redirects downloading ${url.host}',
        uri: url,
      );
    }
    await response.drain(); // free the connection for the next hop
    final next = currentUrl.resolve(location);
    if (!visited.add(next)) {
      throw HttpException('Redirect loop detected at $next', uri: url);
    }
    currentUrl = next;
    redirectsLeft--;
  }
}

/// Streams [gzipFile] through [gzip.decoder] into [destination].
Future<void> _decompressInto(File gzipFile, File destination) async {
  final sink = destination.openWrite();
  try {
    await gzipFile.openRead().transform(gzip.decoder).pipe(sink);
  } catch (_) {
    await sink.close().catchError((Object _) {});
    rethrow;
  }
}

int? _contentRangeStart(String? header) {
  if (header == null) return null;
  final parts = header.trim().split(RegExp(r'\s+'));
  if (parts.length < 2 || parts[0].toLowerCase() != 'bytes') return null;
  final range = parts[1].split('-');
  if (range.isEmpty) return null;
  return int.tryParse(range[0]);
}

/// Downloads [url] into [destination] and **verifies the result** with
/// [healthCheck] before handing it back.
///
/// The model manager only checks that a file EXISTS on install, so a
/// garbage body (an HTML error page, a wrong-but-complete file) would
/// register fine and explode much later, at model-load time. A download
/// that completes but fails [healthCheck] is discarded and retried, up to
/// [maxAttempts] times — never resuming the suspect bytes of a failed
/// attempt. Download-level errors (cancelled, stalled, HTTP) are NOT
/// retried here; the stall guard and the caller's error flow own those.
Future<void> downloadHealthyFile({
  required Uri url,
  required File destination,
  required Future<bool> Function(File file) healthCheck,
  required void Function() touch,
  required CancelToken cancelToken,
  void Function(int progress)? onProgress,
  int maxAttempts = 3,
}) async {
  // Already on disk and healthy — swapping to a model that was downloaded
  // before, or re-registering after an interrupted swap: nothing to fetch.
  if (await destination.exists() && await healthCheck(destination)) {
    final stalePart = File('${destination.path}.part');
    if (await stalePart.exists()) {
      await stalePart.delete();
    }
    return;
  }
  for (var attempt = 1; attempt <= maxAttempts; attempt++) {
    if (attempt > 1) {
      // The bytes of the previous attempt are suspect — never resume them.
      final partial = File('${destination.path}.part');
      if (await partial.exists()) {
        await partial.delete();
      }
      if (await destination.exists()) {
        await destination.delete();
      }
    }
    await downloadFileWithProgress(
      url: url,
      destination: destination,
      touch: touch,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
    if (await healthCheck(destination)) return;
  }
  if (await destination.exists()) {
    await destination.delete();
  }
  throw FileSystemException(
    'Downloaded file failed its health check after $maxAttempts attempts',
    destination.path,
  );
}

// ---------------------------------------------------------------------------
// File health checks.
//
// The package only verifies that an installed file EXISTS, so a file saved
// by an earlier buggy download (a gzip body, a truncated stream) registers
// fine and explodes much later, at model-load time. These checks let the
// services detect that and overwrite just the bad file in place.
// ---------------------------------------------------------------------------

/// Whether [file] starts with the gzip magic (0x1F 0x8B) — the signature of
/// a compressed body saved verbatim by a download that accepted gzip.
Future<bool> looksLikeGzip(File file) async {
  if (!await file.exists()) return false;
  final handle = await file.open();
  try {
    final bytes = await handle.read(2);
    return bytes.length == 2 && bytes[0] == 0x1F && bytes[1] == 0x8B;
  } finally {
    await handle.close();
  }
}

/// A tokenizer file is healthy when it is plain UTF-8 JSON: not gzip, not
/// truncated mid-multibyte-character, not an HTML error page.
Future<bool> isHealthyTokenizerFile(File file) async {
  if (!await file.exists()) return false;
  if (await looksLikeGzip(file)) return false;
  try {
    final content = await file.readAsString(); // throws on invalid UTF-8
    final trimmed = content.trimLeft();
    return trimmed.startsWith('{') || trimmed.startsWith('[');
  } on FormatException {
    return false;
  } on FileSystemException {
    return false;
  }
}

/// A model binary is healthy when it is not a compressed body and has a
/// plausible size.
Future<bool> isHealthyModelFile(
  File file, {
  int minimumBytes = 1024 * 1024,
}) async {
  if (!await file.exists()) return false;
  if (await looksLikeGzip(file)) return false;
  return await file.length() >= minimumBytes;
}

/// Directory for app-managed model files (kept apart from the model
/// manager's own Documents/ targets so the two never collide).
Future<Directory> appModelsDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}/models');
}
