// Tests for the goal moments (design update plan 2026-12-06, Task 12; the FFAssess board).
//
// The "I did it" celebration lists the skill's Words and Grammar lines with their colour dots
// counted from the skill's items and their Mastered state, with the board copy "The rest count
// the day each is Mastered" (Phase 2 ruling, Mark, 2026-12-09). A listening skill adds a
// Listening line beside them, as the tree's addsOf counts it (onboarding plan Task 24). It says
// what the done skill unlocks, the skills that open next, with a "See the branch" link to the
// tree. The big goal page draws How much English as a small trend chart, oldest first, in place of
// the text line.
//
// The goals are made up (D4). The items come from the test course fixture.

import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/big_goal_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show kCourseLessonsFile;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

List<String> get words =>
    [for (final i in catalog.ofKind(ItemKind.word).take(3)) i.id];
String get pattern => catalog.ofKind(ItemKind.grammar).first.id;

const int today = 400;
final now = dayStart(today).add(const Duration(hours: 8));

/// The goal began on day 370, so an item Mastered before then is already the learner's.
const int goalStart = 370;

BigGoal coffee() => const BigGoal(
      id: 'coffee',
      why: 'Takako-san is my friend.',
      endState: 'A coffee with Takako-san in Japanese.',
      startDay: goalStart,
      dueDay: today + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: IfThen(cue: 'I am tired', action: 'do one card'),
    );

SmallGoal skill(String id,
        {List<String> items = const [],
        List<String> gate = const [],
        int endDay = today + 5,
        int? doneDay,
        String? canDo,
        Set<CoreSkill> roots = const {}}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'coffee',
      canDo: canDo ?? 'I can $id.',
      itemIds: items,
      gate: gate,
      roots: roots,
      startDay: today - 20,
      endDay: endDay,
      milestoneDay: today,
      keyPhrase: 'お寿司が好きです。',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// Food: three words and one pattern. Words 0 is Mastered since the goal began, word 1 waits
/// for a check, word 2 was Mastered before the goal began, and the pattern is Mastered.
SmallGoal food() => skill('food',
    items: [...words, pattern], canDo: 'I can tell her what I like to eat.');

/// Opens when food is done.
SmallGoal chat() =>
    skill('chat', gate: ['food'], endDay: today + 20, canDo: 'I can chat.');

/// Waits on food and on a skill not done.
SmallGoal trip() => skill('trip',
    gate: ['food', 'order'], endDay: today + 30, canDo: 'I can plan a trip.');

SmallGoal order() =>
    skill('order', endDay: today + 10, canDo: 'I can order a coffee.');

/// Already done, though it names food as its gate.
SmallGoal greet() => skill('greet',
    gate: ['food'], doneDay: today - 1, canDo: 'I can greet her.');

Map<String, MasteryState> mastery() => {
      words[0]: MasteryState(
          itemId: words[0],
          status: MasteryStatus.mastered,
          leftLearningOn: 380,
          masteredOn: 390),
      words[1]: MasteryState(
          itemId: words[1],
          status: MasteryStatus.waiting,
          leftLearningOn: 395,
          checks: 1),
      words[2]: MasteryState(
          itemId: words[2],
          status: MasteryStatus.mastered,
          leftLearningOn: 290,
          masteredOn: 300),
      pattern: MasteryState(
          itemId: pattern,
          status: MasteryStatus.mastered,
          leftLearningOn: 380,
          masteredOn: 392),
    };

ItemKind? kindOf(String id) => catalog.byId(id)?.kind;

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await settle(tester);
}

Future<GoalStore> goalStore(List<SmallGoal> smalls,
    [List<SelfAssessment> past = const []]) async {
  final store = GoalStore(firestore: FakeFirebaseFirestore(), uid: 'learner');
  await store.saveBigGoal(coffee());
  for (final s in smalls) {
    await store.saveSmallGoal(s);
  }
  for (final a in past) {
    await store.saveAssessment(a);
  }
  return store;
}

/// Pumps "I did it" for food, answers every page and saves, so the celebration shows.
/// With [passCatalog] false the widget gets no catalog, as the nav.dart route gives it none.
Future<void> celebrate(WidgetTester tester, List<SmallGoal> smalls,
    {bool passCatalog = true}) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = (await tester.runAsync(() async {
    final s = JpStoreMemory();
    for (final m in mastery().values) {
      await s.putMastery(m);
    }
    return s;
  }))!;
  final goals = (await tester.runAsync(() => goalStore(smalls)))!;
  await tester.pumpWidget(MaterialApp(
    home: SelfAssessmentWidget(
        skillId: 'food',
        goals: goals,
        store: store,
        catalog: passCatalog ? catalog : null,
        clock: FixedClock(now)),
  ));
  await settle(tester);
  for (var i = 0; i < 3; i++) {
    await tapKey(tester, 'ia-q$i-yes');
  }
  await tapKey(tester, 'ia-next');
  await tapKey(tester, 'ia-help-none');
  await tapKey(tester, 'ia-english-aLittle');
  await tapKey(tester, 'ia-next');
  await tapKey(tester, 'ia-feeling-Proud');
  await tapKey(tester, 'ia-submit');
}

SelfAssessment said(String skillId, int day, EnglishLevel english) =>
    SelfAssessment(
        smallGoalId: skillId,
        day: day,
        answers: const [SuccessAnswer.yes],
        help: HelpLevel.none,
        english: english,
        feeling: 'Fun');

void main() {
  setUpAll(holdHttpRequests);

  group('the celebration lines, pure', () {
    test('Words and Grammar count Mastered items, then the can-do', () {
      final lines = plusOneLines(food(),
          kindOf: kindOf, mastery: mastery(), since: goalStart);
      expect(lines.map((l) => (l.skill, l.label)), [
        (CoreSkill.words, '+1 Words'),
        (CoreSkill.grammar, '+1 Grammar'),
        (CoreSkill.conversation, kConversationPointLine),
      ]);
      // Word 1 is not Mastered yet. Word 2 was Mastered before the goal began, so it is
      // neither a point nor still to come.
      expect(lines[0].note, restLine(1));
      expect(restLine(1), '1 to go. $kRestCountLine');
      expect(kRestCountLine, 'The rest count the day each is Mastered.');
      expect(lines[1].note, isNull);
      expect(lines.map((l) => l.youSaid), [false, false, true]);
    });

    test('a kind with no items has no line, and unknown kinds add nothing', () {
      final wordsOnly = skill('w', items: [words[0], words[1], 'gone']);
      final lines = plusOneLines(wordsOnly, kindOf: kindOf, mastery: const {});
      expect(lines.map((l) => (l.skill, l.label, l.note)), [
        (CoreSkill.words, '+0 Words', restLine(2)),
        (CoreSkill.conversation, kConversationPointLine, null),
      ]);
    });

    // Operator rulings 5B and 6A (2026-12-13, Task 24): in a listening skill each item counts
    // toward Listening and toward its own kind, and the lines follow the tree's addsOf.
    test('a listening skill shows Listening beside its Words and Grammar lines',
        () {
      final hear = skill('hear',
          items: [words[0], words[1], pattern], roots: {CoreSkill.listening});
      final all = {
        for (final id in hear.itemIds)
          id: MasteryState(
              itemId: id,
              status: MasteryStatus.mastered,
              leftLearningOn: 380,
              masteredOn: 390),
      };
      final lines =
          plusOneLines(hear, kindOf: kindOf, mastery: all, since: goalStart);
      expect(lines.map((l) => (l.skill, l.label, l.note)), [
        (CoreSkill.words, '+2 Words', null),
        (CoreSkill.grammar, '+1 Grammar', null),
        (CoreSkill.listening, '+3 Listening', null),
        (CoreSkill.conversation, kConversationPointLine, null),
      ]);
      // The lines name the same core skills, with the same counts, as the tree's node.
      final adds = addsOf(hear, kindOf);
      expect(adds, {
        CoreSkill.words: 2,
        CoreSkill.grammar: 1,
        CoreSkill.listening: 3,
        CoreSkill.conversation: 1,
      });
      expect(lines.map((l) => l.skill), adds.keys);
    });

    test('with no item kinds known, only the can-do line shows', () {
      expect(
          plusOneLines(food()).map((l) => l.skill), [CoreSkill.conversation]);
    });

    test('unlocks are the skills whose last open gate was the done skill', () {
      final done = food().copyWith(doneDay: today);
      final all = [done, chat(), trip(), order(), greet()];
      expect(unlocksOf(done, all).map((s) => s.id), ['chat']);
      final orderDone = order().copyWith(doneDay: today - 2);
      final more = [done, chat(), trip(), orderDone, greet()];
      expect(unlocksOf(done, more).map((s) => s.id), ['chat', 'trip']);
      expect(unlocksLine(unlocksOf(done, more)),
          'Unlocks: I can chat. · I can plan a trip.');
      expect(unlocksOf(done, [done, order()]), isEmpty);
    });
  });

  group('the celebration', () {
    testWidgets('lists Words, Grammar and Conversation with their dots',
        (tester) async {
      await celebrate(tester, [food(), chat()]);
      for (final (core, label) in [
        (CoreSkill.words, '+1 Words'),
        (CoreSkill.grammar, '+1 Grammar'),
        (CoreSkill.conversation, kConversationPointLine),
      ]) {
        final line = find.byKey(ValueKey('ia-point-${core.name}'));
        expect(line, findsOneWidget);
        expect(find.descendant(of: line, matching: find.text(label)),
            findsOneWidget);
        final dot = tester.widget<SkillDot>(
            find.descendant(of: line, matching: find.byType(SkillDot)));
        expect(dot.skill, core);
      }
      expect(find.text(restLine(1)), findsOneWidget);
      // Words, then Grammar, then Conversation, as the board orders them.
      double top(CoreSkill c) =>
          tester.getTopLeft(find.byKey(ValueKey('ia-point-${c.name}'))).dy;
      expect(top(CoreSkill.words), lessThan(top(CoreSkill.grammar)));
      expect(top(CoreSkill.grammar), lessThan(top(CoreSkill.conversation)));
    });

    testWidgets('says what it unlocks, and "See the branch" opens the tree',
        (tester) async {
      await celebrate(tester, [food(), chat(), trip(), order()]);
      expect(find.text('Unlocks: I can chat.'), findsOneWidget);
      expect(find.text(kSeeTheBranch), findsOneWidget);
      // "Back to the quest" stays the last thing on the page.
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('ia-see-branch'))).dy,
          lessThan(tester
              .getTopLeft(find.byKey(const ValueKey('ia-back-to-quest')))
              .dy));
      await tapKey(tester, 'ia-see-branch');
      await tester.pumpAndSettle();
      expect(find.byType(SelfAssessmentWidget), findsNothing);
      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          'coffee');
    });

    testWidgets('with nothing to unlock, no Unlocks line and no branch link',
        (tester) async {
      await celebrate(tester, [food(), trip(), order()]);
      expect(find.textContaining('Unlocks'), findsNothing);
      expect(find.byKey(const ValueKey('ia-see-branch')), findsNothing);
    });

    // The nav.dart route passes no catalog, so the widget loads the shipped one after the
    // save. In a test that is the course fixture (flutter_test_config.dart).
    testWidgets('with no catalog passed, loads the shipped one for the lines',
        (tester) async {
      await celebrate(tester, [food(), chat()], passCatalog: false);
      await settle(tester);
      expect(find.byKey(const ValueKey('ia-point-words')), findsOneWidget);
      expect(find.byKey(const ValueKey('ia-point-grammar')), findsOneWidget);
      expect(find.text(restLine(1)), findsOneWidget);
    });

    testWidgets(
        'with no catalog passed and the load failing, reports it and shows '
        'only Conversation', (tester) async {
      final reports = <String>[];
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required String reason, required bool fatal}) async {
        reports.add(reason);
      };
      LessonCatalog.useSourceForTest(
          const FixtureCourseSource(files: {kCourseLessonsFile: null}));
      addTearDown(() {
        debugIsWebOverride = null;
        debugCrashRecorderOverride = null;
        LessonCatalog.useSourceForTest(const FixtureCourseSource());
      });
      await celebrate(tester, [food(), chat()], passCatalog: false);
      await settle(tester);
      expect(reports, contains('while loading the "I did it" catalog'));
      expect(find.byKey(const ValueKey('ia-point-words')), findsNothing);
      expect(find.byKey(const ValueKey('ia-point-grammar')), findsNothing);
      expect(
          find.byKey(const ValueKey('ia-point-conversation')), findsOneWidget);
    });
  });

  group('How much English on the big goal', () {
    testWidgets('is a small chart, oldest first, in place of the text line',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final goals = (await tester.runAsync(() => goalStore([
            food(),
            chat()
          ], [
            said('chat', 395, EnglishLevel.none),
            said('food', 300, EnglishLevel.aLot),
            said('food', 350, EnglishLevel.aLittle),
          ])))!;
      await tester.pumpWidget(MaterialApp(
        home: BigGoalWidget(
            goalId: 'coffee',
            goals: goals,
            store: JpStoreMemory(),
            clock: FixedClock(now)),
      ));
      await settle(tester);
      final chart = find.byKey(const ValueKey('big-english-trend'));
      expect(chart, findsOneWidget);
      expect(tester.widget<EnglishTrendChart>(chart).trend,
          [EnglishLevel.aLot, EnglishLevel.aLittle, EnglishLevel.none]);
      expect(find.descendant(of: chart, matching: find.byType(CustomPaint)),
          findsWidgets);
      // The text line is gone. The chart reads it aloud instead.
      const line = 'How much English, oldest first: A lot, A little, None.';
      expect(find.text(line), findsNothing);
      expect(find.bySemanticsLabel(line), findsOneWidget);
    });

    // The oracle is the laid-out label, never the chart's own label height: each grid line
    // must sit level with the middle of its label, and the labels must fit the box.
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('at text scale $scale the labels fit and the rows sit level',
          (tester) async {
        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: EnglishTrendChart(
                    key: ValueKey('chart'),
                    trend: [EnglishLevel.aLot, EnglishLevel.none]),
              ),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final chart = find.byKey(const ValueKey('chart'));
        final top = tester.getTopLeft(chart).dy;
        final height = tester.getSize(chart).height;
        final labels = [
          for (final r in EnglishTrendChart.rows)
            find.descendant(of: chart, matching: find.text(englishLabel(r)))
        ];
        final label = tester.getSize(labels.first).height;
        expect(height, greaterThanOrEqualTo(3 * label + 2 * 8 - 0.01));
        if (scale == 1.0) expect(height, 72);
        for (var r = 0; r < labels.length; r++) {
          final mid = tester.getCenter(labels[r]).dy - top;
          expect(EnglishTrendChart.rowY(r, height, label), closeTo(mid, 0.01),
              reason: 'row $r at scale $scale');
        }
        // The painter draws its rows with the laid-out label height, so its grid lines and
        // dots sit at the rowY values checked above.
        final paint = tester.widget<CustomPaint>(find
            .descendant(of: chart, matching: find.byType(CustomPaint))
            .last);
        expect(
            (paint.painter as dynamic).label as double, closeTo(label, 0.01));
      });
    }

    testWidgets('with no answers yet, no chart', (tester) async {
      final goals = (await tester.runAsync(() => goalStore([food()])))!;
      await tester.pumpWidget(MaterialApp(
        home: BigGoalWidget(
            goalId: 'coffee',
            goals: goals,
            store: JpStoreMemory(),
            clock: FixedClock(now)),
      ));
      await settle(tester);
      expect(find.byType(EnglishTrendChart), findsNothing);
    });
  });
}
