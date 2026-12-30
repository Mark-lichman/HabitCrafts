// Tests for the goal tree, the skill detail and All goals (plan 2026-11-30, Task 15, End state
// 16; spec docs/learning-and-mastery-pathways.md, "Completion self-assessment" rules and "Good
// goals" rules): the crown shows skills done, a trunk runs to the roots, each skill is a branch
// with one bar (its items past Learning), a locked skill is dashed and names its gate. Tapping a
// skill shows each item as Mastered, waiting or learning. All goals lists the main goal and the
// others, with the core skills panel.
//
// The quest tree (plan 2026-12-06 design update, Task 6, End states 1 and 5; board
// MTQuestTree): each node says what it adds, a done node shows its day, the feeling picked in
// "I did it" and a "you said" tag, a ready skill has a gold outline and an inline "I did it",
// "+ New small goal" sits at the bottom, and on any goal's tree the Goals tab opens the Goals
// tab page, the Big tree.
//
// The Little tree (plan 2026-12-26 two trees and design gaps, Task 2.2, #493, End states 2 and
// 7): each skill holds its lessons as pills in the four LTSheets states, with the legend and
// the just-done ring, and no lesson draws outside a skill branch. A sheet skill carries its
// upload's title with Vocabulary and Grammar groups, and shows on every linked goal's Little
// tree while a lesson sits in it, and always for a subject that is not vetted. A sheet in a
// subject that is not vetted shows "Not yet available for this subject" and a Request button
// that saves and then reads "Requested". The goldens under test/goldens/
// hold one lesson pill per state; after a deliberate change, run
// `flutter test --update-goldens test/goal_tree_test.dart` and review the new images.
//
// Board 22 (plan 2026-12-11 onboarding, Task 11, End states 4 and 6): the skills are paired
// pills in gate order, a locked skill has its gate caption under its pill, the milestone node
// tops the trunk and the roots row ends it. A listening skill adds each item to Listening and
// to its own kind (#398, ruling 5B), and the roots row lists only the core skills some skill
// adds to (ruling 4A, Task 24). A goal that supports another links up to the north star tree.
//
// The goals and items are made up (D4).

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart'
    show kLearningLabel, kMasteredLabel, kWaitingLabel;
import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart'
    show dayLabel;
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget, kNorthStarTitle;
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart'
    show SelfAssessmentWidget, kYouSaidTag;
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/goals/subject_request_store.dart';
import 'package:habit_craft/quiet_room/lesson_label.dart' show lessonLabel;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart'
    show SheetLessonPage;
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart'
    show SheetSkillGroup, sheetSkillId;
import 'package:habit_craft/quiet_room/materials.dart' show kVettedSubjects;
import 'package:habit_craft/quiet_room/progress_marks.dart' show SkillDot;
import 'package:habit_craft/quiet_room/quiet_room_controls.dart';
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart'
    show ItemGrowth, ItemStage, LessonPill, TreeLeaf;
import 'package:habit_craft/quiet_room/tree/lesson_pill.dart';
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show sheetBranchTitle;

import 'jp_screen_harness.dart' show holdHttpRequests;

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

BigGoal big(String id,
        {int due = 100,
        GoalStatus status = GoalStatus.active,
        String? endState}) =>
    BigGoal(
      id: id,
      why: 'Why $id.',
      endState: endState ?? 'End state $id.',
      startDay: 1,
      dueDay: due,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      status: status,
    );

SmallGoal small(String id,
        {String bigId = 'coffee',
        List<String> items = const [],
        List<String> gate = const [],
        Set<CoreSkill> roots = const {},
        int endDay = 40,
        int? doneDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigId,
      canDo: 'I can $id.',
      itemIds: items,
      gate: gate,
      roots: roots,
      startDay: 1,
      endDay: endDay,
      milestoneDay: endDay - 2,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

MasteryState state(String id, MasteryStatus status) => MasteryState(
      itemId: id,
      status: status,
      leftLearningOn: status == MasteryStatus.learning ? null : 10,
      masteredOn: status == MasteryStatus.mastered ? 30 : null,
      checks: status == MasteryStatus.mastered ? 3 : 1,
    );

/// A made-up course: three words on lesson 1.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    {
      'lesson': 1,
      'items': [
        {'id': 'mizu', 'kana': 'みず', 'gloss': 'water'},
        {'id': 'ocha', 'kana': 'おちゃ', 'gloss': 'tea'},
        {'id': 'pan', 'kana': 'ぱん', 'gloss': 'bread'},
      ],
    },
  ],
});

/// The ids the made-up catalog gives the three words, in order.
List<String> get wordIds => [for (final i in catalog.items) i.id];

/// The coffee goal: greet (done), order (growing, 1 of 3 past Learning), chat (locked behind
/// order). A paused goal and a goal due sooner but dropped sit beside it.
GoalSnapshot coffeeGoals() {
  final ids = wordIds;
  return GoalSnapshot(bigGoals: [
    big('coffee', due: 90, endState: 'Coffee with Takako-san.'),
    big('trip', due: 200, status: GoalStatus.paused, endState: 'A trip.'),
    big('exam', due: 50, status: GoalStatus.dropped, endState: 'An exam.'),
  ], smallGoals: [
    small('greet',
        items: [ids[0]], roots: {CoreSkill.words}, endDay: 20, doneDay: 18),
    small('order',
        items: ids, roots: {CoreSkill.words, CoreSkill.grammar}, endDay: 30),
    small('chat',
        gate: ['order'],
        items: [ids[1]],
        roots: {CoreSkill.conversation},
        endDay: 60),
    small('pack', bigId: 'trip', items: [ids[2]]),
  ]);
}

/// The first word Mastered, the second waiting for a surprise check, the third in Learning.
Map<String, MasteryState> coffeeMastery() {
  final ids = wordIds;
  return {
    ids[0]: state(ids[0], MasteryStatus.mastered),
    ids[1]: state(ids[1], MasteryStatus.waiting),
    ids[2]: state(ids[2], MasteryStatus.learning),
  };
}

Future<JpStoreMemory> storeWith(Map<String, MasteryState> mastery) async {
  final store = JpStoreMemory();
  for (final s in mastery.values) {
    await store.putMastery(s);
  }
  return store;
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump();
}

/// Taps [target], lets the next screen load, and waits out the page transition.
Future<void> tapThrough(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pumpAndSettle();
}

Finder dashedIn(Finder branch) => find.descendant(
    of: branch,
    matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DashedBorderPainter));

/// The coffee goal with one more skill, tea, whose two words have left Learning: ready.
GoalSnapshot readyGoals() {
  final ids = wordIds;
  final goals = coffeeGoals();
  return GoalSnapshot(bigGoals: goals.bigGoals, smallGoals: [
    ...goals.smallGoals,
    small('tea', items: [ids[0], ids[1]], roots: {CoreSkill.words}, endDay: 35),
  ]);
}

/// The coffee goals with a second active goal, kyoto, due after coffee.
GoalSnapshot twoActiveGoals() {
  final goals = coffeeGoals();
  return GoalSnapshot(bigGoals: [
    ...goals.bigGoals,
    big('kyoto', due: 150, endState: 'A day in Kyoto.'),
  ], smallGoals: [
    ...goals.smallGoals,
    small('ask', bigId: 'kyoto', items: [wordIds[2]]),
  ]);
}

/// One "I did it" of [skillId] on [day], with [feeling].
SelfAssessment felt(String skillId, int day, String feeling) => SelfAssessment(
      smallGoalId: skillId,
      day: day,
      answers: const [SuccessAnswer.yes, SuccessAnswer.yes, SuccessAnswer.yes],
      help: HelpLevel.none,
      english: EnglishLevel.aLittle,
      feeling: feeling,
    );

/// The nav bar's current tab on the screen in front.
QuietRoomTab? navCurrent(WidgetTester tester) =>
    tester.widget<QuietRoomNavBar>(find.byType(QuietRoomNavBar)).current;

/// The quest log (Progress) and the Goals tab under one router, opened on the quest log. The
/// goal tree route is built as nav.dart builds it: no goal named is the Goals tab page, the
/// Big tree ([NorthStarTreeWidget]), and a named goal is that goal's Little tree. Today,
/// Library and You are stubs.
Future<GoRouter> pumpGoalTabs(
    WidgetTester tester, GoalSource source, JpStoreMemory store) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: AllGoalsWidget.routePath,
    routes: [
      GoRoute(
        name: GoalTreeWidget.routeName,
        path: GoalTreeWidget.routePath,
        builder: (_, state) {
          final goal = state.uri.queryParameters['goal'];
          return goal == null || goal.isEmpty
              ? NorthStarTreeWidget(
                  goals: source, store: store, catalog: catalog)
              : GoalTreeWidget(
                  goalId: goal,
                  goals: source,
                  store: store,
                  catalog: catalog,
                );
        },
      ),
      GoRoute(
        name: AllGoalsWidget.routeName,
        path: AllGoalsWidget.routePath,
        builder: (_, __) =>
            AllGoalsWidget(goals: source, store: store, catalog: catalog),
      ),
      for (final tab in [
        QuietRoomTab.today,
        QuietRoomTab.library,
        QuietRoomTab.you
      ])
        GoRoute(
          name: tab.routeName,
          path: '/${tab.routeName}',
          builder: (_, __) => Scaffold(body: Text('opened ${tab.name}')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  return router;
}

void main() {
  setUpAll(holdHttpRequests);

  group('the tree, pure', () {
    test('the crown counts the skills done out of the goal\'s skills', () {
      final goals = coffeeGoals();
      final tree =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      expect(tree.branches.map((b) => b.skill.id), ['greet', 'order', 'chat']);
      expect(tree.done, 1);
      expect(crownLine(tree), '1 of 3 skills done');
    });

    test('each branch has one bar: its items past Learning', () {
      final goals = coffeeGoals();
      final tree =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      final order = tree.branches.firstWhere((b) => b.skill.id == 'order');
      // Mastered and waiting have left Learning. Learning has not.
      expect((order.past, order.total), (2, 3));
      final chat = tree.branches.firstWhere((b) => b.skill.id == 'chat');
      expect((chat.past, chat.total), (1, 1));
    });

    test('an item with no state yet is still in Learning', () {
      final goals = coffeeGoals();
      final tree = goalTreeOf(goals.bigGoals.first, goals.smallGoals, const {});
      for (final b in tree.branches) {
        expect(b.past, 0, reason: b.skill.id);
      }
      expect(leftLearning(null), isFalse);
      expect(leftLearning(state('x', MasteryStatus.neu)), isFalse);
      expect(leftLearning(state('x', MasteryStatus.learning)), isFalse);
      expect(leftLearning(state('x', MasteryStatus.waiting)), isTrue);
      expect(leftLearning(state('x', MasteryStatus.mastered)), isTrue);
    });

    test('a locked skill names the can-do of each gate skill not done', () {
      final goals = coffeeGoals();
      final tree =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      final chat = tree.branches.firstWhere((b) => b.skill.id == 'chat');
      expect(chat.status, SkillStatus.locked);
      expect(chat.gate, ['I can order.']);
      expect(gateLine(chat), 'Opens after: I can order.');
      final greet = tree.branches.firstWhere((b) => b.skill.id == 'greet');
      expect(greet.status, SkillStatus.done);
      expect(greet.gate, isEmpty);
    });

    test('a gate that names no skill stays shut and shows its id', () {
      final s = small('solo', gate: ['gone']);
      final tree = goalTreeOf(big('coffee'), [s], const {});
      expect(tree.branches.single.status, SkillStatus.locked);
      expect(tree.branches.single.gate, ['gone']);
    });

    test(
        'with no item kinds known, the roots are the core skills the skills name',
        () {
      final goals = coffeeGoals();
      final tree =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      expect(tree.roots,
          [CoreSkill.words, CoreSkill.grammar, CoreSkill.conversation]);
    });

    test(
        'with the item kinds known, the roots are the core skills the skills add to',
        () {
      final goals = coffeeGoals();
      final tree = goalTreeOf(
          goals.bigGoals.first, goals.smallGoals, coffeeMastery(),
          kindOf: (id) => catalog.byId(id)?.kind);
      // Every item is a word: no skill adds to Grammar, though "order" names it.
      expect(tree.roots, [CoreSkill.words, CoreSkill.conversation]);
    });

    test('the main goal is the active goal due first', () {
      final goals = coffeeGoals();
      expect(mainGoalOf(goals.bigGoals)?.id, 'coffee');
      expect(
          mainGoalOf([big('b', due: 80), big('a', due: 80), big('c', due: 70)])
              ?.id,
          'c');
      expect(mainGoalOf([big('b', due: 80), big('a', due: 80)])?.id, 'a');
      expect(mainGoalOf([big('x', status: GoalStatus.paused)]), isNull);
    });

    group('the short-term goal (operator ruling 1, 2026-12-13)', () {
      test('with no goal supporting another it is the main goal', () {
        final goals = [big('b', due: 80), big('a', due: 80), big('c', due: 70)];
        expect(shortTermGoalOf(goals)?.id, 'c');
        expect(shortTermGoalOf(goals)?.id, mainGoalOf(goals)?.id);
        expect(
            shortTermGoalOf([big('b', due: 80), big('a', due: 80)])?.id, 'a');
        expect(shortTermGoalOf([big('x', status: GoalStatus.paused)]), isNull);
        expect(shortTermGoalOf(const []), isNull);
      });

      test('a north star due first gives way to the goal that supports it', () {
        final goals = [
          big('star', due: 50),
          big('kana', due: 90).copyWith(supportsGoalId: 'star'),
        ];
        expect(mainGoalOf(goals)?.id, 'star');
        expect(shortTermGoalOf(goals)?.id, 'kana');
      });

      test('a paused supporter leaves its north star short-term', () {
        final goals = [
          big('star', due: 50),
          big('kana', due: 30, status: GoalStatus.paused)
              .copyWith(supportsGoalId: 'star'),
        ];
        expect(shortTermGoalOf(goals)?.id, 'star');
        // A chain three deep: the goal at the bottom is the short-term goal.
        expect(
            shortTermGoalOf([
              big('star', due: 10),
              big('mid', due: 20).copyWith(supportsGoalId: 'star'),
              big('low', due: 90).copyWith(supportsGoalId: 'mid'),
              big('solo', due: 95),
            ])?.id,
            'low');
      });

      test(
          'a cycle that rules out every active goal falls back to the main goal',
          () {
        final goals = [
          big('a', due: 10).copyWith(supportsGoalId: 'b'),
          big('b', due: 20).copyWith(supportsGoalId: 'a'),
        ];
        expect(shortTermGoalOf(goals)?.id, 'a');
        expect(shortTermGoalOf(goals)?.id, mainGoalOf(goals)?.id);
        // The other order: the fallback follows the due day, not list order.
        final swapped = [
          big('a', due: 20).copyWith(supportsGoalId: 'b'),
          big('b', due: 10).copyWith(supportsGoalId: 'a'),
        ];
        expect(shortTermGoalOf(swapped)?.id, 'b');
        expect(shortTermGoalOf(swapped)?.id, mainGoalOf(swapped)?.id);
      });
    });

    test('each item of a skill reads Mastered, waiting or learning', () {
      expect(skillItemStateOf(state('x', MasteryStatus.mastered)),
          SkillItemState.mastered);
      expect(skillItemStateOf(state('x', MasteryStatus.waiting)),
          SkillItemState.waiting);
      expect(skillItemStateOf(state('x', MasteryStatus.learning)),
          SkillItemState.learning);
      expect(skillItemStateOf(state('x', MasteryStatus.neu)),
          SkillItemState.learning);
      expect(skillItemStateOf(null), SkillItemState.learning);
      expect(skillItemLabel(SkillItemState.mastered), kMasteredLabel);
      expect(skillItemLabel(SkillItemState.waiting), kWaitingLabel);
      expect(skillItemLabel(SkillItemState.learning), kLearningLabel);
    });

    test(
        'a node adds one point per item to its core skill and one Conversation '
        'for its can-do', () {
      const kinds = {
        'g1': ItemKind.grammar,
        'g2': ItemKind.particle,
        'g3': ItemKind.conjugation,
        'w1': ItemKind.word,
      };
      final tree = goalTreeOf(
          big('coffee'),
          [
            small('verbs', items: ['g1', 'g2', 'g3']),
            small('mixed', items: ['w1', 'g1', 'not-in-course'], endDay: 50),
          ],
          const {},
          kindOf: (id) => kinds[id]);
      expect(addsLine(tree.branches[0]), 'adds 3 Grammar, 1 Conversation');
      expect(addsLine(tree.branches[1]),
          'adds 1 Words, 1 Grammar, 1 Conversation');
      expect(tree.branches[0].adds?.keys,
          [CoreSkill.grammar, CoreSkill.conversation]);
    });

    test('with no course to read, a node does not guess what it adds', () {
      final tree = goalTreeOf(big('coffee'), [
        small('verbs', items: ['g1'])
      ], const {});
      expect(tree.branches.single.adds, isNull);
      expect(addsLine(tree.branches.single), isNull);
    });

    test('a done node reads its day and the feeling of its latest "I did it"',
        () {
      final goals = coffeeGoals();
      final tree = goalTreeOf(
          goals.bigGoals.first, goals.smallGoals, coffeeMastery(),
          assessments: [
            felt('greet', 18, 'proud'),
            felt('greet', 17, 'nervous'),
            felt('order', 19, 'calm'),
          ]);
      final greet = tree.branches.firstWhere((b) => b.skill.id == 'greet');
      expect(greet.assessment?.feeling, 'proud');
      expect(doneLine(greet), 'Done ${dayLabel(18)} · felt proud');
      // A skill not done has no done line, whatever it holds.
      final order = tree.branches.firstWhere((b) => b.skill.id == 'order');
      expect(order.assessment, isNull);
      expect(doneLine(order), isNull);

      final bare =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      expect(doneLine(bare.branches.firstWhere((b) => b.skill.id == 'greet')),
          'Done ${dayLabel(18)}');
    });
  });

  group('the tree screen', () {
    testWidgets('shows the crown, the trunk, a branch per skill and the roots',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      expect(find.text('Coffee with Takako-san.'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-crown')),
              matching: find.text('1 of 3 skills done')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('tree-trunk')), findsOneWidget);
      for (final id in ['greet', 'order', 'chat']) {
        expect(find.byKey(ValueKey('tree-branch-$id')), findsOneWidget);
        expect(find.byKey(ValueKey('tree-bar-$id')), findsOneWidget);
      }
      // The other goal's skill is not on this tree.
      expect(find.byKey(const ValueKey('tree-branch-pack')), findsNothing);
      expect(find.text('2 of 3 past Learning'), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-roots')), findsOneWidget);
      // Every item is a word, so no skill adds to Grammar though "order" names it (ruling 4A).
      for (final r in ['words', 'conversation']) {
        expect(find.byKey(ValueKey('tree-root-$r')), findsOneWidget);
      }
      for (final r in ['kanji', 'grammar']) {
        expect(find.byKey(ValueKey('tree-root-$r')), findsNothing);
      }
    });

    testWidgets('a locked skill is dashed and names its gate', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      final chat = find.byKey(const ValueKey('tree-branch-chat'));
      expect(dashedIn(chat), findsOneWidget);
      expect(
          find.descendant(
              of: chat, matching: find.text('Opens after: I can order.')),
          findsOneWidget);
      for (final id in ['greet', 'order']) {
        expect(dashedIn(find.byKey(ValueKey('tree-branch-$id'))), findsNothing,
            reason: '$id is not locked');
      }
      expect(find.textContaining('Opens after'), findsOneWidget);
    });

    testWidgets('no goal id shows the main goal', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goals: FakeGoals(coffeeGoals()), store: store, catalog: catalog));
      expect(find.text('Coffee with Takako-san.'), findsOneWidget);
    });

    testWidgets('with no goals it says so', (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goals: const EmptyGoalSource(), store: store, catalog: catalog));
      expect(find.text(kNoGoalLine), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-crown')), findsNothing);
    });

    testWidgets(
        'tapping a skill shows each item as Mastered, waiting or learning',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      await tapThrough(tester, find.byKey(const ValueKey('tree-branch-order')));

      expect(find.byType(SkillDetailWidget), findsOneWidget);
      expect(find.text('I can order.'), findsOneWidget);
      final ids = wordIds;
      Finder row(String id) => find.byKey(ValueKey('skill-item-$id'));
      expect(find.descendant(of: row(ids[0]), matching: find.text('みず')),
          findsOneWidget);
      expect(
          find.descendant(of: row(ids[0]), matching: find.text(kMasteredLabel)),
          findsOneWidget);
      expect(
          find.descendant(of: row(ids[1]), matching: find.text(kWaitingLabel)),
          findsOneWidget);
      expect(
          find.descendant(of: row(ids[2]), matching: find.text(kLearningLabel)),
          findsOneWidget);
    });
  });

  group('the quest tree, as drawn', () {
    testWidgets('each node shows what it adds, with skill colour dots',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      final order = find.byKey(const ValueKey('tree-branch-order'));
      expect(
          find.descendant(
              of: order, matching: find.text('adds 3 Words, 1 Conversation')),
          findsOneWidget);
      final dots = tester
          .widgetList<SkillDot>(
              find.descendant(of: order, matching: find.byType(SkillDot)))
          .map((d) => d.skill);
      expect(dots, [CoreSkill.words, CoreSkill.conversation]);
      final greet = find.byKey(const ValueKey('tree-branch-greet'));
      expect(
          find.descendant(
              of: greet, matching: find.text('adds 1 Words, 1 Conversation')),
          findsOneWidget);
    });

    testWidgets(
        'a done node shows its day, the feeling picked in "I did it" and a '
        '"you said" tag', (tester) async {
      final db = FakeFirebaseFirestore();
      final goals = GoalStore(firestore: db, uid: 'learner-1');
      await tester.runAsync(() async {
        final snapshot = coffeeGoals();
        for (final b in snapshot.bigGoals) {
          await goals.saveBigGoal(b);
        }
        for (final s in snapshot.smallGoals) {
          await goals.saveSmallGoal(s);
        }
        await goals.saveAssessment(felt('greet', 17, 'nervous'));
        await goals.saveAssessment(felt('greet', 18, 'proud'));
      });
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee', goals: goals, store: store, catalog: catalog));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      final greet = find.byKey(const ValueKey('tree-branch-greet'));
      expect(
          find.descendant(
              of: greet,
              matching: find.text('Done ${dayLabel(18)} · felt proud')),
          findsOneWidget);
      expect(find.descendant(of: greet, matching: find.text(kYouSaidTag)),
          findsOneWidget);
      // Only the done skill carries them.
      expect(find.text(kYouSaidTag), findsOneWidget);
      expect(find.textContaining('felt '), findsOneWidget);
    });

    testWidgets('a ready skill has a gold outline and an inline "I did it"',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(readyGoals()),
              store: store,
              catalog: catalog));

      final tea = find.byKey(const ValueKey('tree-branch-tea'));
      final t = QuietRoomTokens.of(tester.element(tea));
      Color outline(String id) {
        final card =
            tester.widget<DecoratedBox>(find.byKey(ValueKey('tree-card-$id')));
        return ((card.decoration as BoxDecoration).border as Border).top.color;
      }

      expect(outline('tea'), t.gold500);
      for (final id in ['greet', 'order']) {
        expect(outline(id), isNot(t.gold500), reason: '$id is not ready');
      }
      expect(find.descendant(of: tea, matching: find.text(kIDidItLine)),
          findsOneWidget);
      expect(find.text(kIDidItLine), findsOneWidget,
          reason: 'only the ready skill offers "I did it"');

      await tapThrough(tester, find.byKey(const ValueKey('tree-did-it-tea')));
      expect(
          tester
              .widget<SelfAssessmentWidget>(find.byType(SelfAssessmentWidget))
              .skillId,
          'tea');
    });

    testWidgets('a locked skill stays dashed with "Opens after"',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(readyGoals()),
              store: store,
              catalog: catalog));
      final chat = find.byKey(const ValueKey('tree-branch-chat'));
      expect(dashedIn(chat), findsOneWidget);
      expect(
          find.descendant(
              of: chat, matching: find.textContaining('Opens after')),
          findsOneWidget);
      expect(find.descendant(of: chat, matching: find.text(kIDidItLine)),
          findsNothing);
    });

    testWidgets('"+ New small goal" sits at the bottom, under the roots',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));
      final add = find.byKey(const ValueKey('tree-add-small'));
      expect(find.descendant(of: add, matching: find.text(kNewSmallGoalLine)),
          findsOneWidget);
      expect(find.text('Add a small goal'), findsNothing);
      expect(
          tester.getTopLeft(add).dy,
          greaterThan(tester
              .getBottomLeft(find.byKey(const ValueKey('tree-roots')))
              .dy));
    });
  });

  // Plan 2026-12-26 two trees and design gaps, Task 2.2 (#639, End state 7): the Goals tab
  // page is the Big tree in every case. So no Little tree is the current tab, the main goal's
  // included, and a tap on the Goals tab opens the Big tree. No goal in these fixtures supports
  // another, and the hand-off to the main goal's tree is gone.
  group('the Goals tab', () {
    testWidgets('marks no Little tree current, the main goal\'s included',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      for (final (id, current) in [
        (null, null),
        ('coffee', null),
        ('trip', null),
        ('kyoto', null),
        ('gone', null),
      ]) {
        await pumpScreen(
            tester,
            GoalTreeWidget(
                key: ValueKey('tree-$id'),
                goalId: id,
                goals: FakeGoals(twoActiveGoals()),
                store: store,
                catalog: catalog));
        expect(navCurrent(tester), current, reason: 'goal $id');
      }
    });

    for (final (second, title, branch) in [
      ('coffee', 'Coffee with Takako-san.', 'order'),
      ('trip', 'A trip.', 'pack'),
      ('kyoto', 'A day in Kyoto.', 'ask'),
    ]) {
      testWidgets(
          'Progress, a goal row ($second), then Goals, shows the Big tree '
          'titled kNorthStarTitle', (tester) async {
        final store = await tester.runAsync(() => storeWith(coffeeMastery()));
        final router =
            await pumpGoalTabs(tester, FakeGoals(twoActiveGoals()), store!);
        expect(find.byType(AllGoalsWidget), findsOneWidget);
        expect(navCurrent(tester), QuietRoomTab.progress);

        await tester.ensureVisible(find.byKey(ValueKey('goal-row-$second')));
        await tapThrough(tester, find.byKey(ValueKey('goal-row-$second')));
        expect(find.byType(GoalTreeWidget), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(find.byKey(ValueKey('tree-branch-$branch')), findsOneWidget);
        expect(navCurrent(tester), isNull);

        await tapThrough(tester, find.byKey(const ValueKey('nav-goals')));

        expect(find.byType(AllGoalsWidget), findsNothing);
        expect(find.byType(GoalTreeWidget), findsNothing);
        expect(find.byType(NorthStarTreeWidget), findsOneWidget);
        expect(find.text(kNorthStarTitle), findsOneWidget);
        expect(find.byKey(const ValueKey('north-add')), findsOneWidget);
        // Every goal is a branch of the Big tree, the one just left included.
        for (final id in ['coffee', 'trip', 'kyoto']) {
          expect(find.byKey(ValueKey('north-branch-$id')), findsOneWidget,
              reason: id);
        }
        expect(find.byKey(ValueKey('tree-branch-$branch')), findsNothing);
        expect(navCurrent(tester), QuietRoomTab.goals);
        expect(router.routerDelegate.currentConfiguration.uri.path,
            GoalTreeWidget.routePath);
        expect(router.canPop(), isFalse);
      });
    }
  });

  group('the skill detail screen', () {
    testWidgets('an item not in the catalog shows its id, in Learning',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          SkillDetailWidget(
              skillId: 'odd',
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                big('coffee')
              ], smallGoals: [
                small('odd', items: ['not-a-word'])
              ])),
              store: store,
              catalog: catalog));
      final row = find.byKey(const ValueKey('skill-item-not-a-word'));
      expect(find.descendant(of: row, matching: find.text('not-a-word')),
          findsOneWidget);
      expect(find.descendant(of: row, matching: find.text(kLearningLabel)),
          findsOneWidget);
    });

    testWidgets('a skill that is not on the account says so', (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          SkillDetailWidget(
              skillId: 'gone',
              goals: const EmptyGoalSource(),
              store: store,
              catalog: catalog));
      expect(find.text(kNoSkillLine), findsOneWidget);
    });
  });

  group('All goals', () {
    testWidgets('lists the main goal, the others and the core skills',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(coffeeGoals()), store: store, catalog: catalog));

      final main = find.byKey(const ValueKey('goal-main'));
      expect(
          find.descendant(
              of: main, matching: find.text('Coffee with Takako-san.')),
          findsOneWidget);
      expect(
          find.descendant(of: main, matching: find.text('1 of 3 skills done')),
          findsOneWidget);
      // The dropped exam is due sooner, but only an active goal is the main one.
      final others = find.byKey(const ValueKey('goal-others'));
      expect(find.descendant(of: others, matching: find.text('A trip.')),
          findsOneWidget);
      expect(find.descendant(of: others, matching: find.text('An exam.')),
          findsOneWidget);
      expect(find.descendant(of: others, matching: find.text('Paused')),
          findsOneWidget);
      expect(find.descendant(of: others, matching: find.text('Dropped')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('core-skills')), findsOneWidget);
      expect(find.byKey(const ValueKey('core-words')), findsOneWidget);
    });

    testWidgets('tapping a goal opens its tree', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(coffeeGoals()), store: store, catalog: catalog));

      await tapThrough(tester, find.byKey(const ValueKey('goal-row-trip')));

      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch-pack')), findsOneWidget);
      expect(find.text('0 of 1 skills done'), findsOneWidget);
    });

    testWidgets('with no goals it says so and still shows the core skills',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: const EmptyGoalSource(), store: store, catalog: catalog));
      expect(find.text(kNoGoalLine), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-main')), findsNothing);
      expect(find.byKey(const ValueKey('core-skills')), findsOneWidget);
    });
  });

  // Operator ruling (3) of the Phase 3 Checkpoint: one shared goal-source default. A goal
  // screen given no source reads `sharedGoalSource` (goal_source.dart, Task 26), like the
  // goal setup, the goal upkeep and "I did it".
  group('a goal screen given no source reads the shared goal source', () {
    tearDown(() {
      debugSetSharedGoalSource(null);
      debugSetGoalFirestore(null);
      currentUser = null;
    });

    testWidgets('the goal tree', (tester) async {
      debugSetSharedGoalSource(FakeGoals(coffeeGoals()));
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(tester, GoalTreeWidget(store: store, catalog: catalog));
      expect(find.text('Coffee with Takako-san.'), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch-order')), findsOneWidget);
    });

    testWidgets('the skill detail', (tester) async {
      debugSetSharedGoalSource(FakeGoals(coffeeGoals()));
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(tester,
          SkillDetailWidget(skillId: 'order', store: store, catalog: catalog));
      expect(find.text('I can order.'), findsOneWidget);
      expect(find.text(kNoSkillLine), findsNothing);
    });

    testWidgets('All goals', (tester) async {
      debugSetSharedGoalSource(FakeGoals(coffeeGoals()));
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(tester, AllGoalsWidget(store: store, catalog: catalog));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('goal-main')),
              matching: find.text('Coffee with Takako-san.')),
          findsOneWidget);
    });

    testWidgets('signed out, the goal tree says there is no goal',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(tester, GoalTreeWidget(store: store, catalog: catalog));
      expect(find.text(kNoGoalLine), findsOneWidget);
    });

    testWidgets('signed in, All goals reads the goal store of that user',
        (tester) async {
      final db = FakeFirebaseFirestore();
      debugSetGoalFirestore(db);
      await tester.runAsync(() => GoalStore(firestore: db, uid: 'learner-1')
          .saveBigGoal(big('coffee', endState: 'Coffee with Takako-san.')));
      currentUser = _SignedIn('learner-1');
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(tester, AllGoalsWidget(store: store, catalog: catalog));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(find.text('Coffee with Takako-san.'), findsOneWidget);
    });

    // The oracle reads the source text, not the screens: a second default would have to
    // build its own goal store.
    test('only goal_source.dart builds the goal store of the signed-in user',
        () {
      final builds = RegExp(r'\bGoalStore\(');
      final builders = [
        for (final f in Directory('lib').listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              builds.hasMatch(f.readAsStringSync()))
            f.path.replaceAll(r'\', '/')
      ]..sort();
      expect(builders, [
        'lib/quiet_room/goals/goal_source.dart',
        'lib/quiet_room/goals/goal_store.dart',
      ]);
    });
  });

  // Plan 2026-12-09 starter tree, Task 5, End state 6: the tree and All goals wear the shared
  // Quiet Room controls, and the Goals and Progress tab pages show no back arrow.
  group('the Quiet Room controls', () {
    final back = find.byTooltip('Back');

    // Operator ruling (Checkpoint 2, 2026-12-10): a back arrow shows when a screen sits below
    // the tree (Navigator.canPop), whichever goal it draws, and never on a page with none.
    testWidgets(
        'a tree shows a back arrow only when a screen sits below it, for any goal',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      for (final id in [null, 'coffee', 'trip', 'kyoto', 'gone']) {
        GoalTreeWidget tree() => GoalTreeWidget(
            key: ValueKey('tree-$id'),
            goalId: id,
            goals: FakeGoals(twoActiveGoals()),
            store: store,
            catalog: catalog);
        await pumpScreen(tester, tree());
        expect(back, findsNothing, reason: 'goal $id, nothing below');

        final nav = GlobalKey<NavigatorState>();
        await tester.pumpWidget(MaterialApp(
            key: ValueKey('pushed-$id'),
            navigatorKey: nav,
            home: const Scaffold(body: Text('below'))));
        nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => tree()));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        expect(back, findsOneWidget, reason: 'goal $id, pushed');
      }
    });

    testWidgets(
        'under the router, the main goal\'s tree pushed from All goals shows a '
        'back arrow that goes back to All goals', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpGoalTabs(tester, FakeGoals(coffeeGoals()), store!);
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(back, findsNothing);

      await tapThrough(tester, find.byKey(const ValueKey('goal-row-coffee')));
      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch-order')), findsOneWidget);
      expect(back, findsOneWidget);

      await tapThrough(tester, back);
      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(back, findsNothing);
    });

    testWidgets(
        'under the router, All goals pushed over the Goals tab shows a back '
        'arrow that goes back to the Big tree', (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpGoalTabs(
          tester,
          FakeGoals(
              GoalSnapshot(bigGoals: [big('trip', status: GoalStatus.paused)])),
          store!);
      await tapThrough(tester, find.byKey(const ValueKey('nav-goals')));
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('north-branch-trip')), findsOneWidget);
      expect(back, findsNothing);

      await tapThrough(tester, find.byKey(const ValueKey('north-all-goals')));
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(back, findsOneWidget);

      await tapThrough(tester, back);
      expect(find.byType(AllGoalsWidget), findsNothing);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(back, findsNothing);
    });

    testWidgets('the Goals tab page with no goal shows no back arrow',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goals: const EmptyGoalSource(), store: store, catalog: catalog));
      expect(find.text(kNoGoalLine), findsOneWidget);
      expect(back, findsNothing);
      expect(tester.widget(find.byKey(const ValueKey('tree-set-first-goal'))),
          isA<QrPrimaryButton>());
      expectOnlyQuietRoomButtons(tester);
    });

    testWidgets('with no goal active, "See all goals" is a secondary button',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(const {}));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                big('trip', status: GoalStatus.paused),
              ])),
              store: store,
              catalog: catalog));
      expect(find.text(kNoActiveGoalLine), findsOneWidget);
      expect(back, findsNothing);
      expect(tester.widget(find.byKey(const ValueKey('tree-all-goals'))),
          isA<QrSecondaryButton>());
      expectOnlyQuietRoomButtons(tester);
    });

    testWidgets(
        '"Pause or drop" is a quiet link, not the theme blue, and the title a '
        'Quiet Room heading', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final theme = ThemeData(
          colorScheme:
              ColorScheme.fromSeed(seedColor: const Color(0xFF2962FF)));
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: GoalTreeWidget(
              goals: FakeGoals(readyGoals()), store: store, catalog: catalog)));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();

      final upkeep = find.byKey(const ValueKey('tree-upkeep'));
      expect(tester.widget(upkeep), isA<QrQuietLink>());
      expect(find.descendant(of: upkeep, matching: find.text('Pause or drop')),
          findsOneWidget);
      final color = tester
          .widget<RichText>(find.descendant(
              of: find.text('Pause or drop'), matching: find.byType(RichText)))
          .text
          .style
          ?.color;
      expect(color, const DaylightTokens().inkMuted);
      expect(color, isNot(theme.colorScheme.primary));

      expect(
          find.ancestor(
              of: find.text('Coffee with Takako-san.'),
              matching: find.byType(QrHeading)),
          findsOneWidget);
      expect(tester.widget(find.byKey(const ValueKey('tree-did-it-tea'))),
          isA<QrPrimaryButton>());
      expect(tester.widget(find.byKey(const ValueKey('tree-add-small'))),
          isA<QrSecondaryButton>());
      expectOnlyQuietRoomButtons(tester);
    });

    testWidgets('a paused goal\'s upkeep is a quiet link too', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'trip',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));
      final upkeep = find.byKey(const ValueKey('tree-upkeep'));
      expect(tester.widget(upkeep), isA<QrQuietLink>());
      expect(
          find.descendant(
              of: upkeep, matching: find.text('Take it up again or drop')),
          findsOneWidget);
    });

    testWidgets('All goals, the Progress tab page, shows no back arrow',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          AllGoalsWidget(
              goals: FakeGoals(coffeeGoals()), store: store, catalog: catalog));
      expect(find.byKey(const ValueKey('goal-main')), findsOneWidget);
      expect(back, findsNothing);
      expectOnlyQuietRoomButtons(tester);
    });

    testWidgets(
        'under the router, Progress and the Goals tab both show no back arrow',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpGoalTabs(tester, FakeGoals(coffeeGoals()), store!);
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(back, findsNothing);

      await tapThrough(tester, find.byKey(const ValueKey('nav-goals')));
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(navCurrent(tester), QuietRoomTab.goals);
      expect(back, findsNothing);
    });
  });

  // Plan 2026-12-11 onboarding, Task 11 (#398, D8, End states 4 and 6; board 22): the goal tree
  // draws a trunk, the skills as paired pills in gate order, a gate caption under each locked
  // skill, the milestone node and the roots row. A listening skill adds each item to Listening
  // and to its own kind, and the roots row lists only the core skills some skill adds to (Task
  // 24, rulings 5B and 4A). A goal that supports another links back up to the north star tree.
  group('the goal tree, board 22', () {
    test('the skills come in gate order: each after the skills it waits for',
        () {
      // "late" ends first but waits for "first", which ends last.
      final tree = goalTreeOf(big('coffee'), [
        small('late', gate: ['first'], endDay: 10),
        small('first', endDay: 50),
        small('free', endDay: 20),
        small('gone', gate: ['not-a-skill'], endDay: 5),
      ], const {});
      // A gate that names no skill on the goal orders nothing: "gone" ends first.
      expect(tree.branches.map((b) => b.skill.id),
          ['gone', 'free', 'first', 'late']);
    });

    test('a gate cycle a broken save left orders each skill once', () {
      final order = inGateOrder([
        small('a', gate: ['b'], endDay: 10),
        small('b', gate: ['a'], endDay: 20),
        small('c', gate: ['a'], endDay: 5),
      ]);
      expect(order.map((s) => s.id).toList()..sort(), ['a', 'b', 'c']);
      // The cycle takes the first remaining skill by end day: c waits on a, yet goes first.
      expect(order.map((s) => s.id), ['c', 'a', 'b']);
    });

    test('the pills pair up, two to a row, the last one alone when odd', () {
      expect(pairsOf([1, 2, 3, 4, 5]), [
        [1, 2],
        [3, 4],
        [5],
      ]);
      expect(pairsOf(<int>[]), isEmpty);
    });

    test('the milestone node reads the goal\'s due day', () {
      final goals = coffeeGoals();
      final tree =
          goalTreeOf(goals.bigGoals.first, goals.smallGoals, coffeeMastery());
      expect(milestoneLine(tree), 'Due ${dayLabel(90)}');
    });

    // Operator ruling 5B (2026-12-13, Task 24): each item of a listening skill counts toward
    // Listening and toward its own kind.
    test('a listening skill with 2 words and 1 grammar item adds 3, 2 and 1',
        () {
      final tree = goalTreeOf(
          big('coffee'),
          [
            small('hear',
                items: ['w1', 'w2', 'g1'], roots: {CoreSkill.listening}),
          ],
          const {},
          kindOf: (id) => const {
                'w1': ItemKind.word,
                'w2': ItemKind.word,
                'g1': ItemKind.grammar,
              }[id]);
      final hear = tree.branches.single;
      expect(hear.adds, {
        CoreSkill.words: 2,
        CoreSkill.grammar: 1,
        CoreSkill.listening: 3,
        CoreSkill.conversation: 1,
      });
      expect(addsLine(hear),
          'adds 2 Words, 1 Grammar, 3 Listening, 1 Conversation');
      // The roots row lists each core skill the skill adds to, in CoreSkill order.
      expect(tree.roots, [
        CoreSkill.words,
        CoreSkill.grammar,
        CoreSkill.listening,
        CoreSkill.conversation,
      ]);
    });

    // Operator ruling 4A (2026-12-13, Task 24): the roots row lists only the core skills some
    // skill on the tree adds to. No item kind is Kanji, so Kanji never shows.
    test(
        'a tree whose skills name Kanji but add no kanji item has no Kanji root',
        () {
      final ids = wordIds;
      final tree = goalTreeOf(
          big('coffee'),
          [
            small('read',
                items: ids,
                roots: {CoreSkill.kanji, CoreSkill.words, CoreSkill.grammar}),
          ],
          const {},
          kindOf: (id) => catalog.byId(id)?.kind);
      expect(tree.roots, [CoreSkill.words, CoreSkill.conversation]);
      // With the item kinds not known yet, Kanji still does not show.
      final early = goalTreeOf(big('coffee'), [
        small('read', items: ids, roots: {CoreSkill.kanji, CoreSkill.words}),
      ], const {});
      expect(early.roots, isNot(contains(CoreSkill.kanji)));
    });

    test('a listening skill adds to Listening and to Words (#398)', () {
      final ids = wordIds;
      final tree = goalTreeOf(
          big('coffee'),
          [
            small('sheet', items: ids, roots: {CoreSkill.words}, endDay: 10),
            small('hear',
                items: ids,
                roots: {
                  CoreSkill.words,
                  CoreSkill.listening,
                  CoreSkill.conversation
                },
                endDay: 20),
          ],
          const {},
          kindOf: (id) => catalog.byId(id)?.kind);
      final hear = tree.branches.firstWhere((b) => b.skill.id == 'hear');
      expect(addsLine(hear), 'adds 3 Words, 3 Listening, 1 Conversation');
      final sheet = tree.branches.firstWhere((b) => b.skill.id == 'sheet');
      expect(addsLine(sheet), 'adds 3 Words, 1 Conversation');
      // Every root the tree lists has a skill that adds to it.
      expect(tree.roots, contains(CoreSkill.listening));
      for (final r in tree.roots) {
        expect(tree.branches.any((b) => (b.adds?[r] ?? 0) > 0), isTrue,
            reason: '${r.name} has a skill that adds to it');
      }
    });

    test(
        'a word and a grammar item in a listening skill each count toward Listening '
        'and their own kind', () {
      final tree = goalTreeOf(
          big('coffee'),
          [
            small('repair',
                items: ['w1', 'g1'],
                roots: {CoreSkill.grammar, CoreSkill.listening}),
          ],
          const {},
          kindOf: (id) => const {
                'w1': ItemKind.word,
                'g1': ItemKind.grammar,
              }[id]);
      expect(addsLine(tree.branches.single),
          'adds 1 Words, 1 Grammar, 2 Listening, 1 Conversation');
    });

    testWidgets('the roots row shows no Kanji root when no skill adds kanji',
        (tester) async {
      final ids = wordIds;
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                big('coffee')
              ], smallGoals: [
                small('read', items: ids, roots: {CoreSkill.kanji}),
              ])),
              store: store,
              catalog: catalog));
      expect(find.byKey(const ValueKey('tree-roots')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-root-kanji')), findsNothing);
      expect(find.byKey(const ValueKey('tree-root-words')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('tree-root-conversation')), findsOneWidget);
    });

    testWidgets(
        'draws the milestone node, the trunk, pills in pairs and the roots row',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      final milestone = find.byKey(const ValueKey('tree-milestone'));
      expect(
          find.descendant(
              of: milestone, matching: find.text('Due ${dayLabel(90)}')),
          findsOneWidget);
      expect(
          find.descendant(
              of: milestone,
              matching: find.byKey(const ValueKey('tree-crown'))),
          findsOneWidget);

      Rect at(String key) => tester.getRect(find.byKey(ValueKey(key)));
      final trunk = at('tree-trunk');
      final greet = at('tree-branch-greet');
      final order = at('tree-branch-order');
      final chat = at('tree-branch-chat');
      // greet and order are a pair: one row, one each side of the trunk.
      expect(greet.top, order.top);
      expect(greet.right, lessThanOrEqualTo(trunk.left));
      expect(order.left, greaterThanOrEqualTo(trunk.right));
      // chat is on the next row.
      expect(chat.top, greaterThan(greet.bottom));
      // The milestone sits above the pills, the roots row under them, and the trunk joins them.
      expect(at('tree-milestone').bottom, lessThanOrEqualTo(greet.top));
      expect(at('tree-roots').top, greaterThanOrEqualTo(chat.bottom));
      expect(trunk.top, lessThanOrEqualTo(at('tree-milestone').bottom));
      expect(trunk.bottom, greaterThanOrEqualTo(at('tree-roots').top));
      // The trunk ends at the foot of the roots row's tinted box, not past it.
      final rootsBox = tester.getRect(find
          .descendant(
              of: find.byKey(const ValueKey('tree-roots')),
              matching: find.byType(DecoratedBox))
          .first);
      expect(trunk.bottom, rootsBox.bottom);
      // Each pill is a capsule: its corners round more than a card's.
      final card = tester
          .widget<DecoratedBox>(find.byKey(const ValueKey('tree-card-order')));
      expect(
          ((card.decoration as BoxDecoration).borderRadius as BorderRadius)
              .topLeft
              .x,
          greaterThanOrEqualTo(20));
      // Each root carries its colour dot. The coffee items are all words, so no skill adds to
      // Grammar and the row has no Grammar root (ruling 4A, Task 24).
      for (final r in [CoreSkill.words, CoreSkill.conversation]) {
        final dots = tester.widgetList<SkillDot>(find.descendant(
            of: find.byKey(ValueKey('tree-root-${r.name}')),
            matching: find.byType(SkillDot)));
        expect(dots.map((d) => d.skill), [r]);
      }
    });

    testWidgets('a locked skill has its gate caption under its pill',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(coffeeGoals()),
              store: store,
              catalog: catalog));

      final caption = find.byKey(const ValueKey('tree-gate-chat'));
      expect(
          find.descendant(
              of: caption, matching: find.text('Opens after: I can order.')),
          findsOneWidget);
      expect(
          tester.getRect(caption).top,
          greaterThanOrEqualTo(tester
              .getRect(find.byKey(const ValueKey('tree-card-chat')))
              .bottom));
      // Only the locked skill has one.
      for (final id in ['greet', 'order']) {
        expect(find.byKey(ValueKey('tree-gate-$id')), findsNothing, reason: id);
      }
    });

    testWidgets('fits a phone screen with no overflow', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(readyGoals()),
              store: store,
              catalog: catalog)));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('tree-branch-tea')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a goal that supports another links back up to the north star',
        (tester) async {
      final goals = coffeeGoals();
      final snapshot = GoalSnapshot(bigGoals: [
        ...goals.bigGoals,
        big('kanji', due: 120, endState: 'Kanji from zero.')
            .copyWith(supportsGoalId: 'coffee'),
      ], smallGoals: goals.smallGoals);
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'kanji',
              goals: FakeGoals(snapshot),
              store: store,
              catalog: catalog));

      final up = find.byKey(const ValueKey('tree-up'));
      expect(tester.widget(up), isA<QrQuietLink>());
      expect(find.descendant(of: up, matching: find.text(kUpToNorthStarLine)),
          findsOneWidget);

      await tapThrough(tester, up);
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(find.text('Kanji from zero.'), findsOneWidget);
    });

    // PIN-17: the link names the Big tree's title, and the old words are gone from lib/.
    test('the link up reads "Up to your goals", and the old line is gone', () {
      expect(kUpToNorthStarLine, 'Up to your goals');
      final hits = [
        for (final f in Directory('lib').listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              f.readAsStringSync().contains('Up to your north star'))
            f.path
      ];
      expect(hits, isEmpty);
    });

    testWidgets('a goal that supports none has no link up', (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      // coffee is the north star here: kanji supports it, it supports none.
      final goals = coffeeGoals();
      await pumpScreen(
          tester,
          GoalTreeWidget(
              goalId: 'coffee',
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                ...goals.bigGoals,
                big('kanji').copyWith(supportsGoalId: 'coffee'),
              ], smallGoals: goals.smallGoals)),
              store: store,
              catalog: catalog));
      expect(find.byKey(const ValueKey('tree-up')), findsNothing);
      // A link to a goal not on the account is no link.
      await pumpScreen(
          tester,
          GoalTreeWidget(
              key: const ValueKey('orphan'),
              goalId: 'coffee',
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                big('coffee', due: 90, endState: 'Coffee with Takako-san.')
                    .copyWith(supportsGoalId: 'gone'),
              ], smallGoals: goals.smallGoals)),
              store: store,
              catalog: catalog));
      expect(find.byKey(const ValueKey('tree-up')), findsNothing);
    });
  });

  // Plan 2026-12-26 two trees and design gaps, Task 2.2 (#493, PIN-3, PIN-13, End state 2).
  group('the Little tree lessons', () {
    final menu = sheetSkillId('m1');
    final french = sheetSkillId('f1');

    Future<void> pumpLittle(WidgetTester tester, String goalId,
        {Map<String, Set<String>>? links,
        SubjectRequestStore? requests,
        double width = 1000,
        Future<void> Function(JpStoreMemory store)? seed,
        void Function()? onLoadSheets,
        List<LessonSheet>? sheets}) async {
      final store = await tester.runAsync(() async {
        final s = await storeWith(coffeeMastery());
        await seed?.call(s);
        return s;
      });
      tester.view.physicalSize = Size(width, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: GoalTreeWidget(
          key: ValueKey('little-$goalId'),
          goalId: goalId,
          goals: FakeGoals(twoActiveGoals()),
          store: store,
          catalog: catalog,
          loadSheets: () async {
            onLoadSheets?.call();
            return sheets ?? littleSheets();
          },
          loadSheetGoals: () async =>
              links ??
              {
                'm1': {'order'},
                'f1': {'greet'}
              },
          requests: requests,
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
    }

    Finder lessonPill(String id) => find.byKey(ValueKey('tree-lesson $id'));

    test(
        'a pure read places each lesson in its skill and each sheet skill on '
        'its linked goal', () {
      final goals = twoActiveGoals();
      LittleTreeLessons of(String id) => littleTreeLessonsOf(
            goal: goals.bigGoals.firstWhere((b) => b.id == id),
            smallGoals: goals.smallGoals,
            sheets: littleSheets(),
            mastery: coffeeMastery(),
            formatsOf: (_) => const {},
            sheetGoals: {
              'm1': {'order', 'ask'},
              'f1': {'greet'},
            },
          );
      final coffee = of('coffee');
      List<String> ids(String skill) =>
          [for (final p in coffee.bySkill[skill] ?? const []) p.lesson.id];
      // A course lesson ties greet and order: the first in item order wins.
      expect(ids('greet'), ['L01.1', 'L01.3']);
      // The AI sort placed m1.3 under order.
      expect(ids('order'), ['L01.2', 'm1.3']);
      expect(ids('chat'), isEmpty);
      expect([for (final s in coffee.sheetSkills) s.skill.id], [menu, french]);
      final m1 = coffee.sheetSkills.first;
      expect(m1.skill.title, 'Café menu');
      expect(m1.available, isTrue);
      expect(m1.groups.keys,
          [SheetSkillGroup.vocabulary, SheetSkillGroup.grammar]);
      expect(
          [for (final p in m1.groups[SheetSkillGroup.vocabulary]!) p.lesson.id],
          ['m1.1']);
      expect([for (final p in m1.groups[SheetSkillGroup.grammar]!) p.lesson.id],
          ['m1.2']);
      expect(coffee.sheetSkills.last.available, isFalse);
      // kyoto holds ask, linked to m1: its sheet skill shows there too, French does not.
      final kyoto = of('kyoto');
      expect([for (final s in kyoto.sheetSkills) s.skill.id], [menu]);
      expect(kyoto.bySkill, isEmpty);
      // trip links to no sheet, and no course item is in its skill.
      expect(of('trip').isEmpty, isTrue);
    });

    testWidgets('each skill holds its lessons as pills, with the legend',
        (tester) async {
      await pumpLittle(tester, 'coffee');

      for (final (skill, lessons) in [
        ('greet', ['L01.1', 'L01.3']),
        ('order', ['L01.2', 'm1.3']),
      ]) {
        for (final id in lessons) {
          expect(
              find.descendant(
                  of: find.byKey(ValueKey('tree-branch-$skill')),
                  matching: lessonPill(id)),
              findsOneWidget,
              reason: '$id in $skill');
        }
      }
      // The four states: L01.1 ready (every item past Learning), L01.2 growing, L01.3 done
      // (Mastered), m1.1 not started (dashed).
      for (final (id, state) in [
        ('L01.1', LessonPillState.ready),
        ('L01.2', LessonPillState.growing),
        ('L01.3', LessonPillState.done),
        ('m1.1', LessonPillState.notStarted),
      ]) {
        expect(find.byKey(ValueKey('lesson-pill-state $id ${state.name}')),
            findsOneWidget,
            reason: id);
      }
      expect(find.byKey(const ValueKey('lesson-pill-dashed m1.1')),
          findsOneWidget);
      final legend = find.byKey(const ValueKey('lesson-pill-legend'));
      expect(legend, findsOneWidget);
      for (final s in LessonPillState.values) {
        expect(
            find.descendant(
                of: legend, matching: find.text(lessonPillStateName(s))),
            findsOneWidget,
            reason: s.name);
      }
      expect(tester.takeException(), isNull);
    });

    for (final (name, width) in [('wide', 1000.0), ('phone', 360.0)]) {
      testWidgets('no lesson draws outside a skill branch ($name)',
          (tester) async {
        await pumpLittle(tester, 'coffee', width: width);
        final branches = [
          for (final e in find
              .byWidgetPredicate((w) =>
                  w.key is ValueKey<String> &&
                  (((w.key as ValueKey<String>)
                          .value
                          .startsWith('tree-card-')) ||
                      (w.key as ValueKey<String>)
                          .value
                          .startsWith('tree-sheet-skill ')))
              .evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(branches, isNotEmpty);
        final pills = find.byType(LessonPillView);
        expect(pills, findsAtLeastNWidgets(6));
        for (final e in pills.evaluate()) {
          final pill = e.widget as LessonPillView;
          final r = tester.getRect(find.byWidget(pill));
          expect(
              branches.any((b) =>
                  b.left <= r.left &&
                  b.top <= r.top &&
                  b.right >= r.right &&
                  b.bottom >= r.bottom),
              isTrue,
              reason: '${pill.pill.lesson.id} at $r is in no skill branch');
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'a tap on a pill opens its sheet lesson page, and the tree loads '
        'again after the page closes', (tester) async {
      var loads = 0;
      await pumpLittle(tester, 'coffee', onLoadSheets: () => loads++);
      final before = loads;
      expect(before, greaterThan(0));
      expect(find.byType(SheetLessonPage), findsNothing);

      final pill = lessonPill('L01.1');
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 1));
      expect(
          tester.widget<SheetLessonPage>(find.byType(SheetLessonPage)).lessonId,
          'L01.1');

      Navigator.of(tester.element(find.byType(SheetLessonPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      expect(find.byType(SheetLessonPage), findsNothing);
      expect(lessonPill('L01.1'), findsOneWidget);
      expect(loads, greaterThan(before),
          reason: 'the tree loads again after its lesson page closes');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the lesson just done wears the gold ring', (tester) async {
      await pumpLittle(tester, 'coffee',
          seed: (s) => s
              .markLessonDone('L01.2', atUtc: DateTime.utc(2026, 12, 20))
              .then((_) => s.markLessonDone('L01.1',
                  atUtc: DateTime.utc(2026, 12, 19))));
      expect(find.byKey(const ValueKey('lesson-pill-just-done L01.2')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-pill-just-done L01.1')),
          findsNothing);
      expect(
          tester
              .widget<Text>(
                  find.byKey(const ValueKey('lesson-pill-status L01.2')))
              .data,
          endsWith(kPillJustDoneLine));
    });

    // The carried defects of Task 2.2 and Phase 3 (plan 2026-12-26, operator rulings
    // 2026-12-28 fork A and 2026-12-29 fork B): each Little tree pill names its own sheet,
    // title first, as Library > Lessons, Tonight and the sheet lesson page do.
    String pillSemantics(WidgetTester tester, String id) => tester
        .widget<Semantics>(find
            .descendant(of: lessonPill(id), matching: find.byType(Semantics))
            .first)
        .properties
        .label!;

    testWidgets(
        'the sheet skill carries the upload\'s title, with Vocabulary and '
        'Grammar inside', (tester) async {
      await pumpLittle(tester, 'coffee');
      final branch = find.byKey(ValueKey('tree-sheet-skill $menu'));
      expect(find.descendant(of: branch, matching: find.text('Café menu')),
          findsOneWidget);
      for (final (group, lesson, label) in [
        (SheetSkillGroup.vocabulary, 'm1.1', 'Café menu · Lesson 1'),
        (SheetSkillGroup.grammar, 'm1.2', 'Café menu · Lesson 2'),
      ]) {
        expect(find.descendant(of: branch, matching: find.text(group.label)),
            findsOneWidget);
        final pill = find.descendant(
            of: find.byKey(
                ValueKey('tree-sheet-group-lessons $menu ${group.name}')),
            matching: lessonPill(lesson));
        expect(pill, findsOneWidget, reason: lesson);
        expect(find.descendant(of: pill, matching: find.text(label)),
            findsOneWidget,
            reason: lesson);
        expect(pillSemantics(tester, lesson), startsWith('$label, '),
            reason: lesson);
      }
    });

    testWidgets(
        'two sibling pages in one sheet skill, one in Vocabulary and one in '
        'Grammar, each show their page position', (tester) async {
      final coffee = sheetSkillId('u1');
      LessonSheet page(String id, LessonItem item) => LessonSheet(
            id: id,
            number: null,
            title: 'Coffee words',
            own: true,
            sheetSkill: SheetSkill(id: coffee, title: 'Coffee words'),
            lessons: [
              Lesson(
                  sheetId: id,
                  number: 1,
                  items: [item],
                  tries: const [],
                  minutes: 1,
                  skillId: coffee),
            ],
          );
      await pumpLittle(tester, 'coffee', sheets: [
        ...littleSheets(),
        page(
            'u1a',
            const LessonItem(
                id: 'u1a-w1', kind: LessonItemKind.word, label: 'u1a')),
        page(
            'u1b',
            const LessonItem(
                id: 'u1b-p1', kind: LessonItemKind.pattern, label: '〜がほしい')),
      ], links: {
        'm1': {'order'},
        'f1': {'greet'},
        'u1a': {'order'},
        'u1b': {'order'},
      });
      for (final (group, id, label) in [
        (
          SheetSkillGroup.vocabulary,
          'u1a.1',
          'Coffee words, page 1 · Lesson 1'
        ),
        (SheetSkillGroup.grammar, 'u1b.1', 'Coffee words, page 2 · Lesson 1'),
      ]) {
        final pill = find.descendant(
            of: find.byKey(
                ValueKey('tree-sheet-group-lessons $coffee ${group.name}')),
            matching: lessonPill(id));
        expect(pill, findsOneWidget, reason: id);
        expect(find.descendant(of: pill, matching: find.text(label)),
            findsOneWidget,
            reason: id);
        expect(pillSemantics(tester, id), startsWith('$label, '), reason: id);
      }
      expect(tester.takeException(), isNull);
    });

    // The carried defect of Task 2.2 (plan 2026-12-26, Task 3.1, operator ruling
    // 2026-12-28, fork A): a linked vetted sheet whose every item the AI sort placed under a
    // goal skill holds no lesson in its sheet skill, so it draws no empty titled branch.
    final sorted = sheetSkillId('s1');
    List<LessonSheet> sortedSheets() => [
          ...littleSheets(),
          LessonSheet(
            id: 's1',
            number: null,
            title: 'Coffee words',
            own: true,
            sheetSkill: SheetSkill(id: sorted, title: 'Coffee words'),
            lessons: [
              Lesson(
                  sheetId: 's1',
                  number: 1,
                  items: const [
                    LessonItem(
                        id: 's1-w1', kind: LessonItemKind.word, label: 's1-w1')
                  ],
                  tries: const [],
                  minutes: 1,
                  skillId: 'order'),
            ],
          ),
        ];

    test(
        'a linked vetted sheet whose every item sorts under goal skills has no '
        'sheet skill, and an unvetted one keeps its branch', () {
      final goals = twoActiveGoals();
      final coffee = littleTreeLessonsOf(
        goal: goals.bigGoals.firstWhere((b) => b.id == 'coffee'),
        smallGoals: goals.smallGoals,
        sheets: sortedSheets(),
        mastery: coffeeMastery(),
        formatsOf: (_) => const {},
        sheetGoals: {
          'm1': {'order'},
          'f1': {'greet'},
          's1': {'order'},
        },
      );
      expect([for (final s in coffee.sheetSkills) s.skill.id], [menu, french]);
      expect([for (final p in coffee.bySkill['order']!) p.lesson.id],
          contains('s1.1'));
    });

    testWidgets(
        'two sheets in one skill branch: each pill names its own sheet, title '
        'first', (tester) async {
      await pumpLittle(tester, 'coffee', sheets: sortedSheets(), links: {
        'm1': {'order'},
        'f1': {'greet'},
        's1': {'order'},
      });
      final order = find.byKey(const ValueKey('tree-branch-order'));
      for (final (id, label) in [
        ('L01.2', 'Greetings · Lesson 2'),
        ('m1.3', 'Café menu · Lesson 3'),
        ('s1.1', 'Coffee words · Lesson 1'),
      ]) {
        expect(find.descendant(of: lessonPill(id), matching: find.text(label)),
            findsOneWidget,
            reason: id);
        expect(find.descendant(of: order, matching: lessonPill(id)),
            findsOneWidget,
            reason: id);
        expect(pillSemantics(tester, id), startsWith('$label, '), reason: id);
      }
      expect(
          find.descendant(
              of: lessonPill('L01.1'),
              matching: find.text('Greetings · Lesson 1')),
          findsOneWidget);
      // A course sheet with a title shows its title, never its 第N課 label.
      expect(find.textContaining(lessonLabel(1)), findsNothing);
      expect(tester.takeException(), isNull);
    });

    List<LessonSheet> siblingSheets() {
      final coffee = sheetSkillId('u1');
      final snack = sheetSkillId('u2');
      LessonSheet page(String id, String title, String skill, String upload) =>
          LessonSheet(
            id: id,
            number: null,
            title: title,
            own: true,
            sheetSkill: SheetSkill(id: skill, title: upload),
            lessons: [
              Lesson(
                  sheetId: id,
                  number: 1,
                  items: [
                    LessonItem(
                        id: '$id-w1', kind: LessonItemKind.word, label: id)
                  ],
                  tries: const [],
                  minutes: 1,
                  skillId: 'order'),
            ],
          );
      return [
        ...littleSheets(),
        // One upload: two pages share a title, and a third has its own.
        page('u1a', 'Coffee words', coffee, 'Coffee words'),
        page('u1b', 'Coffee words', coffee, 'Coffee words'),
        page('u1c', 'Milk words', coffee, 'Coffee words'),
        // Another upload: two pages with blank titles fall back to the upload title.
        page('u2a', '', snack, 'Snack menu'),
        page('u2b', '', snack, 'Snack menu'),
      ];
    }

    testWidgets(
        'two sibling pages of one upload that share a sheet name each show '
        'their page position', (tester) async {
      await pumpLittle(tester, 'coffee', sheets: siblingSheets(), links: {
        'm1': {'order'},
        'f1': {'greet'},
        'u1a': {'order'},
        'u1b': {'order'},
        'u1c': {'order'},
        'u2a': {'order'},
        'u2b': {'order'},
      });
      for (final (id, label) in [
        ('u1a.1', 'Coffee words, page 1 · Lesson 1'),
        ('u1b.1', 'Coffee words, page 2 · Lesson 1'),
        ('u1c.1', 'Milk words · Lesson 1'),
        ('u2a.1', 'Snack menu, page 1 · Lesson 1'),
        ('u2b.1', 'Snack menu, page 2 · Lesson 1'),
      ]) {
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('tree-branch-order')),
                matching: lessonPill(id)),
            findsOneWidget,
            reason: id);
        expect(find.descendant(of: lessonPill(id), matching: find.text(label)),
            findsOneWidget,
            reason: id);
        expect(pillSemantics(tester, id), startsWith('$label, '), reason: id);
      }
      expect(tester.takeException(), isNull);
    });

    test(
        'a pill label reads the sheet title, else the upload title, else the '
        'course label, and a pill with no known sheet reads Lesson N', () {
      Lesson one(String sheet) => Lesson(
          sheetId: sheet,
          number: 1,
          items: const [],
          tries: const [],
          minutes: 1);
      LessonPill pill(String sheet) =>
          LessonPill(lesson: one(sheet), items: const [], firstRunDone: false);
      final sheets = [
        LessonSheet(id: 'L02', number: 2, title: '', lessons: [one('L02')]),
        LessonSheet(
            id: 'b1',
            number: null,
            title: '',
            own: true,
            sheetSkill: SheetSkill(id: sheetSkillId('b'), title: 'Bakery'),
            lessons: [one('b1')]),
        // A numbered, titled course sheet leads with its title, as Library rows do.
        LessonSheet(
            id: 'L03', number: 3, title: 'Shop words', lessons: [one('L03')]),
        // A numbered sheet with an empty title reads its upload title, never 第N課.
        LessonSheet(
            id: 'n1',
            number: 4,
            title: '',
            own: true,
            sheetSkill: SheetSkill(id: sheetSkillId('n'), title: 'Noodles'),
            lessons: [one('n1')]),
      ];
      final labels = lessonPillLabelsOf(
          [pill('L02'), pill('b1'), pill('L03'), pill('n1'), pill('gone')],
          sheets);
      expect(labels['L02.1'], '${lessonLabel(2)} · Lesson 1');
      expect(labels['b1.1'], 'Bakery · Lesson 1');
      expect(labels['L03.1'], 'Shop words · Lesson 1');
      expect(labels['n1.1'], 'Noodles · Lesson 1');
      expect(labels['gone.1'], 'Lesson 1');
      // The pill names each sheet as Library > Lessons, Tonight and the sheet lesson page do
      // ([sheetBranchTitle]), the blank-title uploaded page included (Phase 4 Checkpoint
      // ruling, fork B, 2026-12-29).
      for (final s in sheets) {
        expect(labels['${s.id}.1'], '${sheetBranchTitle(s)} · Lesson 1',
            reason: s.id);
      }
    });

    testWidgets(
        'a linked vetted sheet whose every item sorts under goal skills draws '
        'no sheet skill branch', (tester) async {
      await pumpLittle(tester, 'coffee', sheets: sortedSheets(), links: {
        'm1': {'order'},
        'f1': {'greet'},
        's1': {'order'},
      });
      expect(find.byKey(ValueKey('tree-sheet-skill $sorted')), findsNothing);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('tree-branch-order')),
              matching: lessonPill('s1.1')),
          findsOneWidget);
      // The other sheet skills still draw.
      expect(find.byKey(ValueKey('tree-sheet-skill $menu')), findsOneWidget);
      expect(find.byKey(ValueKey('tree-sheet-skill $french')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a sheet linked to two goals shows its sheet skill on both '
        'goals\' Little trees', (tester) async {
      final links = {
        'm1': {'order', 'ask'}
      };
      for (final goal in ['coffee', 'kyoto']) {
        await pumpLittle(tester, goal, links: links);
        final branch = find.byKey(ValueKey('tree-sheet-skill $menu'));
        expect(branch, findsOneWidget, reason: goal);
        expect(find.descendant(of: branch, matching: find.text('Café menu')),
            findsOneWidget,
            reason: goal);
      }
      // A goal with no linked skill shows none.
      await pumpLittle(tester, 'trip', links: links);
      expect(find.byKey(ValueKey('tree-sheet-skill $menu')), findsNothing);
    });

    testWidgets(
        'a sheet in a subject that is not vetted says so, and Request saves '
        'and then reads "Requested"', (tester) async {
      final db = FakeFirebaseFirestore();
      final requests = SubjectRequestStore(firestore: db, uid: 'learner-1');
      await pumpLittle(tester, 'coffee', requests: requests);

      final branch = find.byKey(ValueKey('tree-sheet-skill $french'));
      expect(find.descendant(of: branch, matching: find.text('Le café')),
          findsOneWidget);
      expect(
          find.descendant(
              of: branch, matching: find.text(kNotYetAvailableLine)),
          findsOneWidget);
      // Its lessons do not show.
      expect(lessonPill('f1.1'), findsNothing);
      final button = find.byKey(ValueKey('tree-request $french'));
      expect(tester.widget(button), isA<QrSecondaryButton>());
      expect(
          find.descendant(of: button, matching: find.text(kRequestSubjectLine)),
          findsOneWidget);

      await tester.ensureVisible(button);
      await tester.tap(button);
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      expect(find.descendant(of: button, matching: find.text(kRequestedLine)),
          findsOneWidget);
      expect(tester.widget<QrSecondaryButton>(button).onPressed, isNull);
      final saved = await tester.runAsync(() =>
          db.doc('users/learner-1/$kSubjectRequestsCollection/French').get());
      expect(saved!.data()?[kSubjectRequestSubjectField], 'French');
    });

    testWidgets('a subject already requested reads "Requested" on load',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final requests = SubjectRequestStore(firestore: db, uid: 'learner-1');
      await tester.runAsync(() => requests.request('French'));
      await pumpLittle(tester, 'coffee', requests: requests);
      final button = find.byKey(ValueKey('tree-request $french'));
      expect(find.descendant(of: button, matching: find.text(kRequestedLine)),
          findsOneWidget);
    });

    testWidgets(
        'a Little tree whose only lessons sit in a sheet that is not vetted '
        'draws no pill and no legend', (tester) async {
      // kyoto holds no course lesson (the pure read above), so f1 is its only sheet.
      await pumpLittle(tester, 'kyoto', links: {
        'f1': {'ask'}
      });
      expect(find.byKey(ValueKey('tree-not-yet-available $french')),
          findsOneWidget);
      expect(find.byType(LessonPillView), findsNothing);
      expect(find.byKey(const ValueKey('lesson-pill-legend')), findsNothing);
      // The mirror: the vetted m1 on the same tree draws its pills and the legend.
      await pumpLittle(tester, 'kyoto', links: {
        'm1': {'ask'}
      });
      expect(find.byType(LessonPillView), findsWidgets);
      expect(find.byKey(const ValueKey('lesson-pill-legend')), findsOneWidget);
    });

    testWidgets('a failed lesson read still draws the tree, with no lesson',
        (tester) async {
      final store = await tester.runAsync(() => storeWith(coffeeMastery()));
      await pumpScreen(
          tester,
          GoalTreeWidget(
            goalId: 'coffee',
            goals: FakeGoals(coffeeGoals()),
            store: store,
            catalog: catalog,
            loadSheets: () async => throw StateError('no sheets'),
            loadSheetGoals: () async => const {},
          ));
      expect(find.byKey(const ValueKey('tree-branch-order')), findsOneWidget);
      expect(find.byType(LessonPillView), findsNothing);
      expect(find.byKey(const ValueKey('lesson-pill-legend')), findsNothing);
    });

    test(
        'the design doc holds the not-yet-available line and each vetted '
        'subject in its subject rule', () {
      final doc = File('docs/design/lessons-and-learning-tree.md')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
      expect(kNotYetAvailableLine, 'Not yet available for this subject');
      expect(doc, contains(kNotYetAvailableLine));
      final start = doc.indexOf('\n### Subjects\n');
      expect(start, isNot(-1), reason: 'the doc has no subject rule');
      final rest = doc.substring(start + 1);
      final end = rest.indexOf('\n#', 1);
      final rule = end == -1 ? rest : rest.substring(0, end);
      expect(kVettedSubjects, isNotEmpty);
      for (final s in kVettedSubjects) {
        expect(rule, contains(s), reason: '$s is not in the subject rule');
      }
    });

    // The design doc states when a sheet skill shows as `littleTreeLessonsOf` draws it (plan
    // 2026-12-26, Task 3.1, operator ruling 2026-12-28, fork A): an empty vetted sheet
    // skill is left out, and an unvetted one always shows.
    test(
        'the design doc says a sheet skill shows while a lesson sits in it, '
        'and always for a subject that is not vetted', () {
      final flat = File('docs/design/lessons-and-learning-tree.md')
          .readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      const shows = "The sheet skill shows on every linked goal's Little tree";
      expect(
          flat,
          contains('$shows while a lesson sits in it, and always for a '
              'subject that is not vetted.'));
      expect(flat, isNot(contains('$shows.')),
          reason: 'the doc says an empty vetted sheet skill shows');
    });
  });

  // One golden per lesson pill state, and the just-done ring (#493). Text and the leaf icon
  // draw as glyphs of the test font, and the platform's glyph rasterizer draws their edges:
  // Windows and Linux differ there by a pixel row. So the comparison blanks each glyph run's
  // box in both images, and each test pins the pill's texts and icon by its widgets instead.
  // The shapes, fills, borders and ring outside those boxes match on every platform.
  group('the lesson pill goldens', () {
    late GoldenFileComparator saved;
    _TolerantComparator? tolerant;
    setUpAll(() {
      final current = saved = goldenFileComparator;
      if (current is LocalFileComparator) {
        goldenFileComparator = tolerant = _TolerantComparator(
            Uri.parse('${current.basedir}goal_tree_test.dart'));
      }
    });
    tearDownAll(() => goldenFileComparator = saved);

    LessonPill pillOf(ItemStage stage, {bool started = false}) => LessonPill(
          lesson: const Lesson(
              sheetId: 'g', number: 1, items: [], tries: [], minutes: 1),
          items: [
            ItemGrowth(
              itemId: 'g1',
              stage: stage,
              leaves: [
                TreeLeaf(
                    format: AttemptFormat.hear,
                    have: switch (stage) {
                      ItemStage.seed => started ? 1 : 0,
                      ItemStage.leaves => 1,
                      _ => 3,
                    },
                    need: 3),
              ],
              petals: stage == ItemStage.blossom ? 3 : 0,
            ),
          ],
          firstRunDone: started,
        );

    for (final (name, pill, justDone) in [
      ('not_started', pillOf(ItemStage.seed), false),
      ('growing', pillOf(ItemStage.leaves, started: true), false),
      ('ready', pillOf(ItemStage.bud, started: true), false),
      ('done', pillOf(ItemStage.blossom, started: true), false),
      ('just_done', pillOf(ItemStage.leaves, started: true), true),
    ]) {
      testWidgets('the $name pill', (tester) async {
        tester.view.physicalSize = const Size(260, 180);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: const ValueKey('golden-pill'),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                      width: 200,
                      child: LessonPillView(pill: pill, justDone: justDone)),
                ),
              ),
            ),
          ),
        ));
        final want = switch (name) {
          'not_started' => LessonPillState.notStarted,
          'ready' => LessonPillState.ready,
          'done' => LessonPillState.done,
          _ => LessonPillState.growing,
        };
        expect(lessonPillStateOf(pill), want);
        // The glyphs the comparison blanks: the label, the status line and the leaf icon.
        expect(find.text('Lesson 1'), findsOneWidget);
        expect(find.text(lessonPillStatusLine(pill, justDone: justDone)),
            findsOneWidget);
        final icon = tester.widget<Icon>(find.byKey(
            ValueKey('lesson-pill-state ${pill.lesson.id} ${want.name}')));
        final look = lessonPillLook(
            QuietRoomTokens.of(tester.element(find.byType(LessonPillView))),
            want);
        expect(icon.icon, look.icon);
        expect(icon.color, look.leaf);
        final golden = find.byKey(const ValueKey('golden-pill'));
        final origin = tester.getTopLeft(golden);
        final glyphs =
            find.descendant(of: golden, matching: find.byType(RichText));
        expect(glyphs, findsNWidgets(3));
        tolerant?.masks = [
          for (final e in glyphs.evaluate())
            if (e.renderObject case final RenderBox box)
              (box.localToGlobal(Offset.zero) - origin & box.size).inflate(1),
        ];
        expect(tolerant == null || tolerant!.masks.length == 3, isTrue);
        await expectLater(
            golden, matchesGoldenFile('goldens/lesson_pill_$name.png'));
        tolerant?.masks = const [];
      });
    }
  });
}

/// A golden comparator that blanks [masks] in both images, then passes a diff of at most
/// half a percent of the pixels, so an anti-aliasing edge that differs between platforms does
/// not fail the pill goldens. The pill goldens set [masks] to their glyph boxes: the glyph
/// rasterizer differs by platform (DirectWrite on Windows, FreeType on Linux).
class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  /// The boxes to blank, in image pixels from the image's top left.
  List<Rect> masks = const [];

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
        await _masked(imageBytes), await _masked(await getGoldenBytes(golden)));
    if (result.passed || result.diffPercent <= 0.005) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }

  /// [png] with every pixel inside [masks] set to clear, as a PNG. With no masks, [png].
  Future<Uint8List> _masked(List<int> png) async {
    final bytes = Uint8List.fromList(png);
    if (masks.isEmpty) return bytes;
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final (w, h) = (image.width, image.height);
    final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    image.dispose();
    for (final r in masks) {
      final left = r.left.floor().clamp(0, w),
          right = r.right.ceil().clamp(0, w);
      final top = r.top.floor().clamp(0, h),
          bottom = r.bottom.ceil().clamp(0, h);
      for (var y = top; y < bottom; y++) {
        rgba.fillRange((y * w + left) * 4, (y * w + right) * 4, 0);
      }
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        rgba, w, h, ui.PixelFormat.rgba8888, done.complete);
    final blanked = await done.future;
    final out = (await blanked.toByteData(format: ui.ImageByteFormat.png))!;
    blanked.dispose();
    return out.buffer.asUint8List();
  }
}

/// The sheets of the Little tree tests. L01 is a course sheet over the made-up words: L01.1
/// holds the first two (greet and order tie, greet first), L01.2 the third (order), L01.3 the
/// first (greet). m1 is an upload, "Café menu": two lessons in its sheet skill, one a word and
/// one a pattern, and one the AI sort placed under order. f1 is an upload in French, a
/// subject that is not vetted.
List<LessonSheet> littleSheets() {
  final ids = wordIds;
  LessonItem w(String id) =>
      LessonItem(id: id, kind: LessonItemKind.word, label: id);
  Lesson l(String sheet, int n, List<LessonItem> items, {String? skill}) =>
      Lesson(
          sheetId: sheet,
          number: n,
          items: items,
          tries: const [],
          minutes: 1,
          skillId: skill);
  final menu = sheetSkillId('m1');
  final french = sheetSkillId('f1');
  return [
    LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
      l('L01', 1, [w(ids[0]), w(ids[1])]),
      l('L01', 2, [w(ids[2])]),
      l('L01', 3, [w(ids[0])]),
    ]),
    LessonSheet(
      id: 'm1',
      number: null,
      title: 'Café menu',
      own: true,
      sheetSkill: SheetSkill(id: menu, title: 'Café menu'),
      lessons: [
        l('m1', 1, [w('m1-w1'), w('m1-w2')], skill: menu),
        l(
            'm1',
            2,
            [
              const LessonItem(
                  id: 'm1-p1', kind: LessonItemKind.pattern, label: '〜をください')
            ],
            skill: menu),
        l('m1', 3, [w('m1-w3')], skill: 'order'),
      ],
    ),
    LessonSheet(
      id: 'f1',
      number: null,
      title: 'Le café',
      own: true,
      sheetSkill: SheetSkill(id: french, title: 'Le café'),
      subject: 'French',
      lessons: [
        l('f1', 1, [w('f1-w1')], skill: french),
      ],
    ),
  ];
}

/// Every Material button on screen sits inside a shared Quiet Room control, so none draws the
/// theme's blue (plan 2026-12-09, Task 5, End state 6). An icon button (a back arrow) is built
/// on a button style too, so it is left out of the count.
void expectOnlyQuietRoomButtons(WidgetTester tester) {
  final all = find.byWidgetPredicate((w) => w is ButtonStyleButton);
  final icons = find.descendant(of: find.byType(IconButton), matching: all);
  final quiet = find.descendant(
      of: find.byWidgetPredicate((w) =>
          w is QrPrimaryButton || w is QrSecondaryButton || w is QrQuietLink),
      matching: all);
  expect(quiet, findsWidgets);
  expect(
      all.evaluate().length - icons.evaluate().length, quiet.evaluate().length);
}

/// A signed-in user with a fixed uid.
class _SignedIn extends BaseAuthUser {
  _SignedIn(this.uid);

  @override
  final String uid;
  @override
  bool get loggedIn => true;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: uid);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String newPassword) => null;
  @override
  Future? sendEmailVerification() => null;
}
