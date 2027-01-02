// The extraction lesson names only code that exists (plan 2027-01-01 sheet upload flow,
// Task 1.4, late fix 1.4:2).
//
// Task 1.4 removed the pre-claim size check from firebase/sheet_functions/extract.js, and
// the lesson still told a reader to grep the removed name. The lesson's own last line,
// `Verify still present before acting`, lists the names a reader must find in extract.js.
// This test reads that line and looks up each name in extract.js, so a later removal of a
// listed name fails here. The names come from the lesson, never from this file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/lesson_file.dart';

const String _slug =
    'an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone';
const String _code = 'firebase/sheet_functions/extract.js';
const String _verify = 'Verify still present before acting:';

/// The backticked names in the lesson's verify line that are not a file path.
List<String> _verifyNames(String lesson) {
  final line = lesson
      .split('\n')
      .lastWhere((l) => l.startsWith(_verify), orElse: () => '');
  return RegExp(r'`([^`]+)`')
      .allMatches(line)
      .map((m) => m.group(1)!)
      .where((name) => !name.contains('/'))
      .toList();
}

void main() {
  final lesson = lessonFile(_slug).readAsStringSync();
  final code = File(_code).readAsStringSync();

  test('the verify line names the code file and at least one name', () {
    final line = lesson
        .split('\n')
        .lastWhere((l) => l.startsWith(_verify), orElse: () => '');
    expect(line, contains('`$_code`'));
    expect(_verifyNames(lesson), isNotEmpty);
  });

  test('each name on the verify line is declared in extract.js', () {
    for (final name in _verifyNames(lesson)) {
      expect(
        RegExp('function ${RegExp.escape(name)}\\(').hasMatch(code),
        isTrue,
        reason:
            'the lesson tells a reader to grep $name, and extract.js declares no such function',
      );
    }
  });

  test('the lesson marks the removed pre-claim size check as retired', () {
    expect(lesson,
        contains('4. Retired by plan 2027-01-01-sheet-upload-flow, Task 1.4:'));
    expect(lesson, isNot(contains('Built but not ruled')));
  });
}
