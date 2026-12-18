// Daily practice rule 10 scope in the pathways doc (plan 2026-12-16-lessons-and-learning-tree,
// Task 16, End state 16; operator ruling 2026-12-16). Rule 10 filters every source of New
// items: lesson items, goal items and the rule 8 first-course fallback. Rule 8 and the New row
// of the What goes in table must say the same, and the doc names constants, never values.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _docPath = 'docs/learning-and-mastery-pathways.md';

String _read() => File(_docPath).readAsStringSync().replaceAll('\r\n', '\n');

/// The Daily practice section, from its heading to the next level 2 heading.
String _dailyPractice() {
  final text = _read();
  final start = text.indexOf('\n## Daily practice\n');
  expect(start, isNot(-1), reason: 'the doc has no Daily practice section');
  final end = text.indexOf('\n## ', start + 1);
  return text.substring(start, end == -1 ? text.length : end);
}

/// One numbered rule of the Daily practice Rules list, joined to one line.
String _rule(int n) {
  final section = _dailyPractice();
  final rules = section.substring(section.indexOf('\n### Rules\n'));
  final heads =
      RegExp(r'^(\d+)\. ', multiLine: true).allMatches(rules).toList();
  for (var i = 0; i < heads.length; i++) {
    if (int.parse(heads[i].group(1)!) == n) {
      final end = i + 1 < heads.length ? heads[i + 1].start : rules.length;
      return rules
          .substring(heads[i].start, end)
          .replaceAll(RegExp(r'\s+'), ' ');
    }
  }
  fail('Daily practice has no rule $n');
}

/// The New row of the What goes in table.
String _newRow() {
  final row =
      RegExp(r'^\| New \|.*$', multiLine: true).firstMatch(_dailyPractice());
  expect(row, isNotNull, reason: 'the What goes in table has no New row');
  return row!.group(0)!;
}

void main() {
  test('rule 10 filters lesson items, goal items and the rule 8 fallback', () {
    final rule10 = _rule(10);
    expect(rule10, contains('Every source of New items'));
    expect(rule10, contains('lesson items'));
    expect(rule10, contains('goal items'));
    expect(rule10, contains('rule 8'));
    expect(rule10, contains('`kRecentLessonDays`'));
  });

  test('rule 8 says how rule 10 filters the first-course fallback', () {
    final rule8 = _rule(8);
    expect(rule8, contains('Rule 10'));
    expect(rule8, contains('unfinished lesson of the recent window'));
  });

  test('the New row names all three sources under rule 10', () {
    final row = _newRow();
    expect(row, contains('Rule 10 filters all three sources'));
    expect(row, contains('lesson items'));
    expect(row, contains('goal items'));
    expect(row, contains('rule 8'));
  });

  test('rule 10 and the New row let foundation items through', () {
    // Operator ruling 2026-12-17: foundation items sit on no lesson, so mayBeNew in
    // plan_builder.dart passes them. The doc must keep saying so in both places.
    final rule10 = _rule(10);
    expect(rule10, contains('Foundation items'));
    expect(rule10, contains('sit on no lesson'));
    final row = _newRow();
    expect(row, contains('Foundation items'));
    expect(row, contains('sit on no lesson'));
  });

  test('rules 8 and 10 and the New row restate no window length', () {
    final days = RegExp(r'\b\d+\s+days?\b');
    for (final text in [_rule(8), _rule(10), _newRow()]) {
      expect(days.hasMatch(text), isFalse, reason: text);
    }
  });
}
