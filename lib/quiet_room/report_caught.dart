// The one way hand-written code reports an error it caught (standards S4).
// Source plan: docs/plans/2026-11-28-habitcrafts-standards-hardening.md.
//
// On a phone the error goes to Crashlytics as non-fatal, with the reason.
// On the web, where Crashlytics does not run, it goes to the console.
// A catch that neither reports, rethrows nor throws carries a `// quiet:`
// comment with the reason instead.

import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Sends one caught error to the crash reporter.
typedef CrashRecorder = Future<void> Function(
  Object error,
  StackTrace stack, {
  required String reason,
  required bool fatal,
});

/// Replaces Crashlytics in tests, so they run without a Firebase app.
@visibleForTesting
CrashRecorder? debugCrashRecorderOverride;

/// Replaces `kIsWeb` in tests, so both branches run on the test host.
@visibleForTesting
bool? debugIsWebOverride;

Future<void> _crashlytics(
  Object error,
  StackTrace stack, {
  required String reason,
  required bool fatal,
}) =>
    FirebaseCrashlytics.instance
        .recordError(error, stack, reason: reason, fatal: fatal);

/// Reports [error] as non-fatal with [reason], then returns.
///
/// It never throws, so a catch block can call it and carry on.
void reportCaught(Object error, StackTrace stack, {required String reason}) {
  if (debugIsWebOverride ?? kIsWeb) {
    debugPrint('reportCaught: $reason: $error\n$stack');
    return;
  }
  final recorder = debugCrashRecorderOverride ?? _crashlytics;
  try {
    unawaited(
      recorder(error, stack, reason: reason, fatal: false).catchError(
        (Object recordError) => _fallback(error, stack, reason, recordError),
      ),
    );
  } catch (recordError) {
    // quiet: the reporter itself failed (no Firebase app, say). The error
    // still reaches the console, and a reporter must never throw.
    _fallback(error, stack, reason, recordError);
  }
}

void _fallback(
  Object error,
  StackTrace stack,
  String reason,
  Object recordError,
) {
  debugPrint(
    'reportCaught: $reason: $error\n$stack\n'
    '(Crashlytics failed: $recordError)',
  );
}
