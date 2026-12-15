import 'dart:async';

import 'app_error.dart';

/// Whether a Firestore write reached the server or only the local queue.
enum WriteOutcome { saved, queued }

/// Waits a short while for [write] to reach the server.
///
/// Firestore applies a write locally at once (offline persistence is on) but
/// its future only completes when the server confirms. Offline that never
/// happens, so a form waiting on it would spin until the connection returns,
/// and a user who backs out and adds it again ends up with a duplicate.
/// After [wait] the write is left to finish in the background and
/// [WriteOutcome.queued] is returned; a later failure is only reported.
/// Errors that arrive within [wait] (rules, validation) are rethrown.
Future<WriteOutcome> saveOrQueue(
  Future<void> write, {
  Duration wait = const Duration(seconds: 4),
}) async {
  try {
    await write.timeout(wait);
    return WriteOutcome.saved;
  } on TimeoutException {
    unawaited(write.catchError((Object e, StackTrace s) => reportError(e, s)));
    return WriteOutcome.queued;
  }
}
