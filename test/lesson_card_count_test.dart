// Tests for the Daily practice card's parts line (plan 2026-12-06, Task 14, End state 10; #323):
// a lesson that holds one part shows its card count once ("4 cards: 2 new items to learn",
// never "4 cards: 2 new (4 cards)"), and a lesson with several parts keeps the full form
// ("12 cards: 2 new (4 cards), 5 practice, 3 surprise checks").

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart'
    show DayRecord;
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';

import 'jp_screen_harness.dart';

const int _day = 20000;

var _n = 0;

List<QueueEntry> _many(int count, PlanSection section, {bool teach = false}) =>
    [
      for (var i = 0; i < count; i++)
        QueueEntry(
          itemId: 'x${_n++}',
          kind: ItemKind.word,
          section: section,
          costSeconds: 15,
          wasDue: true,
          teach: teach,
        ),
    ];

DayPlan _plan(List<QueueEntry> entries) => DayPlan(
      day: _day,
      builtAtUtc: DateTime.utc(2026, 12, 8),
      entries: entries,
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.values.first,
    );

/// How many times [n] stands as a whole number in [line].
int _times(String line, int n) =>
    RegExp('(?<![0-9])$n(?![0-9])').allMatches(line).length;

void main() {
  setUpAll(holdHttpRequests);

  group('one part shows its count once (#323)', () {
    test('New alone with teach cards: the cards once, then the items to learn',
        () {
      final line =
          todaySectionsLine(_plan(_many(2, PlanSection.newItems, teach: true)));
      expect(line, '4 cards: 2 new items to learn');
      expect(_times(line, 4), 1, reason: line);
      expect(line, isNot(contains('(')));
    });

    test('one new item reads in the singular', () {
      expect(
          todaySectionsLine(_plan(_many(1, PlanSection.newItems, teach: true))),
          '2 cards: 1 new item to learn');
      expect(todaySectionsLine(_plan(_many(1, PlanSection.newItems))),
          '1 card: 1 new item to learn');
    });

    test('Practice alone and surprise checks alone name no second count', () {
      final practice = todaySectionsLine(_plan(_many(5, PlanSection.practice)));
      expect(practice, '5 cards: all practice');
      expect(_times(practice, 5), 1, reason: practice);

      final keep = todaySectionsLine(_plan(_many(3, PlanSection.keep)));
      expect(keep, '3 cards: all surprise checks');
      expect(_times(keep, 3), 1, reason: keep);
      expect(todaySectionsLine(_plan(_many(1, PlanSection.keep))),
          '1 card: a surprise check');
    });
  });

  group('several parts keep the full form', () {
    test('new with teach cards, practice and surprise checks', () {
      expect(
          todaySectionsLine(_plan([
            ..._many(2, PlanSection.newItems, teach: true),
            ..._many(5, PlanSection.practice),
            ..._many(3, PlanSection.keep),
          ])),
          '12 cards: 2 new (4 cards), 5 practice, 3 surprise checks');
      expect(
          todaySectionsLine(_plan([
            ..._many(2, PlanSection.newItems),
            ..._many(6, PlanSection.practice),
          ])),
          '8 cards: 2 new, 6 practice');
    });

    test('an empty plan has no line', () {
      expect(todaySectionsLine(_plan(const [])), '');
    });
  });

  testWidgets('the card shows a one-part count once', (tester) async {
    final plan = _plan(_many(2, PlanSection.newItems, teach: true));
    await pumpStudyScreen(
        tester,
        Scaffold(
            body: TonightCard(
                launch: Launch(
          decision: LaunchDecision.today,
          day: _day,
          plan: plan,
          record: DayRecord(day: _day, plan: plan.encode()),
        ))));
    final card = find.byKey(const ValueKey('today-card'));
    expect(
        find.descendant(
            of: card, matching: find.text('4 cards: 2 new items to learn')),
        findsOneWidget);
    expect(find.textContaining('(4 cards)'), findsNothing);
  });
}
