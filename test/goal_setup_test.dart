// Tests for setting a small goal (plan 2026-11-30, Task 16, End state 17; spec
// docs/learning-and-mastery-pathways.md, "Good goals"): 2 to 4 recommended small goals plus
// "Write my own"; the tools list before the can-do; a key phrase, 3 success questions, an end
// date and a milestone; an exam date becomes the end date (D11); the rule checks C2, C4 (with
// its pace math and the warning above the daily new limit), C5 and C7 run, and the AI checks
// run only behind their flag (D13).
//
// Design update plan 2026-12-06, Task 10 (the FFGoalSet board): the setup runs in four steps,
// each with its C-tags: pick the can-do (C2), why with the borrowed-why banner (C1), done looks
// like with 3 "Did I" questions drafted on the device from the can-do (C3), and plan with the
// end date, the milestone and a suggested if-then (C4 to C7). It ends on a summary card that
// holds Save. A recommendation shows "N of its M already yours". No new goal fields (PIN-8).
//
// The goals and the course are made up (D4).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart'
    show kNewPerDay;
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

/// An AI checker that answers [answer] and counts its calls.
class FakeAi extends AiGoalChecker {
  FakeAi(this.answer);

  List<GoalCheck> answer;
  int calls = 0;

  @override
  Future<List<GoalCheck>> checkSmallGoal(SmallGoal goal, BigGoal big) async {
    calls++;
    return answer;
  }
}

/// Friday, Dec 4 2026, at noon.
final DateTime now = DateTime(2026, 12, 4, 12);
final int today = localDay(now);

BigGoal big(String id,
        {GoalStatus status = GoalStatus.active,
        int checkIn = DateTime.sunday}) =>
    BigGoal(
      id: id,
      why: 'Why $id.',
      endState: 'Coffee with Takako-san.',
      startDay: today - 10,
      dueDay: today + 100,
      checkInWeekday: checkIn,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      status: status,
    );

SmallGoal small(String id, List<String> items, {required int endDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'coffee',
      canDo: 'I can $id.',
      itemIds: items,
      startDay: today,
      endDay: endDay,
      milestoneDay: endDay,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

Map<String, dynamic> word(String kana, String gloss) =>
    {'id': kana, 'kana': kana, 'gloss': gloss};

/// A made-up course: word lessons 1 to 3 and grammar lessons 26 and 27.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
  'grammar': [
    {
      'lesson': 26,
      'points': [
        {'id': 'g.tai', 'pattern': '〜たいです'},
        {'id': 'g.suki', 'pattern': '〜がすきです'},
      ],
    },
    {
      'lesson': 27,
      'points': [
        {'id': 'g.mashou', 'pattern': '〜ましょう'},
      ],
    },
  ],
}, {
  'lessons': [
    {
      'lesson': 1,
      'items': [word('みず', 'water'), word('おちゃ', 'tea')],
    },
    {
      'lesson': 2,
      'items': [word('すし', 'sushi'), word('ぱん', 'bread')],
    },
    {
      'lesson': 3,
      'items': [word('ねこ', 'cat')],
    },
  ],
});

/// The item ids on word lesson [lesson].
List<String> wordsOf(int lesson) => [
      for (final i in catalog.items)
        if (i.lesson == lesson && i.title.isNotEmpty && !i.id.startsWith('g.'))
          i.id
    ];

MasteryState state(String id, MasteryStatus status) => MasteryState(
      itemId: id,
      status: status,
      leftLearningOn: status == MasteryStatus.learning ? null : today - 5,
      checks: 1,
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

/// Opens step [step] (0 to 3) of the setup.
Future<void> toStep(WidgetTester tester, int step) =>
    tap(tester, find.byKey(ValueKey('goal-step-$step')));

/// Opens the summary card: the plan step, then Next.
Future<void> toSummary(WidgetTester tester) async {
  await toStep(tester, 3);
  await tap(tester, find.byKey(const ValueKey('goal-next')));
}

/// Picks day [dayOfMonth] of this month in the open Quiet Room day picker. One tap picks the
/// day and closes the picker. The stock date picker never opens (plan 2026-12-09, Task 5).
Future<void> pickDate(WidgetTester tester, int dayOfMonth) async {
  await tester.pumpAndSettle();
  expect(find.byType(QrDayPicker), findsOneWidget);
  expect(find.byType(DatePickerDialog), findsNothing);
  await tester.tap(find.byKey(ValueKey(
      'qr-day-${dayOfDate(DateTime(now.year, now.month, dayOfMonth))}')));
  await tester.pumpAndSettle();
  expect(find.byType(QrDayPicker), findsNothing);
}

/// Every Material button on screen sits inside a shared Quiet Room control, so none draws the
/// theme's blue (plan 2026-12-09, Task 5, End state 6). An icon button (the back arrow) is
/// built on a button style too, so it is left out of the count.
void expectOnlyQuietRoomButtons(WidgetTester tester, {String? reason}) {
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
}

/// The setup screen for the coffee goal, saving into [saved].
GoalSetupWidget setup(
  List<SmallGoal> saved, {
  GoalSnapshot? goals,
  JpStoreMemory? store,
  AiGoalChecker? ai,
  bool aiOn = false,
}) =>
    GoalSetupWidget(
      goals: FakeGoals(goals ?? GoalSnapshot(bigGoals: [big('coffee')])),
      store: store ?? JpStoreMemory(),
      catalog: catalog,
      clock: FixedClock(now),
      newId: () => 'new-goal',
      save: (g) async => saved.add(g),
      aiChecker: ai,
      aiChecksOn: aiOn,
    );

void main() {
  setUpAll(holdHttpRequests);

  group('recommendations, pure', () {
    test('2 to 4 recommended goals, word and grammar sheets taking turns', () {
      final recs = recommendSmallGoals(
          catalog: catalog, today: today, leftLearning: (_) => false);
      expect(recs, hasLength(kMaxRecommendations));
      expect(recs.map((r) => r.source), [
        'Lesson 1 words',
        'Lesson 26 grammar',
        'Lesson 2 words',
        'Lesson 27 grammar',
      ]);
    });

    test('a recommendation fills every field a small goal needs', () {
      final r = recommendSmallGoals(
          catalog: catalog, today: today, leftLearning: (_) => false).first;
      expect(r.toolIds, wordsOf(1));
      expect(r.canDo, 'I can use the words of lesson 1 in a short talk.');
      expect(r.keyPhrase, 'みず');
      expect(r.successQuestions, draftSuccessQuestions(r.canDo));
      expect(r.successQuestions.first,
          'Did I use the words of lesson 1 in a short talk, outside the app?');
      expect(r.successQuestions, hasLength(kSuccessQuestionCount));
      expect(r.endDay, today + 14);
      expect(r.milestoneDay, r.endDay);
      expect(r.ifThen, isNull);
      expect(r.complete, isTrue);
    });

    test('a sheet past Learning or already in an open goal is not recommended',
        () {
      final pastLearning = wordsOf(1).toSet();
      final recs = recommendSmallGoals(
        catalog: catalog,
        today: today,
        leftLearning: pastLearning.contains,
        inOpenGoals: {...wordsOf(2), 'g.tai', 'g.suki'},
      );
      expect(
          recs.map((r) => r.source), ['Lesson 3 words', 'Lesson 27 grammar']);
    });

    test('the starter questions ask yes or no about the real world and English',
        () {
      expect(kDefaultSuccessQuestions, hasLength(kSuccessQuestionCount));
      for (final q in kDefaultSuccessQuestions) {
        expect(q, startsWith('Did I '));
        expect(q, endsWith('?'));
      }
      expect(
          kDefaultSuccessQuestions.where((q) => q.contains('outside the app')),
          hasLength(1));
      expect(kDefaultSuccessQuestions.where((q) => q.contains('English')),
          hasLength(1));
    });

    test('a grammar recommendation names its patterns in the can-do', () {
      final r = recommendSmallGoals(
          catalog: catalog, today: today, leftLearning: (_) => false)[1];
      expect(r.canDo, 'I can use 〜たいです and 〜がすきです in a short talk.');
      expect(r.toolIds, ['g.tai', 'g.suki']);
    });
  });

  group('starter lessons use the starter label (#417)', () {
    SheetTools sheet(SheetKind kind, int lesson) =>
        SheetTools(kind: kind, lesson: lesson, items: const []);

    test('a sheet label names lesson -19, lesson 0 and lesson 3', () {
      expect(sheet(SheetKind.words, -19).label, 'Starter lesson 1 words');
      expect(sheet(SheetKind.grammar, -19).label, 'Starter lesson 1 grammar');
      expect(sheet(SheetKind.words, 0).label, 'Starter lesson 20 words');
      expect(sheet(SheetKind.grammar, 0).label, 'Starter lesson 20 grammar');
      expect(sheet(SheetKind.words, 3).label, 'Lesson 3 words');
      expect(sheet(SheetKind.grammar, 3).label, 'Lesson 3 grammar');
    });

    test('a word sheet can-do names lesson -19, lesson 0 and lesson 3', () {
      expect(SmallGoalDraft.fromSheet(sheet(SheetKind.words, -19), today).canDo,
          'I can use the words of Starter lesson 1 in a short talk.');
      expect(SmallGoalDraft.fromSheet(sheet(SheetKind.words, 0), today).canDo,
          'I can use the words of Starter lesson 20 in a short talk.');
      expect(SmallGoalDraft.fromSheet(sheet(SheetKind.words, 3), today).canDo,
          'I can use the words of lesson 3 in a short talk.');
    });

    test('a starter recommendation carries the starter label', () {
      final starter = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': [
          {
            'lesson': -19,
            'items': [word('あい', 'love')],
          },
        ],
      });
      final r = recommendSmallGoals(
          catalog: starter, today: today, leftLearning: (_) => false).single;
      expect(r.source, 'Starter lesson 1 words');
      expect(
          r.canDo, 'I can use the words of Starter lesson 1 in a short talk.');
      expect(r.successQuestions.first,
          'Did I use the words of Starter lesson 1 in a short talk, outside the app?');
    });
  });

  group('the goal a draft makes, pure', () {
    test(
        'it keeps the key phrase, 3 questions, end date, milestone and if-then',
        () {
      final draft = SmallGoalDraft.fromSheet(sheetsOf(catalog).first, today)
          .copyWith(
              milestoneDay: today + 9,
              ifThen: const IfThen(cue: 'I am tired', action: 'do one card'));
      final goal = buildSmallGoal(draft,
          id: 'g1', big: big('coffee'), today: today, catalog: catalog);
      expect(goal.bigGoalId, 'coffee');
      expect(goal.itemIds, wordsOf(1));
      expect(goal.keyPhrase, 'みず');
      expect(goal.successQuestions, draftSuccessQuestions(draft.canDo));
      expect(goal.startDay, today);
      expect(goal.endDay, today + 14);
      expect(goal.milestoneDay, today + 9);
      expect(goal.ifThen?.sentence, 'If I am tired, then I will do one card.');
      expect(goal.roots, {CoreSkill.words, CoreSkill.conversation});
      expect(goal.status, GoalStatus.active);
    });

    test('the if-then is optional', () {
      final goal = buildSmallGoal(
          SmallGoalDraft.fromSheet(sheetsOf(catalog).first, today),
          id: 'g1',
          big: big('coffee'),
          today: today);
      expect(goal.ifThen, isNull);
      expect(goal.toMap().containsKey('ifThen'), isFalse);
    });

    test('an exam date becomes the end date and the milestone (D11)', () {
      final draft = SmallGoalDraft.fromSheet(sheetsOf(catalog).first, today)
          .withExam(today + 30);
      expect(draft.examDay, today + 30);
      expect(draft.endDay, today + 30);
      expect(draft.milestoneDay, today + 30);
      final goal =
          buildSmallGoal(draft, id: 'g1', big: big('coffee'), today: today);
      expect(goal.endDay, today + 30);
      expect(goal.milestoneDay, today + 30);
    });

    test('choosing weeks again drops the exam and keeps the milestone in range',
        () {
      final draft = SmallGoalDraft.fromSheet(sheetsOf(catalog).first, today)
          .withExam(today + 40)
          .withWeeks(3, today);
      expect(draft.examDay, isNull);
      expect(draft.endDay, today + 21);
      expect(draft.milestoneDay, today + 21);
    });

    test('a blank goal is not complete until its fields are filled', () {
      final blank = SmallGoalDraft.blank(today);
      expect(blank.complete, isFalse);
      expect(blank.successQuestions, kDefaultSuccessQuestions);
      final noTools = blank.copyWith(
          canDo: 'I can order tea.', keyPhrase: 'おちゃ', milestoneDay: today + 5);
      expect(noTools.complete, isFalse, reason: 'a small goal needs its tools');
      final filled = noTools.copyWith(toolIds: ['おちゃ']);
      expect(filled.complete, isTrue);
      expect(
          filled.copyWith(successQuestions: ['a', '', 'c']).complete, isFalse);
      expect(filled.copyWith(keyPhrase: '  ').complete, isFalse,
          reason: 'a small goal needs its key phrase');
    });
  });

  group('the rule checks, pure', () {
    test('C2 passes a gain, asks about an avoidance and fails an empty can-do',
        () {
      expect(checkApproach('I can talk about food with Takako-san.').outcome,
          CheckOutcome.pass);
      expect(checkApproach('I will stop freezing when she asks.').outcome,
          CheckOutcome.ask);
      expect(checkApproach("Don't use English").outcome, CheckOutcome.ask);
      expect(checkApproach('  ').outcome, CheckOutcome.fail);
    });

    test('C4 is one line of pace math', () {
      final ids = [for (var i = 0; i < 40; i++) 'w$i'];
      final known = ids.take(25).toSet();
      final pace = paceMath(
          toolIds: ids, known: known.contains, today: 100, endDay: 114);
      expect(
          pace.line, '25 of 40 known. 15 new fit in about 2 weeks at 8 a day.');
      final check = checkStretch(pace, span: 14, pastLearning: 3);
      expect(check.id, 'C4');
      expect(check.outcome, CheckOutcome.pass);
      expect(check.message, pace.line);
    });

    test('C4 asks when the new tools need more than the daily new limit', () {
      final ids = [for (var i = 0; i < 200; i++) 'w$i'];
      final pace =
          paceMath(toolIds: ids, known: (_) => false, today: 100, endDay: 114);
      expect(pace.fits, isFalse);
      expect(pace.line,
          '0 of 200 known. 200 new need more than 8 a day to fit in about 2 weeks.');
      expect(checkStretch(pace, span: 14, pastLearning: 0).outcome,
          CheckOutcome.ask);
    });

    test('C4 asks when the goal runs outside 2 to 6 weeks', () {
      final pace = paceMath(
          toolIds: ['a'], known: (_) => false, today: 100, endDay: 170);
      final check = checkStretch(pace, span: 70, pastLearning: 0);
      expect(check.outcome, CheckOutcome.ask);
      expect(check.message, contains('A small goal runs 2 to 6 weeks.'));
      expect(check.message, contains('This one runs about 10 weeks.'));
      final short = checkStretch(pace, span: 10, pastLearning: 0);
      expect(short.outcome, CheckOutcome.ask);
      expect(short.message, contains('This one runs about 1 week.'));
      expect(short.message, isNot(contains('about 1 weeks')));
      final tomorrow = checkStretch(pace, span: 1, pastLearning: 0);
      expect(tomorrow.message, contains('This one runs about 1 week.'));
      expect(tomorrow.message, isNot(contains('about 0 weeks')));
      expect(checkStretch(pace, span: 42, pastLearning: 0).outcome,
          CheckOutcome.pass);
    });

    test('C4 asks when every tool has left Learning, or there are no tools',
        () {
      final pace = paceMath(
          toolIds: ['a', 'b'], known: (_) => true, today: 100, endDay: 114);
      expect(checkStretch(pace, span: 14, pastLearning: 2).outcome,
          CheckOutcome.ask);
      final none =
          paceMath(toolIds: [], known: (_) => false, today: 100, endDay: 114);
      expect(checkStretch(none, span: 14, pastLearning: 0).outcome,
          CheckOutcome.ask);
    });

    test('a warning shows when open goals need more than the daily new limit',
        () {
      final a = small('a', [for (var i = 0; i < 70; i++) 'a$i'], endDay: 110);
      final b = small('b', [for (var i = 0; i < 30; i++) 'b$i'], endDay: 110);
      final perDay = newPerDayNeeded([a, b], known: (_) => false, today: 100);
      expect(perDay, 10);
      expect(overLimitWarning(perDay),
          'Your open goals need about 10 new a day. The daily limit is 8, so some will wait.');
      expect(overLimitWarning(kNewPerDay.toDouble()), isNull);
      expect(
          newPerDayNeeded([b], known: (_) => false, today: 100), lessThan(8));
    });

    test('a tool shared by two goals counts once in the warning', () {
      final shared = [for (var i = 0; i < 70; i++) 's$i'];
      final one = small('one', shared, endDay: 110);
      final two = small('two', shared, endDay: 120);
      // 70 new over 10 days is 7 a day, under the limit of 8.
      expect(newPerDayNeeded([one], known: (_) => false, today: 100), 7);
      expect(newPerDayNeeded([one, two], known: (_) => false, today: 100), 7);
      expect(
          overLimitWarning(
              newPerDayNeeded([one, two], known: (_) => false, today: 100)),
          isNull);
      // A draft holding the same tools adds nothing; its own new tool adds 1 over 10 days.
      expect(
          newPerDayNeeded([one],
              known: (_) => false,
              today: 100,
              draft: (toolIds: shared, endDay: 110)),
          7);
      expect(
          newPerDayNeeded([one],
              known: (_) => false,
              today: 100,
              draft: (toolIds: [...shared, 'x'], endDay: 110)),
          closeTo(7.1, 1e-9));
      // Known tools stay out, and the walk runs nearest end first whatever the order given:
      // three ends first and takes s0 and t0 over 2 days (1 a day), then one counts its
      // other 69 over 10 days (6.9 a day).
      final three = small('three', ['s0', 't0', 't1'], endDay: 102);
      expect(
          newPerDayNeeded([one, three], known: (id) => id == 't1', today: 100),
          closeTo(7.9, 1e-9));
      expect(
          newPerDayNeeded([three, one], known: (id) => id == 't1', today: 100),
          closeTo(7.9, 1e-9));
      // A draft that ends first takes the tools it shares, over its own shorter span: 10 new
      // over 5 days, where the open goal ending at 120 would count them over 20 days.
      final later =
          small('later', [for (var i = 0; i < 10; i++) 'l$i'], endDay: 120);
      expect(
          newPerDayNeeded([later],
              known: (_) => false,
              today: 100,
              draft: (toolIds: later.itemIds, endDay: 105)),
          2);
      // The mirror: a draft that ends last adds nothing the open goal already holds.
      expect(
          newPerDayNeeded([later],
              known: (_) => false,
              today: 100,
              draft: (toolIds: later.itemIds, endDay: 130)),
          0.5);
      // An empty draft on an empty list needs nothing.
      expect(
          newPerDayNeeded(const [],
              known: (_) => false,
              today: 100,
              draft: (toolIds: const [], endDay: 110)),
          0);
    });

    test('C5 needs a milestone between today and the end date', () {
      expect(
          checkMilestone(milestoneDay: null, today: 100, endDay: 114).outcome,
          CheckOutcome.fail);
      expect(checkMilestone(milestoneDay: 99, today: 100, endDay: 114).outcome,
          CheckOutcome.fail);
      expect(checkMilestone(milestoneDay: 115, today: 100, endDay: 114).outcome,
          CheckOutcome.fail);
      expect(checkMilestone(milestoneDay: 110, today: 100, endDay: 114).outcome,
          CheckOutcome.pass);
    });

    test('C7 borrows the big goal\'s weekly check-in', () {
      final check = checkCheckIn(big('coffee'));
      expect(check.outcome, CheckOutcome.pass);
      expect(check.message,
          startsWith('Check-in every Sunday, from the big goal.'));
      expect(checkCheckIn(null).outcome, CheckOutcome.ask);
      expect(checkCheckIn(big('x', checkIn: 0)).outcome, CheckOutcome.ask);
    });

    test('the rule checks are C2, C4, C5 and C7, in order', () {
      final checks = smallGoalRuleChecks(
        canDo: 'I can order tea.',
        toolIds: ['a'],
        known: (_) => false,
        leftLearning: (_) => false,
        today: 100,
        endDay: 114,
        milestoneDay: 110,
        big: big('coffee'),
      );
      expect(checks.map((c) => c.id), ['C2', 'C4', 'C5', 'C7']);
      expect(anyFailed(checks), isFalse);
    });

    test('the AI checks are off until the flag is on (D13)', () async {
      expect(kAiGoalChecksOn, isFalse);
      final ai = FakeAi(const [GoalCheck('C1', CheckOutcome.ask, 'Why?')]);
      final goal = small('a', ['x'], endDay: today + 14);
      expect(await aiGoalChecks(goal, big('coffee'), checker: ai), isEmpty);
      expect(ai.calls, 0);
      expect(await aiGoalChecks(goal, big('coffee'), checker: ai, on: true),
          hasLength(1));
      expect(ai.calls, 1);
    });
  });

  group('the setup screen', () {
    testWidgets('with no big goal it says to set one first', (tester) async {
      await pumpScreen(
          tester,
          GoalSetupWidget(
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory(),
              catalog: catalog,
              clock: FixedClock(now)));
      expect(find.text(kNoBigGoalLine), findsOneWidget);
    });

    testWidgets('a paused big goal takes no small goal', (tester) async {
      await pumpScreen(
          tester,
          GoalSetupWidget(
              bigGoalId: 'coffee',
              goals: FakeGoals(GoalSnapshot(
                  bigGoals: [big('coffee', status: GoalStatus.paused)])),
              store: JpStoreMemory(),
              catalog: catalog,
              clock: FixedClock(now)));
      expect(find.text(kGoalMissingLine), findsOneWidget);
    });

    testWidgets(
        'it shows the big goal it serves, the recommendations and Write my own',
        (tester) async {
      await pumpScreen(tester, setup([]));
      expect(find.text('Serves: Coffee with Takako-san.'), findsOneWidget);
      for (var i = 0; i < kMaxRecommendations; i++) {
        expect(find.byKey(ValueKey('goal-rec-$i')), findsOneWidget);
      }
      expect(find.text(kWriteMyOwn), findsOneWidget);
    });

    testWidgets('with no sheet left to recommend it says every sheet is grown',
        (tester) async {
      await pumpScreen(
          tester,
          setup([],
              goals: GoalSnapshot(bigGoals: [
                big('coffee')
              ], smallGoals: [
                small('talk', [for (final i in catalog.items) i.id],
                    endDay: today + 14)
              ])));
      expect(find.byKey(const ValueKey('goal-rec-0')), findsNothing);
      expect(find.text('Every sheet is grown or in a goal already.'),
          findsOneWidget);
    });

    testWidgets(
        'a recommendation saves after Next through the four steps, every field set',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      // The goal still shows the big goal it serves.
      expect(find.text('Serves: Coffee with Takako-san.'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-save')), findsNothing,
          reason: 'Save sits on the summary card');
      for (var i = 0; i < 4; i++) {
        await tap(tester, find.byKey(const ValueKey('goal-next')));
      }
      expect(find.byKey(const ValueKey('goal-summary')), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-save')));

      expect(saved, hasLength(1));
      final g = saved.single;
      expect(g.id, 'new-goal');
      expect(g.bigGoalId, 'coffee');
      expect(g.canDo, 'I can use the words of lesson 1 in a short talk.');
      expect(g.itemIds, wordsOf(1));
      expect(g.keyPhrase, 'みず');
      expect(g.successQuestions, draftSuccessQuestions(g.canDo));
      expect(g.endDay, today + 14);
      expect(g.milestoneDay, today + 14);
      expect(find.text(kGoalSavedLine), findsOneWidget);
    });

    testWidgets(
        'opened with no screen below, Save returns to the tree of the goal the '
        'small goal joined (Task 23)', (tester) async {
      tester.view.physicalSize = const Size(1000, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final saved = <SmallGoal>[];
      final router = GoRouter(
        initialLocation: '/setup',
        routes: [
          GoRoute(path: '/setup', builder: (_, __) => setup(saved)),
          GoRoute(
            path: GoalTreeWidget.routePath,
            builder: (_, state) => Scaffold(
                body: Text('tree ${state.uri.queryParameters['goal']}')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();

      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toSummary(tester);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      expect(router.routerDelegate.currentConfiguration.uri.toString(),
          '${GoalTreeWidget.routePath}?goal=coffee');
      expect(find.text('tree coffee'), findsOneWidget);
    });

    testWidgets('with no source and no saver, Save writes to the goal store',
        (tester) async {
      final db = FakeFirebaseFirestore();
      debugSetSharedGoalSource(GoalStore(firestore: db, uid: 'learner-1'));
      addTearDown(() => debugSetSharedGoalSource(null));
      await tester.runAsync(() => GoalStore(firestore: db, uid: 'learner-1')
          .saveBigGoal(big('coffee')));
      await pumpScreen(
          tester,
          GoalSetupWidget(
            store: JpStoreMemory(),
            catalog: catalog,
            clock: FixedClock(now),
            newId: () => 'new-goal',
          ));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toSummary(tester);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(find.text(kGoalSavedLine), findsOneWidget);

      final stored = await tester
          .runAsync(() => GoalStore(firestore: db, uid: 'learner-1').load());
      expect(stored!.smallGoals.map((g) => g.id), ['new-goal']);
      expect(stored.smallGoals.single.itemIds, wordsOf(1));
      expect(stored.smallGoals.single.bigGoalId, 'coffee');
    });

    testWidgets('the tools list shows before the can-do', (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      final tools = tester.getTopLeft(find.byKey(const ValueKey('goal-tools')));
      final canDo =
          tester.getTopLeft(find.byKey(const ValueKey('goal-can-do')));
      expect(tools.dy, lessThan(canDo.dy));
      final keyPhrase =
          tester.getTopLeft(find.byKey(const ValueKey('goal-key-phrase')));
      expect(canDo.dy, lessThan(keyPhrase.dy));
    });

    testWidgets(
        'the rule checks show in their own step, and all four on the summary',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      // Step 1 answers C2. Step 4 answers C4, C5 and C7.
      expect(find.byKey(const ValueKey('goal-check-C2')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-check-C4')), findsNothing);
      await toStep(tester, 3);
      expect(find.byKey(const ValueKey('goal-check-C2')), findsNothing);
      for (final id in ['C4', 'C5', 'C7']) {
        expect(find.byKey(ValueKey('goal-check-$id')), findsOneWidget,
            reason: id);
      }
      await toSummary(tester);
      for (final id in ['C2', 'C4', 'C5', 'C7']) {
        expect(find.byKey(ValueKey('goal-check-$id')), findsOneWidget,
            reason: id);
      }
      for (final id in ['C1', 'C3', 'C6']) {
        expect(find.byKey(ValueKey('goal-check-$id')), findsNothing,
            reason: '$id is an AI check, off by its flag');
      }
      expect(
          find.text('Pace: Pass. 0 of 2 known. 2 new fit in about 2 weeks '
              'at 8 a day.'),
          findsOneWidget);
    });

    testWidgets(
        'Write my own: Save waits for the can-do, key phrase and milestone',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-own')));

      Finder save = find.byKey(const ValueKey('goal-save'));
      await toSummary(tester);
      expect(tester.widget<QrPrimaryButton>(save).onPressed, isNull);

      await toStep(tester, 0);
      await tap(tester, find.byKey(const ValueKey('goal-sheet-words-2')));
      expect(find.text('すし  ぱん'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('goal-can-do')),
          'I will stop freezing at the sushi counter.');
      await tester.pump();
      // An avoidance asks for the gain. It never stops the save.
      expect(find.textContaining('Something to gain: Ask.'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-phrase-0')));
      await toSummary(tester);
      expect(tester.widget<QrPrimaryButton>(save).onPressed, isNull,
          reason: 'no milestone yet');

      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-milestone')));
      await pickDate(tester, 10);
      expect(find.text(dayLabel(dayOfDate(DateTime(2026, 12, 10)))),
          findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('goal-if-then')));
      await tester.enterText(
          find.byKey(const ValueKey('goal-if')), 'the counter is busy');
      await tester.enterText(
          find.byKey(const ValueKey('goal-then')), 'point and say すし');
      await tester.pump();

      await tap(tester, find.byKey(const ValueKey('goal-next')));
      await tap(tester, save);
      expect(saved, hasLength(1));
      final g = saved.single;
      expect(g.canDo, 'I will stop freezing at the sushi counter.');
      expect(g.itemIds, wordsOf(2));
      expect(g.keyPhrase, 'すし');
      expect(g.milestoneDay, dayOfDate(DateTime(2026, 12, 10)));
      expect(g.ifThen?.cue, 'the counter is busy');
      expect(g.ifThen?.action, 'point and say すし');
    });

    testWidgets('Write my own with no sheet chosen keeps Save off',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-own')));
      await tester.enterText(
          find.byKey(const ValueKey('goal-can-do')), 'I can order tea.');
      await tester.enterText(
          find.byKey(const ValueKey('goal-key-phrase')), 'おちゃ');
      await tester.pump();
      expect(find.text('No tools yet. Add a sheet below.'), findsOneWidget);
      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-milestone')));
      await pickDate(tester, 10);

      final save = find.byKey(const ValueKey('goal-save'));
      await tap(tester, find.byKey(const ValueKey('goal-next')));
      expect(tester.widget<QrPrimaryButton>(save).onPressed, isNull,
          reason: 'a small goal needs its tools');
      expect(find.textContaining('Add the tools'), findsOneWidget);

      // The mirror: the same goal with a sheet opens Save.
      await toStep(tester, 0);
      await tap(tester, find.byKey(const ValueKey('goal-sheet-words-1')));
      await toSummary(tester);
      expect(tester.widget<QrPrimaryButton>(save).onPressed, isNotNull);
      await tap(tester, save);
      expect(saved.single.itemIds, wordsOf(1));
    });

    testWidgets('an exam date becomes the end date (D11)', (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-1')));
      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-exam')));
      await pickDate(tester, 28);
      final exam = dayOfDate(DateTime(2026, 12, 28));
      expect(find.text('Exam on ${dayLabel(exam)}. It is the end date.'),
          findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-next')));
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(saved.single.endDay, exam);
      expect(saved.single.milestoneDay, exam);
      expect(saved.single.itemIds, ['g.tai', 'g.suki']);
    });

    testWidgets('the end date runs 2 to 6 weeks', (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      for (var w = 2; w <= 6; w++) {
        expect(find.byKey(ValueKey('goal-weeks-$w')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('goal-weeks-1')), findsNothing);
      expect(find.byKey(const ValueKey('goal-weeks-7')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('goal-weeks-6')));
      await tap(tester, find.byKey(const ValueKey('goal-next')));
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(saved.single.endDay, today + 42);
    });

    testWidgets('a warning shows when open goals need more than 8 new a day',
        (tester) async {
      final busy = small('busy', [for (var i = 0; i < 120; i++) 'x$i'],
          endDay: today + 14);
      await pumpScreen(
          tester,
          setup([],
              goals:
                  GoalSnapshot(bigGoals: [big('coffee')], smallGoals: [busy])));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      expect(find.byKey(const ValueKey('goal-pace-warning')), findsOneWidget);
      expect(find.textContaining('The daily limit is 8'), findsOneWidget);
    });

    testWidgets('known tools count in the pace math', (tester) async {
      final store = JpStoreMemory();
      await store.putMastery(state(wordsOf(1).first, MasteryStatus.learning));
      await pumpScreen(tester, setup([], store: store));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      expect(find.textContaining('1 of 2 known. 1 new fit'), findsOneWidget);
    });

    testWidgets('with the AI flag off the AI checker is never called',
        (tester) async {
      final saved = <SmallGoal>[];
      final ai = FakeAi(const [GoalCheck('C1', CheckOutcome.fail, 'No why.')]);
      await pumpScreen(tester, setup(saved, ai: ai));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toSummary(tester);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(ai.calls, 0);
      expect(saved, hasLength(1));
    });

    testWidgets('with the AI flag on, an AI fail stops the save',
        (tester) async {
      final saved = <SmallGoal>[];
      final ai = FakeAi(const [GoalCheck('C1', CheckOutcome.fail, 'No why.')]);
      await pumpScreen(tester, setup(saved, ai: ai, aiOn: true));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toSummary(tester);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(ai.calls, 1);
      expect(saved, isEmpty);
      expect(find.text('Your reason: Fail. No why.'), findsOneWidget);
    });

    testWidgets('after an AI fail, an edit opens Save again and a resave runs',
        (tester) async {
      final saved = <SmallGoal>[];
      final ai = FakeAi(const [GoalCheck('C1', CheckOutcome.fail, 'No why.')]);
      await pumpScreen(tester, setup(saved, ai: ai, aiOn: true));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      final save = find.byKey(const ValueKey('goal-save'));
      await toSummary(tester);
      await tap(tester, save);
      expect(saved, isEmpty);

      await toStep(tester, 0);
      await tester.enterText(find.byKey(const ValueKey('goal-can-do')),
          'I can order water and tea at a cafe.');
      await tester.pump();
      await toSummary(tester);
      expect(tester.widget<QrPrimaryButton>(save).onPressed, isNotNull,
          reason: 'an AI fail must not close Save for good');

      ai.answer = const [GoalCheck('C1', CheckOutcome.pass, 'Clear why.')];
      await tap(tester, save);
      expect(ai.calls, 2);
      expect(saved.single.canDo, 'I can order water and tea at a cafe.');
    });

    testWidgets('the goal tree opens the setup for its goal', (tester) async {
      await pumpScreen(
          tester,
          GoalTreeWidget(
            goalId: 'coffee',
            goals: FakeGoals(GoalSnapshot(bigGoals: [big('coffee')])),
            store: JpStoreMemory(),
            catalog: catalog,
          ));
      await tap(tester, find.byKey(const ValueKey('tree-add-small')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.byType(GoalSetupWidget), findsOneWidget);
      expect(find.text('Serves: Coffee with Takako-san.'), findsOneWidget);
    });
  });

  group('the four steps (FFGoalSet)', () {
    test('the steps run can-do, why, done looks like, plan, with their C-tags',
        () {
      expect(kGoalSetupSteps,
          ['Pick the can-do', 'Why', 'Done looks like', 'Plan']);
      expect(kGoalSetupStepTags, [
        ['C2'],
        ['C1'],
        ['C3'],
        ['C4', 'C5', 'C6', 'C7'],
      ]);
      expect(kGoalSummaryStep, kGoalSetupSteps.length);
    });

    test('3 "Did I" questions are drafted from an "I can" can-do', () {
      final qs =
          draftSuccessQuestions('I can talk about food with Takako-san.');
      expect(qs, [
        'Did I talk about food with Takako-san, outside the app?',
        'Did I say my key phrase and understand the reply?',
        'Did I get through it with at most a couple of English words?',
      ]);
      expect(qs, hasLength(kSuccessQuestionCount));
      for (final q in qs) {
        expect(q, startsWith('Did I '));
        expect(q, endsWith('?'));
      }
      // Any other can-do keeps the starter questions.
      expect(draftSuccessQuestions('I will stop freezing.'),
          kDefaultSuccessQuestions);
      expect(draftSuccessQuestions("I can't order yet."),
          kDefaultSuccessQuestions);
      expect(draftSuccessQuestions(''), kDefaultSuccessQuestions);
      expect(draftSuccessQuestions('i can order tea!').first,
          'Did I order tea, outside the app?');
    });

    test('the suggested if-then is drafted from the can-do and key phrase', () {
      expect(suggestIfThen('I can order tea.', 'おちゃ').sentence,
          'If I freeze when I get the chance to order tea, then I will say おちゃ first.');
      expect(suggestIfThen('Order tea', '  ').sentence,
          'If I freeze when the chance comes, then I will say one word I know first.');
    });

    test('already yours counts the tools Mastered before today', () {
      final mastery = {
        'みず': const MasteryState(
            itemId: 'みず', status: MasteryStatus.mastered, masteredOn: 3),
        'おちゃ': state('おちゃ', MasteryStatus.waiting),
        // Mastered today: a goal saved today starts today, so skill detail does not count it.
        'ごはん': MasteryState(
            itemId: 'ごはん', status: MasteryStatus.mastered, masteredOn: today),
      };
      expect(alreadyYoursOf(['みず', 'おちゃ', 'すし', 'ごはん'], mastery, today), 1);
      expect(alreadyYoursOf(['ごはん'], mastery, today + 1), 1);
      expect(alreadyYoursOfLine(1, 2), '1 of its 2 already yours');
    });

    testWidgets('a recommendation shows N of its M already yours',
        (tester) async {
      final store = JpStoreMemory();
      await store.putMastery(MasteryState(
          itemId: wordsOf(1).first,
          status: MasteryStatus.mastered,
          leftLearningOn: today - 30,
          masteredOn: today - 3,
          checks: 3));
      await pumpScreen(tester, setup([], store: store));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('goal-rec-0')),
              matching: find.text('1 of its 2 already yours')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('goal-rec-1')),
              matching: find.text('0 of its 2 already yours')),
          findsOneWidget);
    });

    testWidgets('the chooser is step 1, pick the can-do, tagged C2',
        (tester) async {
      await pumpScreen(tester, setup([]));
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('Pick the can-do'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-tag-C2')), findsOneWidget);
    });

    testWidgets('Next walks the four steps with their tags, then the summary',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      final next = find.byKey(const ValueKey('goal-next'));

      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-tag-C2')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-can-do')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-key-phrase')), findsOneWidget);

      await tap(tester, next);
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('Why'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-tag-C1')), findsOneWidget);
      final banner = find.byKey(const ValueKey('goal-why-banner'));
      expect(banner, findsOneWidget);
      expect(find.descendant(of: banner, matching: find.text('Why coffee.')),
          findsOneWidget,
          reason: 'the small goal borrows the big goal\'s why');
      expect(find.descendant(of: banner, matching: find.text(kBorrowedWhyLine)),
          findsOneWidget);
      expect(find.byKey(const ValueKey('goal-can-do')), findsNothing);

      await tap(tester, next);
      expect(find.text('Step 3 of 4'), findsOneWidget);
      expect(find.text('Done looks like'), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-tag-C3')), findsOneWidget);
      for (var i = 0; i < kSuccessQuestionCount; i++) {
        expect(find.byKey(ValueKey('goal-question-$i')), findsOneWidget);
      }

      await tap(tester, next);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.text('Plan'), findsOneWidget);
      for (final id in ['C4', 'C5', 'C6', 'C7']) {
        expect(find.byKey(ValueKey('goal-tag-$id')), findsOneWidget,
            reason: id);
      }
      expect(find.byKey(const ValueKey('goal-weeks-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-milestone')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('goal-if-then-suggested')), findsOneWidget);

      await tap(tester, next);
      final summary = find.byKey(const ValueKey('goal-summary'));
      expect(summary, findsOneWidget);
      expect(next, findsNothing);
      for (final text in [
        'I can use the words of lesson 1 in a short talk.',
        'Why coffee.',
        'みず',
        'Did I use the words of lesson 1 in a short talk, outside the app?',
        'Ends ${dayLabel(today + 14)}.',
        'Milestone: ${dayLabel(today + 14)}',
        'No if-then',
      ]) {
        expect(find.descendant(of: summary, matching: find.text(text)),
            findsOneWidget,
            reason: text);
      }

      // Back returns to the plan step.
      await tap(tester, find.byKey(const ValueKey('goal-back')));
      expect(find.text('Step 4 of 4'), findsOneWidget);
    });

    testWidgets(
        'the questions follow the can-do until the learner edits one, then stay',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await tester.enterText(find.byKey(const ValueKey('goal-can-do')),
          'I can order tea at a cafe.');
      await tester.pump();
      await toStep(tester, 2);
      String question(int i) => tester
          .widget<TextField>(find.byKey(ValueKey('goal-question-$i')))
          .controller!
          .text;
      expect(question(0), 'Did I order tea at a cafe, outside the app?');

      await tester.enterText(find.byKey(const ValueKey('goal-question-1')),
          'Did I ask for it cold?');
      await tester.pump();
      await toStep(tester, 0);
      await tester.enterText(
          find.byKey(const ValueKey('goal-can-do')), 'I can order coffee.');
      await tester.pump();
      await toStep(tester, 2);
      expect(question(0), 'Did I order tea at a cafe, outside the app?',
          reason: 'an edited set is the learner\'s own');
      expect(question(1), 'Did I ask for it cold?');

      await toSummary(tester);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(saved.single.successQuestions, [
        'Did I order tea at a cafe, outside the app?',
        'Did I ask for it cold?',
        'Did I get through it with at most a couple of English words?',
      ]);
    });

    testWidgets('the suggested if-then takes one tap and saves on the goal',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      final suggested = suggestIfThen(
          'I can use the words of lesson 1 in a short talk.', 'みず');
      expect(find.text('Suggested: ${suggested.sentence}'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-if-then')));
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('goal-if')))
              .controller!
              .text,
          suggested.cue);
      await tap(tester, find.byKey(const ValueKey('goal-next')));
      expect(find.text(suggested.sentence), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      expect(saved.single.ifThen?.sentence, suggested.sentence);
    });

    testWidgets('Do it again keeps the done skill\'s own questions',
        (tester) async {
      final done = small('order', wordsOf(2), endDay: today - 1);
      await pumpScreen(
          tester,
          GoalSetupWidget(
            againSkillId: 'order',
            goals: FakeGoals(
                GoalSnapshot(bigGoals: [big('coffee')], smallGoals: [done])),
            store: JpStoreMemory(),
            catalog: catalog,
            clock: FixedClock(now),
          ));
      expect(find.text('Step 1 of 4'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('goal-can-do')), 'I can order sushi.');
      await tester.pump();
      await toStep(tester, 2);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('goal-question-0')))
              .controller!
              .text,
          'One?');
    });

    testWidgets('a saved goal holds only the fields a small goal had (PIN-8)',
        (tester) async {
      final saved = <SmallGoal>[];
      await pumpScreen(tester, setup(saved));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-if-then')));
      await tap(tester, find.byKey(const ValueKey('goal-next')));
      await tap(tester, find.byKey(const ValueKey('goal-save')));
      // A literal set, not one built from SmallGoal: a new goal field fails here.
      expect(saved.single.toMap().keys.toSet(), {
        'id',
        'bigGoalId',
        'canDo',
        'itemIds',
        'gate',
        'roots',
        'startDay',
        'endDay',
        'milestoneDay',
        'keyPhrase',
        'successQuestions',
        'ifThen',
        'measures',
        'status',
      });
    });
  });

  // Plan 2026-12-09 starter tree, Task 5, End state 6: the setup wears the shared Quiet Room
  // controls, and its dates open the Quiet Room day picker, not the stock date picker.
  group('the Quiet Room controls', () {
    testWidgets('every step and the summary draw only Quiet Room buttons',
        (tester) async {
      await pumpScreen(tester, setup([]));
      expectOnlyQuietRoomButtons(tester, reason: 'the chooser');
      expect(find.byKey(const ValueKey('goal-own')), findsOneWidget);
      expect(tester.widget(find.byKey(const ValueKey('goal-own'))),
          isA<QrSecondaryButton>());

      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      for (var step = 0; step < 4; step++) {
        await toStep(tester, step);
        expectOnlyQuietRoomButtons(tester, reason: 'step $step');
        expect(tester.widget(find.byKey(const ValueKey('goal-next'))),
            isA<QrPrimaryButton>());
      }
      expect(tester.widget(find.byKey(const ValueKey('goal-back'))),
          isA<QrSecondaryButton>());
      expect(tester.widget(find.byKey(const ValueKey('goal-milestone'))),
          isA<QrSecondaryButton>());
      expect(tester.widget(find.byKey(const ValueKey('goal-exam'))),
          isA<QrSecondaryButton>());
      expect(tester.widget(find.byKey(const ValueKey('goal-if-then'))),
          isA<QrQuietLink>());
      await tap(tester, find.byKey(const ValueKey('goal-if-then')));
      expect(tester.widget(find.byKey(const ValueKey('goal-if-then-skip'))),
          isA<QrQuietLink>());
      expectOnlyQuietRoomButtons(tester, reason: 'the if-then open');

      await tap(tester, find.byKey(const ValueKey('goal-next')));
      expectOnlyQuietRoomButtons(tester, reason: 'the summary');
      expect(tester.widget(find.byKey(const ValueKey('goal-save'))),
          isA<QrPrimaryButton>());
    });

    testWidgets('with no big goal, "Set a big goal" is a secondary button',
        (tester) async {
      await pumpScreen(
          tester,
          GoalSetupWidget(
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory(),
              catalog: catalog,
              clock: FixedClock(now)));
      expect(tester.widget(find.byKey(const ValueKey('goal-set-big'))),
          isA<QrSecondaryButton>());
      expectOnlyQuietRoomButtons(tester);
    });

    testWidgets(
        'the milestone opens the Quiet Room day picker from today to the end '
        'date, and Cancel keeps the day unpicked', (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-milestone')));
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsOneWidget);
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.text('Milestone day'), findsOneWidget);
      final picker = tester.widget<QrDayPicker>(find.byType(QrDayPicker));
      expect(picker.first, today);
      expect(picker.today, today);
      // The recommendation ends 2 weeks out, with its milestone on the end date.
      expect(picker.last, today + 14);
      expect(picker.initial, today + 14);

      await tester.tap(find.byKey(const ValueKey('qr-day-cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsNothing);
      expect(find.text(dayLabel(today + 14)), findsOneWidget);
    });

    testWidgets('the exam date opens the Quiet Room day picker, a year ahead',
        (tester) async {
      await pumpScreen(tester, setup([]));
      await tap(tester, find.byKey(const ValueKey('goal-rec-0')));
      await toStep(tester, 3);
      await tap(tester, find.byKey(const ValueKey('goal-exam')));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      final picker = tester.widget<QrDayPicker>(find.byType(QrDayPicker));
      expect(find.text('Exam day'), findsOneWidget);
      expect(picker.first, today + 1);
      expect(picker.last, today + 366);
    });
  });
}
