// The lesson cut rule in the living docs (plan 2026-12-19-navigation-and-journeys, Task 21,
// #568). The cut in `lesson_builder.dart` lets no lesson run past [kLessonMaxMinutes] and
// splits a pattern, table or example set too big for one lesson. The design doc and the
// pathways doc must say the same, and a minutes value in them must equal the constant.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show kLessonMaxMinutes;

const _designPath = 'docs/design/lessons-and-learning-tree.md';
const _pathwaysPath = 'docs/learning-and-mastery-pathways.md';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// The design doc's Lessons section, up to its first blank line after the cut list, joined
/// to one line.
String _designCut() {
  final text = _read(_designPath);
  final start = text.indexOf('\n## Lessons (D2, D3)\n');
  expect(start, isNot(-1), reason: 'the design doc has no Lessons section');
  final end = text.indexOf('\nA lesson teaches new items', start);
  expect(end, isNot(-1),
      reason: 'the Lessons section lost its second paragraph');
  return text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');
}

/// The pathways doc's "What a lesson is" rule, joined to one line.
String _pathwaysCut() {
  final text = _read(_pathwaysPath);
  final start = text.indexOf('\n1. **What a lesson is.**');
  expect(start, isNot(-1),
      reason: 'the pathways doc has no What a lesson is rule');
  final end = text.indexOf('\n2. ', start);
  expect(end, isNot(-1), reason: 'the pathways doc lost the rule after it');
  return text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');
}

/// The claims the cut no longer keeps: an optional target, and a pattern that never splits.
final _stale = RegExp(
  r'guideline|not a rule|never splits|mid-pattern|shorter or longer',
  caseSensitive: false,
);

void main() {
  test('the design doc says no lesson runs past the top of the target', () {
    final cut = _designCut();
    expect(cut, contains('No lesson runs past'));
    expect(cut, contains('`kLessonMaxMinutes`'));
    expect(cut, contains('#568'));
  });

  test('the design doc minutes value equals kLessonMaxMinutes', () {
    final minutes =
        RegExp(r'\b(\d+) minutes\b').allMatches(_designCut()).toList();
    expect(minutes, hasLength(1),
        reason: 'one minutes value, beside the constant');
    expect(int.parse(minutes.single.group(1)!), kLessonMaxMinutes);
  });

  test('the design doc says what the cut keeps and what it splits', () {
    final cut = _designCut();
    expect(cut, contains('keeps a pattern with the words its examples use'));
    expect(cut, contains('splits only a pattern, table or example set'));
    expect(cut, contains('A short last lesson stands.'));
  });

  test('the pathways doc names the constant and restates no minutes value', () {
    final cut = _pathwaysCut();
    expect(cut, contains('No lesson runs past'));
    expect(cut, contains('`kLessonMaxMinutes`'));
    expect(RegExp(r'\b\d+\s+minutes?\b').hasMatch(cut), isFalse, reason: cut);
  });

  test('the pathways doc says what the cut keeps and what it splits', () {
    final cut = _pathwaysCut();
    expect(cut, contains('keeps a pattern with the words its examples use'));
    expect(
        cut,
        contains(
            'pattern, table or example set too big for one lesson splits'));
    expect(cut, contains('A short last lesson stands.'));
  });

  test('neither doc keeps a claim the cut breaks', () {
    for (final cut in [_designCut(), _pathwaysCut()]) {
      expect(_stale.hasMatch(cut), isFalse, reason: cut);
    }
  });
}
