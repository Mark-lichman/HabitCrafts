// The 30-day simulation of the daily practice (plan 2026-11-30, Task 6, End state 7; replaces the
// 120-day simulation of the old plan builder, S9). A synthetic learner
// (test/support/synthetic_learner.dart: 80% right without help, 10% hinted, 10% wrong) answers
// the test course's items through their real probes, through `seedFromLessons`,
// `buildPlan`, the Learning and Mastery fold and the surprise check scheduler, with a memory
// store and an injected clock. The runs: the default studied lessons with no goal (A), the
// same with a break on days 10 to 13 (B), a goal of words off the sheets with one extra
// practice after every daily practice (C), and run A's lessons with a learner who is always
// right (D).
// The test prints each run's summary and a 5-day table.
//
// What it pins: an item with a write, say or hear format leaves Learning no sooner than 2
// days after its first answer, even when every answer is right; no item reaches Mastered
// sooner than 19 days after it left Learning; no day
// passes a cap (10 items, 2 New, 3 surprise checks, the day's new items under 8 or 12 with
// extra practice included, 2 items off the sheets); extra practice holds no check; and a
// break pauses New on the return and changes no item.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/check_scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';

import 'support/synthetic_learner.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// The days of run B's break: 4 days, so the return has 4 days missed.
const Set<int> breakDays = {10, 11, 12, 13};

/// The fewest days from leaving Learning to Mastered: the earliest day of each check window.
final int kMinDaysToMastered =
    kCheckWindows.fold<int>(0, (sum, w) => sum + w.min);

void main() {
  late SimRun plain, withBreak, withGoal, alwaysRight;

  setUpAll(() async {
    plain = await simulate(const SimConfig(label: 'A, no goal'), catalog);
    withBreak = await simulate(
        const SimConfig(
            label: 'B, a break on days 10 to 13', breakDays: breakDays),
        catalog);
    withGoal = await simulate(
        const SimConfig(
            label: 'C, a goal and extra practice',
            goalItems: 30,
            extraPractice: true),
        catalog);
    alwaysRight = await simulate(
        const SimConfig(label: 'D, always right', right: 1, hinted: 0),
        catalog);
    for (final run in [plain, withBreak, withGoal, alwaysRight]) {
      // The run summaries are the test's output, for re-measuring by hand.
      // ignore: avoid_print
      print('\n${run.table()}${run.summary()}');
    }
  });

  List<SimRun> all() => [plain, withBreak, withGoal, alwaysRight];

  test('the floor is 19 days', () {
    expect(kMinDaysToMastered, 19);
  });

  test(
      'an always-right learner leaves Learning no sooner than 2 days after the '
      'first answer when an item has a write, say or hear format', () {
    final run = alwaysRight;
    expect(run.leftLearningOn, isNotEmpty, reason: run.summary());
    var spread = 0;
    for (final e in run.leftLearningOn.entries) {
      final item = catalog.byId(e.key)!;
      final first = run.firstAnswerOn[e.key]!;
      // The oracle is the item's formats: write, say and hear need 3 credits on 3 local
      // days, so a 3-day item spans 2 days; a pick-only item needs 1 credit.
      final threeDays = item.formats.any((f) => f != AttemptFormat.pick);
      if (threeDays) spread++;
      expect(e.value - first, greaterThanOrEqualTo(threeDays ? 2 : 0),
          reason: '${e.key}: first $first, left ${e.value}');
    }
    expect(spread, greaterThan(0), reason: 'no item needs 3 days');
    // Always right: no answer is wrong, so nothing is re-asked.
    for (final d in run.active) {
      expect(d.answers, d.lessonItems, reason: 'day ${d.day}');
    }
  });

  test(
      'items leave Learning, and none reaches Mastered sooner than 19 days after '
      'it left', () {
    for (final run in all()) {
      expect(run.leftLearningOn, isNotEmpty, reason: run.summary());
      for (final e in run.masteredAfter.entries) {
        expect(e.value, greaterThanOrEqualTo(kMinDaysToMastered),
            reason: '${e.key}: ${run.summary()}');
      }
      // Leaving Learning takes at least 1 day per credit, so no item is Mastered before
      // day 19 of the run.
      for (final e in run.masteredOn.entries) {
        expect(e.value, greaterThanOrEqualTo(kMinDaysToMastered),
            reason: '${e.key}: ${run.summary()}');
      }
    }
  });

  test('no day passes a cap', () {
    for (final run in all()) {
      for (final d in run.active) {
        final why = 'run ${run.config.label}, day ${d.day}';
        expect(d.lessonItems, lessThanOrEqualTo(kLessonSize), reason: why);
        expect(d.newItems, lessThanOrEqualTo(kNewPerLesson), reason: why);
        expect(d.checks, lessThanOrEqualTo(kChecksPerDay), reason: why);
        expect(d.extraItems, lessThanOrEqualTo(kLessonSize), reason: why);
        expect(d.extraNew, lessThanOrEqualTo(kNewPerLesson), reason: why);
        expect(d.firstAnswered, lessThanOrEqualTo(d.newCap), reason: why);
        expect(d.firstAnswered, lessThanOrEqualTo(kNewPerDayFinished),
            reason: why);
        expect(d.firstAnsweredOffSheets, lessThanOrEqualTo(kTeachPerDay),
            reason: why);
      }
    }
  });

  test('the practice holds 10 items once the pools hold them', () {
    // Day 0 has nothing in Learning: its practice is the day's cap of new items.
    expect(plain.days.first.lessonItems, kNewPerDay, reason: plain.summary());
    for (final d in plain.days.skip(1)) {
      expect(d.lessonItems, kLessonSize, reason: 'day ${d.day}');
    }
  });

  test('extra practice has no surprise check, and its new items count', () {
    expect(withGoal.days.any((d) => d.extraItems > 0), isTrue,
        reason: withGoal.summary());
    for (final d in withGoal.days) {
      expect(d.extraChecks, 0, reason: 'day ${d.day}');
    }
    // The goal's words arrive through New with a teach card, at most 2 a day.
    expect(withGoal.days.any((d) => d.teach > 0), isTrue);
    for (final d in withGoal.days) {
      expect(d.teach, lessThanOrEqualTo(kTeachPerDay), reason: 'day ${d.day}');
    }
    // Surprise checks reach the Keep part of the practice within the 30 days.
    expect(all().any((r) => r.days.any((d) => d.checks > 0)), isTrue);
  });

  test('a break pauses New on the return and changes no item', () {
    final first = breakDays.reduce((a, b) => a < b ? a : b);
    final last = breakDays.reduce((a, b) => a > b ? a : b);
    final before = withBreak.days[first - 1];
    for (final d in breakDays) {
      final day = withBreak.days[d];
      expect(day.onBreak, isTrue);
      expect(day.statesBefore, before.statesAfter, reason: 'day $d');
      expect(day.statesAfter, before.statesAfter, reason: 'day $d');
    }
    final back = withBreak.days[last + 1];
    expect(back.statesBefore, before.statesAfter);
    expect(back.returnMode, isTrue);
    expect(back.newSkip, NewSkip.daysMissed);
    expect(back.newItems, 0);
    expect(back.firstAnswered, 0);
    // The day after the return, New is back.
    final next = withBreak.days[last + 2];
    expect(next.returnMode, isFalse);
    expect(next.newItems, greaterThan(0));
  });
}
