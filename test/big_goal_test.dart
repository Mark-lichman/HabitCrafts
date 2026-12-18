// Tests for setting and keeping up a big goal (plan 2026-11-30, Task 24, End state 18; spec
// docs/learning-and-mastery-pathways.md, "Good goals"): a big goal is set by the guided path
// (WOOP: Wish, Outcome, Obstacle, Plan) or by free text with the quality check. It has a why, an
// end state with a due date, a required if-then and a weekly check-in day. Each check is pass,
// ask or fail, never a score. C4 checks that the weeks and the days a week of practice fit the
// target. A goal can be paused or dropped at any time, as a normal choice.
//
// The goals are made up (D4).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart'
    show kNewPerDay, kTeachPerDay;
import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart';
import 'package:habit_craft/quiet_room/goals/big_goal_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_checks.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/quiet_room_controls.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// An AI checker that answers [answer] for a big goal and counts its calls.
class FakeAi extends AiGoalChecker {
  FakeAi(this.answer);

  List<GoalCheck> answer;
  int calls = 0;

  @override
  Future<List<GoalCheck>> checkSmallGoal(SmallGoal goal, BigGoal big) async =>
      const [];

  @override
  Future<List<GoalCheck>> checkBigGoal(BigGoal big) async {
    calls++;
    return answer;
  }
}

/// Friday, Dec 4 2026, at noon.
final DateTime now = DateTime(2026, 12, 4, 12);
final int today = localDay(now);

BigGoal coffee({GoalStatus status = GoalStatus.active}) => BigGoal(
      id: 'coffee',
      why: 'Takako-san is my friend.',
      endState: 'A 30-minute coffee with Takako-san in Japanese.',
      startDay: today - 10,
      dueDay: today + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'I am too tired', action: 'do one card'),
      status: status,
    );

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump();
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
}

Future<void> type(WidgetTester tester, String key, String text) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

/// Whether the button keyed [key] takes a tap. The key sits on a Quiet Room control, which
/// draws one Material button inside it.
bool enabled(WidgetTester tester, String key) {
  final button = tester.widget<ButtonStyleButton>(find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
  return button.onPressed != null;
}

/// Every Material button on screen sits inside a shared Quiet Room control, so none draws the
/// theme's blue, and no stock chip shows (plan 2026-12-09, Task 6, End state 6). An icon button
/// (the back arrow) is built on a button style too, so it is left out of the count.
void expectOnlyQuietRoomControls(WidgetTester tester, {String? reason}) {
  final all = find.byWidgetPredicate((w) => w is ButtonStyleButton);
  final icons = find.descendant(of: find.byType(IconButton), matching: all);
  final quiet = find.descendant(
      of: find.byWidgetPredicate((w) =>
          w is QrPrimaryButton || w is QrSecondaryButton || w is QrQuietLink),
      matching: all);
  expect(quiet, findsWidgets, reason: reason);
  expect(
      all.evaluate().length - icons.evaluate().length, quiet.evaluate().length,
      reason: reason);
  for (final chip in [ChoiceChip, ActionChip, FilterChip, InputChip]) {
    expect(find.byType(chip), findsNothing, reason: '$chip ${reason ?? ''}');
  }
}

/// The setup screen, saving into [saved].
BigGoalWidget setup(
  List<BigGoal> saved, {
  AiGoalChecker? ai,
  bool aiOn = false,
}) =>
    BigGoalWidget(
      goals: const FakeGoals(GoalSnapshot.empty),
      clock: FixedClock(now),
      newId: () => 'new-big',
      save: (g) async => saved.add(g),
      aiChecker: ai,
      aiChecksOn: aiOn,
    );

/// Fills the free text form with a complete goal, due in 26 weeks.
Future<void> fillFreeText(WidgetTester tester, {bool ifThen = true}) async {
  await type(tester, 'big-end-state', 'A coffee with Takako-san in Japanese.');
  await type(tester, 'big-why', 'She is my friend and I want to talk.');
  if (ifThen) {
    await type(tester, 'big-if', 'I am too tired after work');
    await type(tester, 'big-then', 'do one card before dinner');
  }
  await tap(tester, find.byKey(const ValueKey('big-due-26')));
}

void main() {
  setUpAll(holdHttpRequests);

  group('the rule checks, pure', () {
    test(
        'C4 passes when the target fits the weeks and the days a week of practice',
        () {
      final c = checkBigStretch(
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 100);
      expect(c.id, 'C4');
      expect(c.outcome, CheckOutcome.pass);
      // 10 weeks at 5 days a week of practice and 2 new a day, the teach pace, hold 100.
      expect(c.message,
          '100 new fit in 10 weeks at 5 days a week of practice, $kTeachPerDay a day.');
    });

    test(
        'C4 asks when the target needs more than the weeks and practice days hold',
        () {
      final c = checkBigStretch(
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 1,
          target: 100);
      expect(c.outcome, CheckOutcome.ask);
      expect(c.message, contains('100 new need more than 10 weeks'));
      expect(
          c.message,
          contains(
              'Fewer, a later due date, or more days a week of practice?'));
    });

    test('the practice days a week change what fits', () {
      CheckOutcome at(int days) => checkBigStretch(
              today: today,
              dueDay: today + 28,
              practiceDaysPerWeek: days,
              target: 16)
          .outcome;
      // 4 weeks at 2 a day: 2 days a week of practice hold 16, 1 holds 8.
      expect(at(2), CheckOutcome.pass);
      expect(at(1), CheckOutcome.ask);
    });

    // Plan 2026-12-09 starter tree, Task 16 (ruling #379): the big goal checks against what the
    // daily practice teaches, kTeachPerDay, as the starter tree does, not the daily new limit.
    test('C4 counts the teach pace: a target that fits at 8 a day asks at 2',
        () {
      // 10 weeks at 5 days a week of practice hold 400 at 8 a day, 100 at 2 a day.
      final at8 = checkBigStretch(
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 200,
          dailyNew: kNewPerDay);
      expect(at8.outcome, CheckOutcome.pass);
      final c = checkBigStretch(
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 200);
      expect(c.outcome, CheckOutcome.ask);
      expect(
          c.message,
          startsWith(
              '200 new need more than 10 weeks at 5 days a week of practice, '
              '$kTeachPerDay a day.'));
      final rules = bigGoalRuleChecks(
          endState: 'A coffee in Japanese.',
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 200,
          checkInWeekday: DateTime.sunday);
      expect(rules[1].id, 'C4');
      expect(rules[1].outcome, CheckOutcome.ask);
    });

    test('C4 asks for the target when none is given', () {
      final c = checkBigStretch(
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: null);
      expect(c.outcome, CheckOutcome.ask);
      expect(
          c.message,
          contains(
              '10 weeks at 5 days a week of practice hold up to 100 new at 2 a day'));
      expect(c.message,
          contains('About how many new words and grammar will it take?'));
    });

    test('C4 asks when the goal is too short to hold a small goal', () {
      final c = checkBigStretch(
          today: today, dueDay: today + 7, practiceDaysPerWeek: 5, target: 10);
      expect(c.outcome, CheckOutcome.ask);
      expect(c.message, contains('A small goal runs 2 to 6 weeks'));
    });

    test('C4 fails with no due date, or a due date not after today', () {
      for (final due in [null, today, today - 3]) {
        final c = checkBigStretch(
            today: today, dueDay: due, practiceDaysPerWeek: 5, target: 10);
        expect(c.outcome, CheckOutcome.fail, reason: 'due $due');
      }
    });

    test('C5 is the weekly action: daily practice, some days a week', () {
      expect(checkWeeklyAction(5).outcome, CheckOutcome.pass);
      expect(checkWeeklyAction(5).message, 'Daily practice, 5 days a week.');
      expect(checkWeeklyAction(1).message, 'Daily practice, 1 day a week.');
      expect(checkWeeklyAction(0).outcome, CheckOutcome.fail);
      expect(checkWeeklyAction(8).outcome, CheckOutcome.fail);
    });

    test('C7 is the weekly check-in day', () {
      expect(checkBigCheckIn(DateTime.wednesday).outcome, CheckOutcome.pass);
      expect(checkBigCheckIn(DateTime.wednesday).message,
          'Check-in every Wednesday.');
      expect(checkBigCheckIn(null).outcome, CheckOutcome.ask);
      expect(checkBigCheckIn(9).outcome, CheckOutcome.ask);
    });

    test('C2 asks when the end state names something to avoid', () {
      final checks = bigGoalRuleChecks(
          endState: 'Never freeze up when Takako-san talks.',
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 10,
          checkInWeekday: DateTime.sunday);
      expect(checks.first.id, 'C2');
      expect(checks.first.outcome, CheckOutcome.ask);
    });

    test('the rule checks are C2, C4, C5 and C7, each pass, ask or fail', () {
      final checks = bigGoalRuleChecks(
          endState: 'A coffee in Japanese.',
          today: today,
          dueDay: today + 70,
          practiceDaysPerWeek: 5,
          target: 10,
          checkInWeekday: DateTime.sunday);
      expect(checks.map((c) => c.id), ['C2', 'C4', 'C5', 'C7']);
      expect(checks.every((c) => c.outcome == CheckOutcome.pass), isTrue);
      // No check carries a number score: each says its words.
      for (final c in checks) {
        expect(c.message, isNot(contains('%')));
        expect(c.message.toLowerCase(), isNot(contains('score')));
      }
    });

    test('the AI checks of a big goal are off until the flag is on (D13)',
        () async {
      final ai = FakeAi(const [GoalCheck('C6', CheckOutcome.fail, 'No.')]);
      expect(await aiBigGoalChecks(coffee(), checker: ai), isEmpty);
      expect(ai.calls, 0);
      expect(
          await aiBigGoalChecks(coffee(), checker: ai, on: true), hasLength(1));
      expect(ai.calls, 1);
    });
  });

  group('the goal a draft makes, pure', () {
    test('the if-then is required', () {
      final d = BigGoalDraft(
          why: 'A friend.', endState: 'A coffee.', dueDay: today + 90);
      expect(d.complete, isFalse);
      expect(d.copyWith(cue: 'tired').complete, isFalse);
      expect(d.copyWith(cue: 'tired', action: 'one card').complete, isTrue);
    });

    test('the why, the end state and the due date are required', () {
      const full = BigGoalDraft(
          why: 'A friend.',
          endState: 'A coffee.',
          dueDay: 400,
          cue: 'tired',
          action: 'one card');
      expect(full.complete, isTrue);
      expect(full.copyWith(why: ' ').complete, isFalse);
      expect(full.copyWith(endState: '').complete, isFalse);
      expect(full.copyWith(dueDay: null).complete, isFalse);
    });

    test('a draft makes an active big goal that starts today', () {
      final g = buildBigGoal(
          const BigGoalDraft(
              why: ' A friend. ',
              endState: ' A coffee. ',
              dueDay: 400,
              checkInWeekday: DateTime.friday,
              cue: ' tired ',
              action: ' one card '),
          id: 'b1',
          today: today);
      expect(g.id, 'b1');
      expect(g.why, 'A friend.');
      expect(g.endState, 'A coffee.');
      expect(g.startDay, today);
      expect(g.dueDay, 400);
      expect(g.checkInWeekday, DateTime.friday);
      expect(g.ifThen.sentence, 'If tired, then I will one card.');
      expect(g.status, GoalStatus.active);
    });

    test('the WOOP steps fill the end state, the why and the if-then', () {
      expect(kWoopSteps.map((s) => s.name),
          ['Wish', 'Outcome', 'Obstacle', 'Plan']);
      var d = const BigGoalDraft();
      d = kWoopSteps[0].write(d, 'A coffee.');
      d = kWoopSteps[1].write(d, 'Talk with my friend.');
      d = kWoopSteps[2].write(d, 'I am tired');
      d = kWoopSteps[3].write(d, 'do one card');
      expect(d.endState, 'A coffee.');
      expect(d.why, 'Talk with my friend.');
      expect(d.cue, 'I am tired');
      expect(d.action, 'do one card');
    });
  });

  group('the setup screen', () {
    testWidgets('it offers the guided path and free text', (tester) async {
      await pumpScreen(tester, setup([]));
      expect(find.text(kBigGoalTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('big-guided')), findsOneWidget);
      expect(find.byKey(const ValueKey('big-free')), findsOneWidget);
    });

    testWidgets('the guided path walks Wish, Outcome, Obstacle and Plan',
        (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('big-guided')));

      final answers = [
        'A coffee with Takako-san in Japanese.',
        'She is my friend and I want to talk.',
        'I am too tired after work',
        'do one card before dinner',
      ];
      for (final (i, step) in kWoopSteps.indexed) {
        expect(find.text(step.name), findsOneWidget, reason: step.name);
        // Next opens only once the step is answered.
        expect(enabled(tester, 'big-next'), isFalse);
        await type(tester, 'big-woop-field', answers[i]);
        expect(enabled(tester, 'big-next'), isTrue);
        await tap(tester, find.byKey(const ValueKey('big-next')));
      }

      // The answers land on the full form for a last look.
      expect(find.text(answers[0]), findsOneWidget);
      expect(find.text(answers[3]), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('big-due-26')));
      await tap(tester,
          find.byKey(const ValueKey('big-checkin-${DateTime.wednesday}')));
      await tap(tester, find.byKey(const ValueKey('big-save')));

      expect(saved, hasLength(1));
      final g = saved.single;
      expect(g.id, 'new-big');
      expect(g.endState, answers[0]);
      expect(g.why, answers[1]);
      expect(g.ifThen.cue, answers[2]);
      expect(g.ifThen.action, answers[3]);
      expect(g.dueDay, today + 26 * 7);
      expect(g.checkInWeekday, DateTime.wednesday);
      expect(g.startDay, today);
      expect(g.status, GoalStatus.active);
      expect(find.text(kBigGoalSavedLine), findsOneWidget);
    });

    testWidgets('Back on the guided path keeps the answer', (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-guided')));
      await type(tester, 'big-woop-field', 'A coffee.');
      await tap(tester, find.byKey(const ValueKey('big-next')));
      expect(find.text('Outcome'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('big-back')));
      expect(find.text('Wish'), findsOneWidget);
      expect(find.text('A coffee.'), findsOneWidget);
    });

    testWidgets('free text saves with the quality check', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      for (final id in ['C2', 'C4', 'C5', 'C7']) {
        expect(find.byKey(ValueKey('big-check-$id')), findsOneWidget,
            reason: id);
      }
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(saved.single.endState, 'A coffee with Takako-san in Japanese.');
      expect(saved.single.dueDay, today + 26 * 7);
      expect(saved.single.checkInWeekday, DateTime.sunday);
    });

    testWidgets('without an if-then Save stays off and says why',
        (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester, ifThen: false);
      expect(find.text(kIfThenRequiredLine), findsOneWidget);
      expect(enabled(tester, 'big-save'), isFalse);

      await type(tester, 'big-if', 'I am too tired');
      expect(enabled(tester, 'big-save'), isFalse);
      await type(tester, 'big-then', 'do one card');
      expect(find.text(kIfThenRequiredLine), findsNothing);
      expect(enabled(tester, 'big-save'), isTrue);
    });

    testWidgets('each check shows Pass, Ask or Fail, never a score',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await type(tester, 'big-target', '100');
      final c4 = tester
          .widget<Text>(find.descendant(
              of: find.byKey(const ValueKey('big-check-C4')),
              matching: find.byType(Text)))
          .data!;
      expect(c4, startsWith('Pace: Pass.'));
      expect(
          c4, contains('100 new fit in 26 weeks at 5 days a week of practice'));
      for (final id in ['C2', 'C5', 'C7']) {
        final text = tester
            .widget<Text>(find.descendant(
                of: find.byKey(ValueKey('big-check-$id')),
                matching: find.byType(Text)))
            .data!;
        expect(text, matches(RegExp(r': (Pass|Ask|Fail)\. ')), reason: id);
        expect(text, isNot(contains('%')));
      }
    });

    testWidgets(
        'C4 asks when the weeks and the practice days a week do not fit',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await type(tester, 'big-target', '300');
      await tap(tester, find.byKey(const ValueKey('big-practice-days-1')));
      String c4() => tester
          .widget<Text>(find.descendant(
              of: find.byKey(const ValueKey('big-check-C4')),
              matching: find.byType(Text)))
          .data!;
      expect(c4(), startsWith('Pace: Ask.'));
      // An ask never stops the save.
      expect(enabled(tester, 'big-save'), isTrue);

      await tap(tester, find.byKey(const ValueKey('big-practice-days-7')));
      // 26 weeks at 7 practice days and 2 a day hold 364. At 1 day they hold 52.
      expect(c4(), startsWith('Pace: Pass.'));
    });

    testWidgets('with no saver, Save writes to the goal store', (tester) async {
      final db = FakeFirebaseFirestore();
      debugSetSharedGoalSource(GoalStore(firestore: db, uid: 'learner-1'));
      addTearDown(() => debugSetSharedGoalSource(null));
      await pumpScreen(
          tester,
          BigGoalWidget(
            clock: FixedClock(now),
            newId: () => 'new-big',
          ));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(find.text(kBigGoalSavedLine), findsOneWidget);

      final stored = await tester
          .runAsync(() => GoalStore(firestore: db, uid: 'learner-1').load());
      expect(stored!.bigGoals.map((g) => g.id), ['new-big']);
      expect(stored.bigGoals.single.ifThen.action, 'do one card before dinner');
      expect(stored.bigGoals.single.status, GoalStatus.active);
    });

    testWidgets('with the AI flag off the AI checker is never called',
        (tester) async {
      final ai = FakeAi(const [GoalCheck('C1', CheckOutcome.fail, 'No.')]);
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved, ai: ai));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(ai.calls, 0);
      expect(saved, hasLength(1));
    });

    testWidgets('with the AI flag on, an AI fail stops the save',
        (tester) async {
      final ai = FakeAi(
          const [GoalCheck('C1', CheckOutcome.fail, 'Whose reason is it?')]);
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved, ai: ai, aiOn: true));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(ai.calls, 1);
      expect(saved, isEmpty);
      expect(find.byKey(const ValueKey('big-check-C1')), findsOneWidget);
      // The next save runs the AI checks again.
      ai.answer = const [GoalCheck('C1', CheckOutcome.pass, 'Yours.')];
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(ai.calls, 2);
      expect(saved, hasLength(1));
    });
  });

  // Plan 2026-12-09 starter tree, Task 6 (O1, End states 4 and 6).
  group('the pace saved, in the Quiet Room style', () {
    testWidgets('Save keeps the days a week of practice and the size estimate',
        (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await type(tester, 'big-target', '120');
      await tap(tester, find.byKey(const ValueKey('big-practice-days-3')));
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(saved.single.practiceDaysPerWeek, 3);
      expect(saved.single.sizeEstimate, 120);
    });

    testWidgets(
        'with no estimate the goal saves its days a week of practice only',
        (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(saved.single.practiceDaysPerWeek, kDefaultPracticeDaysPerWeek);
      expect(saved.single.sizeEstimate, isNull);
      expect(saved.single.toMap().containsKey('sizeEstimate'), isFalse);
    });

    testWidgets('the pace reaches the goal store', (tester) async {
      final db = FakeFirebaseFirestore();
      debugSetSharedGoalSource(GoalStore(firestore: db, uid: 'learner-1'));
      addTearDown(() => debugSetSharedGoalSource(null));
      await pumpScreen(
          tester,
          BigGoalWidget(
            clock: FixedClock(now),
            newId: () => 'new-big',
          ));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      await type(tester, 'big-target', '250');
      await tap(tester, find.byKey(const ValueKey('big-practice-days-6')));
      await tap(tester, find.byKey(const ValueKey('big-save')));

      final stored = await tester
          .runAsync(() => GoalStore(firestore: db, uid: 'learner-1').load());
      expect(stored!.bigGoals.single.practiceDaysPerWeek, 6);
      expect(stored.bigGoals.single.sizeEstimate, 250);
    });

    testWidgets('a pause keeps the pace', (tester) async {
      final saved = <BigGoal>[];
      final paced = BigGoal.fromMap(
          {...coffee().toMap(), 'practiceDaysPerWeek': 4, 'sizeEstimate': 300});
      await pumpScreen(
          tester,
          BigGoalWidget(
            goalId: paced.id,
            goals: FakeGoals(GoalSnapshot(bigGoals: [paced])),
            clock: FixedClock(now),
            save: (g) async => saved.add(g),
          ));
      expect(find.byKey(const ValueKey('big-pace')), findsOneWidget);
      expect(
          find.text(
              '4 days a week of practice, about 300 new words and grammar.'),
          findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('big-pause')));
      expect(saved.single.status, GoalStatus.paused);
      expect(saved.single.practiceDaysPerWeek, 4);
      expect(saved.single.sizeEstimate, 300);
    });

    testWidgets('an older goal with no pace shows no pace line',
        (tester) async {
      await pumpScreen(
          tester,
          BigGoalWidget(
            goalId: 'coffee',
            goals: FakeGoals(GoalSnapshot(bigGoals: [coffee()])),
            clock: FixedClock(now),
          ));
      expect(find.text(coffee().endState), findsOneWidget);
      expect(find.byKey(const ValueKey('big-pace')), findsNothing);
    });

    testWidgets(
        'Pick a date opens the Quiet Room day picker, and a tap sets the due '
        'date', (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await tap(tester, find.byKey(const ValueKey('big-due-pick')));
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsOneWidget);
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.text('Due date'), findsWidgets);
      final picker = tester.widget<QrDayPicker>(find.byType(QrDayPicker));
      expect(picker.first, today + 1);
      expect(picker.last, today + 3 * 366);
      expect(picker.today, today);
      expect(picker.initial, today + kDueWeeks.first * 7);

      // The picker opens on the month of 12 weeks out (Feb 26, 2027). Pick the next day.
      final pick = today + kDueWeeks.first * 7 + 1;
      await tester.tap(find.byKey(ValueKey('qr-day-$pick')));
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsNothing);
      expect(find.text('Due ${dayLabel(pick)}.'), findsOneWidget);
      // A picked day is not one of the week chips.
      for (final w in kDueWeeks) {
        expect(
            tester
                .widget<QrChoice>(find.byKey(ValueKey('big-due-$w')))
                .selected,
            isFalse);
      }
    });

    testWidgets('Cancel on the day picker keeps the due date unpicked',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await tap(tester, find.byKey(const ValueKey('big-due-pick')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('qr-day-cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsNothing);
      expect(find.text('No due date yet.'), findsOneWidget);
    });

    testWidgets('a chip shows its choice as selected, to the eye and the ear',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      bool chosen(String key) =>
          tester.widget<QrChoice>(find.byKey(ValueKey(key))).selected;
      expect(chosen('big-practice-days-$kDefaultPracticeDaysPerWeek'), isTrue);
      expect(chosen('big-practice-days-2'), isFalse);
      expect(chosen('big-due-26'), isFalse);
      await tap(tester, find.byKey(const ValueKey('big-practice-days-2')));
      await tap(tester, find.byKey(const ValueKey('big-due-26')));
      expect(chosen('big-practice-days-2'), isTrue);
      expect(chosen('big-practice-days-$kDefaultPracticeDaysPerWeek'), isFalse);
      expect(chosen('big-due-26'), isTrue);
      expect(
          tester
              .getSemantics(find.byKey(const ValueKey('big-practice-days-2'))),
          matchesSemantics(
              label: '2',
              isButton: true,
              hasTapAction: true,
              hasSelectedState: true,
              isSelected: true,
              hasEnabledState: true,
              isEnabled: true));
      // A chip is a full-size tap target.
      expect(
          tester
              .getSize(find.byKey(const ValueKey('big-practice-days-2')))
              .height,
          greaterThanOrEqualTo(QuietRoomMetrics.targetMin));
    });

    testWidgets('a chip fills from the Quiet Room tokens, not the theme blue',
        (tester) async {
      final blue = ThemeData(
          colorScheme:
              ColorScheme.fromSeed(seedColor: const Color(0xFF1E5BFF)));
      tester.view.physicalSize = const Size(1000, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: blue, home: setup([])));
      await tester.pump();
      await tap(tester, find.byKey(const ValueKey('big-free')));
      final t = QuietRoomTokens.of(
          tester.element(find.byKey(const ValueKey('big-practice-days-2'))));
      BoxDecoration fill(String key) => tester
          .widget<Ink>(find.descendant(
              of: find.byKey(ValueKey(key)), matching: find.byType(Ink)))
          .decoration! as BoxDecoration;
      final on = fill('big-practice-days-$kDefaultPracticeDaysPerWeek');
      final off = fill('big-practice-days-2');
      expect(on.color, t.surfaceTinted);
      expect(off.color, t.surface);
      for (final d in [on, off]) {
        expect(d.color, isNot(blue.colorScheme.primary));
        expect(d.color, isNot(blue.colorScheme.primaryContainer));
      }
    });

    testWidgets('every step of setup and upkeep draws only Quiet Room controls',
        (tester) async {
      await pumpScreen(tester, setup([]));
      expectOnlyQuietRoomControls(tester, reason: 'choose');
      await tap(tester, find.byKey(const ValueKey('big-guided')));
      expectOnlyQuietRoomControls(tester, reason: 'guided');
      await tap(tester, find.byKey(const ValueKey('big-back')));
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await fillFreeText(tester);
      expectOnlyQuietRoomControls(tester, reason: 'form');

      for (final status in GoalStatus.values) {
        await pumpScreen(
            tester,
            BigGoalWidget(
              key: ValueKey(status),
              goalId: 'coffee',
              goals:
                  FakeGoals(GoalSnapshot(bigGoals: [coffee(status: status)])),
              clock: FixedClock(now),
            ));
        if (status == GoalStatus.unknown) {
          // A status a later build wrote offers no change, so no button shows but the back
          // arrow.
          final all = find.byWidgetPredicate((w) => w is ButtonStyleButton);
          final icons =
              find.descendant(of: find.byType(IconButton), matching: all);
          expect(all.evaluate().length, icons.evaluate().length);
        } else {
          expectOnlyQuietRoomControls(tester, reason: status.name);
        }
      }
    });
  });

  group('pause or drop', () {
    BigGoalWidget upkeep(List<BigGoal> saved, BigGoal goal) => BigGoalWidget(
          goalId: goal.id,
          goals: FakeGoals(GoalSnapshot(bigGoals: [goal])),
          clock: FixedClock(now),
          save: (g) async => saved.add(g),
        );

    testWidgets('an active goal can be paused, then resumed', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, upkeep(saved, coffee()));
      expect(find.text(coffee().endState), findsOneWidget);
      expect(find.text(kPauseDropLine), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('big-pause')));
      expect(saved.single.status, GoalStatus.paused);
      expect(saved.single.why, coffee().why);
      expect(find.text('Paused'), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('big-resume')));
      expect(saved.last.status, GoalStatus.active);
    });

    testWidgets('an active goal can be dropped, and taken up again',
        (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, upkeep(saved, coffee()));
      await tap(tester, find.byKey(const ValueKey('big-drop')));
      expect(saved.single.status, GoalStatus.dropped);
      expect(find.text('Dropped'), findsOneWidget);
      expect(find.byKey(const ValueKey('big-drop')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('big-resume')));
      expect(saved.last.status, GoalStatus.active);
    });

    testWidgets('a paused goal can be dropped', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(
          tester, upkeep(saved, coffee(status: GoalStatus.paused)));
      expect(find.byKey(const ValueKey('big-pause')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('big-drop')));
      expect(saved.single.status, GoalStatus.dropped);
    });

    testWidgets('a status a later build wrote offers no change',
        (tester) async {
      final later = BigGoal.fromMap({...coffee().toMap(), 'status': 'later'});
      await pumpScreen(tester, upkeep([], later));
      for (final key in ['big-pause', 'big-drop', 'big-resume']) {
        expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
      }
    });

    testWidgets('the wording treats pausing and dropping as normal',
        (tester) async {
      await pumpScreen(tester, upkeep([], coffee()));
      final words = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join(' ')
          .toLowerCase();
      for (final w in ['fail', 'give up', 'quit', 'sure?']) {
        expect(words, isNot(contains(w)), reason: w);
      }
    });

    testWidgets('a pause saves to the goal store', (tester) async {
      final db = FakeFirebaseFirestore();
      final store = GoalStore(firestore: db, uid: 'learner-1');
      await tester.runAsync(() => store.saveBigGoal(coffee()));
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'coffee', goals: store, clock: FixedClock(now)));
      await tap(tester, find.byKey(const ValueKey('big-pause')));
      final stored = await tester.runAsync(store.load);
      expect(stored!.bigGoals.single.status, GoalStatus.paused);
      expect(stored.bigGoals.single.ifThen.cue, 'I am too tired');
    });

    testWidgets('a goal not on the account says so', (tester) async {
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'gone',
              goals: const FakeGoals(GoalSnapshot.empty),
              clock: FixedClock(now)));
      expect(find.text(kGoalMissingLine), findsOneWidget);
    });
  });

  group('where the big goal opens', () {
    testWidgets('All goals offers to set a big goal', (tester) async {
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory()));
      await tap(tester, find.byKey(const ValueKey('goal-set-big')));
      await tester.pumpAndSettle();
      expect(find.byType(BigGoalWidget), findsOneWidget);
      expect(find.text(kBigGoalTitle), findsOneWidget);
    });

    testWidgets('the goal tree opens pause or drop for its goal',
        (tester) async {
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(GoalSnapshot(bigGoals: [coffee()])),
              store: JpStoreMemory()));
      await tap(tester, find.byKey(const ValueKey('tree-upkeep')));
      await tester.pumpAndSettle();
      final screen = tester.widget<BigGoalWidget>(find.byType(BigGoalWidget));
      expect(screen.goalId, 'coffee');
      expect(find.text(kPauseDropLine), findsOneWidget);
    });

    testWidgets('small goal setup with no big goal offers to set one',
        (tester) async {
      await pumpScreen(
          tester,
          GoalSetupWidget(
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory(),
              clock: FixedClock(now)));
      expect(find.text(kNoBigGoalLine), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-set-big')));
      await tester.pumpAndSettle();
      expect(find.byType(BigGoalWidget), findsOneWidget);
    });
  });
}
