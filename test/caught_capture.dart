// Reads what `reportCaught` reports, so a test can assert that a caught error reached the
// crash reporter (standards S4). Source plan:
// docs/plans/2026-11-28-habitcrafts-standards-hardening.md.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

/// One error `reportCaught` sent to the crash reporter.
class CaughtReport {
  CaughtReport(this.error, this.stack, this.reason, this.fatal);

  final Object error;
  final StackTrace stack;
  final String reason;
  final bool fatal;
}

/// Routes `reportCaught` to [reports], on its phone branch, until [stop].
///
/// Tear-down puts the real reporter back for a test that never reaches [stop].
class CaughtCapture {
  CaughtCapture() {
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (error, stack, {required reason, required fatal}) async {
      if (!_stopped) reports.add(CaughtReport(error, stack, reason, fatal));
    };
    addTearDown(stop);
  }

  final List<CaughtReport> reports = [];
  bool _stopped = false;

  /// The reason of each report so far, in order.
  List<String> get reasons => [for (final r in reports) r.reason];

  /// Puts the real reporter back and returns what was reported while captured.
  List<CaughtReport> stop() {
    if (!_stopped) {
      _stopped = true;
      debugCrashRecorderOverride = null;
      debugIsWebOverride = null;
    }
    return reports;
  }
}
