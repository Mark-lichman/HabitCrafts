// Tests for the ready line on Today's MAIN QUEST card (plan 2026-12-06 design update, Task 18).
//
// A can-do is a full sentence ("I can order food."), so the card reads "Ready: <can-do>", the
// same line the Daily practice card's done card shows ([readyLine], tonight_card.dart). It never
// appends "is ready" to the sentence.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show readyLine;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

import 'jp_screen_harness.dart';

const int day0 = 300;

/// A goal source that hands back one fixed snapshot.
class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

SmallGoal _skill(String id, String canDo, String item) => SmallGoal(
      id: id,
      bigGoalId: 'coffee',
      canDo: canDo,
      itemIds: [item],
      startDay: day0 - 30,
      endDay: day0 + 30,
      milestoneDay: day0 + 28,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

/// One big goal with a skill whose one item waits for a surprise check, so the skill is ready,
/// and a second skill whose item is still in Learning.
GoalSnapshot _goals() => GoalSnapshot(bigGoals: const [
      BigGoal(
        id: 'coffee',
        why: 'To talk.',
        endState: 'Coffee with Takako-san.',
        startDay: day0 - 30,
        dueDay: day0 + 100,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
      ),
    ], smallGoals: [
      _skill('food', 'I can order food.', 'item-food'),
      _skill('ways', 'I can ask the way.', 'item-ways'),
    ]);

Future<void> _pumpCard(WidgetTester tester) async {
  final store = JpStoreMemory();
  await store.putMastery(
      const MasteryState(itemId: 'item-food', status: MasteryStatus.waiting));
  await store.putMastery(
      const MasteryState(itemId: 'item-ways', status: MasteryStatus.learning));
  await pumpStudyScreen(
      tester,
      Scaffold(
          body: MainQuestCard(goals: _FixedGoals(_goals()), store: store)));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('the ready line reads "Ready: <can-do>"', (tester) async {
    await _pumpCard(tester);
    final card = find.byKey(const ValueKey('quest-card'));
    expect(card, findsOneWidget);
    expect(
        find.descendant(
            of: card, matching: find.text('Ready: I can order food.')),
        findsOneWidget);
    expect(find.text(readyLine('I can order food.')), findsOneWidget);
  });

  testWidgets('the ready line never appends "is ready" to the can-do',
      (tester) async {
    await _pumpCard(tester);
    expect(find.textContaining('is ready'), findsNothing);
    expect(find.textContaining('I can ask the way.'), findsNothing);
  });
}
