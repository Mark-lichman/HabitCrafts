// reportCaught: the one way a caught error gets reported (S4).

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

class _Call {
  _Call(this.error, this.stack, this.reason, this.fatal);
  final Object error;
  final StackTrace stack;
  final String reason;
  final bool fatal;
}

void main() {
  late List<_Call> calls;
  late List<String?> printed;
  late DebugPrintCallback savedDebugPrint;

  setUp(() {
    calls = [];
    printed = [];
    savedDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => printed.add(message);
    debugCrashRecorderOverride =
        (error, stack, {required reason, required fatal}) async {
      calls.add(_Call(error, stack, reason, fatal));
    };
  });

  tearDown(() {
    debugPrint = savedDebugPrint;
    debugCrashRecorderOverride = null;
    debugIsWebOverride = null;
  });

  test('on a phone it records a non-fatal error with the reason', () {
    debugIsWebOverride = false;
    final error = StateError('boom');
    final stack = StackTrace.current;

    reportCaught(error, stack, reason: 'loading lessons');

    expect(calls, hasLength(1));
    expect(calls.single.error, same(error));
    expect(calls.single.stack, same(stack));
    expect(calls.single.reason, 'loading lessons');
    expect(calls.single.fatal, isFalse);
    expect(printed, isEmpty);
  });

  test('on the web it prints the reason and the error, and skips Crashlytics',
      () {
    debugIsWebOverride = true;

    reportCaught(StateError('boom'), StackTrace.current,
        reason: 'saving a drill');

    expect(calls, isEmpty);
    expect(printed, hasLength(1));
    expect(printed.single, contains('saving a drill'));
    expect(printed.single, contains('boom'));
  });

  test('a recorder that throws does not escape the helper', () {
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (error, stack, {required reason, required fatal}) {
      throw StateError('no Firebase app');
    };

    expect(
      () => reportCaught(StateError('boom'), StackTrace.current, reason: 'x'),
      returnsNormally,
    );
    expect(printed.single, contains('boom'));
  });

  test('a recorder whose future fails does not escape the helper', () async {
    debugIsWebOverride = false;
    debugCrashRecorderOverride = (error, stack,
            {required reason, required fatal}) =>
        Future<void>.error(StateError('upload failed'));

    reportCaught(StateError('boom'), StackTrace.current, reason: 'y');
    await Future<void>.delayed(Duration.zero);

    expect(printed.single, contains('boom'));
  });
}
