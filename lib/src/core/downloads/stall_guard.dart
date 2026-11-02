import 'dart:async';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';

/// Guards a model-install future against the background_downloader iOS stall.
///
/// On iOS 18.4+/26 a task can sit `TaskStatus.enqueued` forever without ever
/// running (background_downloader#529 — reported with files >100 MB), and
/// flutter_edge_ai's internal watchdog only arms after a pause/resume cycle,
/// so an initially-stalled enqueue would otherwise wait indefinitely with no
/// error and no progress.
///
/// [run] receives a [touch] callback (call it on EVERY progress tick) and a
/// fresh [CancelToken] to wire into the install builder; it must start the
/// install and return its future. If no progress arrives within [timeout],
/// the token is cancelled and the stall is retried once — a fresh enqueue
/// frequently un-sticks the iOS URLSession (see background_downloader#380) —
/// and a second stall surfaces as a [TimeoutException] instead of hanging.
Future<T> runInstallWithStallGuard<T>({
  required Future<T> Function(void Function() touch, CancelToken token) run,
  Duration timeout = const Duration(seconds: 90),
  int retries = 1,
}) async {
  assert(retries >= 0);
  Object? lastStall;

  for (var attempt = 0; attempt <= retries; attempt++) {
    if (attempt > 0) {
      // Give the cancelled task a moment to tear down before re-enqueueing.
      await Future<void>.delayed(const Duration(seconds: 1));
    }

    final token = CancelToken();
    var lastActivity = DateTime.now();
    void touch() => lastActivity = DateTime.now();

    final completion = Completer<T>();
    Timer? watchdog;

    try {
      // The install future drives the completer; the watchdog only fires on
      // a stall. Whichever finishes first wins, and the loser's eventual
      // error is absorbed — no unhandled async exceptions.
      final future = run(touch, token);
      future.then(
        completion.complete,
        onError: (Object error, StackTrace stackTrace) {
          if (!completion.isCompleted) {
            completion.completeError(error, stackTrace);
          }
        },
      );

      watchdog = Timer.periodic(const Duration(seconds: 5), (_) {
        if (completion.isCompleted) return;
        if (DateTime.now().difference(lastActivity) > timeout) {
          token.cancel(
            'No download progress for ${timeout.inSeconds}s — '
            'cancelling stalled task',
          );
          if (!completion.isCompleted) {
            completion.completeError(
              TimeoutException(
                'Model download stalled: no progress for '
                '${timeout.inSeconds}s while the task never left the queue '
                '(known background_downloader iOS issue #529).',
              ),
            );
          }
        }
      });

      return await completion.future;
    } on TimeoutException catch (e) {
      lastStall = e;
      continue; // stall → retry with a fresh task/token
    } finally {
      watchdog?.cancel();
    }
  }

  throw lastStall!;
}
