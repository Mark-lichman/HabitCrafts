// Tests for the skill detail as the FFSkillDetail board draws it (design update plan 2026-12-06,
// Task 8, End state 5): the items sit in three sections with counts, Mastered, Waiting for a
// check and Learning, and the grammar points sit under Patterns. The screen shows the key
// phrase, the milestone and "N already yours". A Learning item shows its W/S/H/P tick dots and
// no date. A back link opens the goal's tree, also when the skill detail is the only route.
//
// The goals are made up (D4). The items come from the test course fixture.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart'
    show kLearningLabel, kMasteredLabel, kWaitingLabel;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart'
    show dayLabel;
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

const bigGoal = BigGoal(
  id: 'coffee',
  why: 'Why.',
  endState: 'Coffee with Takako-san.',
  startDay: 1,
  dueDay: 400,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

/// The skill starts on day 10, so an item Mastered before then is already yours.
const int startDay = 10;
const int milestoneDay = 340;

SmallGoal orderSkill(List<String> items) => SmallGoal(
      id: 'order',
      bigGoalId: 'coffee',
      canDo: 'I can order a coffee.',
      itemIds: items,
      startDay: startDay,
      endDay: 350,
      milestoneDay: milestoneDay,
      keyPhrase: 'コーヒーをください',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

List<ItemDef> get words => catalog.ofKind(ItemKind.word).take(5).toList();
ItemDef get pattern => catalog.ofKind(ItemKind.grammar).first;

/// An id no catalog item has: it shows its id, in Learning.
const String oddId = 'not-a-word';

ProbeDef probeIn(ItemDef item, AttemptFormat format) =>
    item.scoredProbes.firstWhere((p) => formatOfTemplate(p.template) == format);

/// One tick in [format] on [item], earned on [day].
ClearRef tick(ItemDef item, AttemptFormat format, int day) {
  final p = probeIn(item, format);
  return ClearRef(
      day: day, template: p.template, production: p.production, probeId: p.id);
}

/// w0 Mastered before the skill began, w1 Mastered after it, w2 waiting for its second check,
/// w3 Mastered then missed a check (it waits again), w4 Learning with one write tick, the odd id
/// with no state, and one grammar point in Learning with one write tick.
Map<String, MasteryState> mastery() {
  final w = words;
  return {
    w[0].id: MasteryState(
        itemId: w[0].id,
        status: MasteryStatus.mastered,
        leftLearningOn: 2,
        masteredOn: 5,
        checks: kChecksToMaster),
    w[1].id: MasteryState(
        itemId: w[1].id,
        status: MasteryStatus.mastered,
        leftLearningOn: 20,
        masteredOn: 40,
        checks: kChecksToMaster),
    w[2].id: MasteryState(
        itemId: w[2].id,
        status: MasteryStatus.waiting,
        leftLearningOn: 30,
        checks: 1),
    w[3].id: MasteryState(
        itemId: w[3].id,
        status: MasteryStatus.mastered,
        leftLearningOn: 12,
        masteredOn: 25,
        checks: 0),
    w[4].id: MasteryState(
        itemId: w[4].id,
        status: MasteryStatus.learning,
        credits: [tick(w[4], AttemptFormat.write, 50)]),
    pattern.id: MasteryState(
        itemId: pattern.id,
        status: MasteryStatus.learning,
        credits: [tick(pattern, AttemptFormat.write, 51)]),
  };
}

List<String> skillItems() => [
      for (final w in words) w.id,
      oddId,
      pattern.id,
    ];

Future<JpStoreMemory> storeWith(Map<String, MasteryState> states) async {
  final store = JpStoreMemory();
  for (final s in states.values) {
    await store.putMastery(s);
  }
  return store;
}

GoalSnapshot goals() =>
    GoalSnapshot(bigGoals: [bigGoal], smallGoals: [orderSkill(skillItems())]);

Future<void> pumpDetail(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump();
}

Finder section(String name) => find.byKey(ValueKey('skill-section-$name'));
Finder row(String id) => find.byKey(ValueKey('skill-item-$id'));

/// [matching] at or under [of]: a keyed text is its own match.
Finder inside(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching, matchRoot: true);

void main() {
  setUpAll(holdHttpRequests);

  group('the place of an item', () {
    test('a Mastered item that missed a check waits for a check', () {
      final s = mastery()[words[3].id]!;
      expect(skillItemPlaceOf(s), SkillItemState.waiting);
      // The gate still counts it as past Learning.
      expect(skillItemStateOf(s), isNot(SkillItemState.learning));
    });

    test('no state, New or Learning sits in Learning', () {
      expect(skillItemPlaceOf(null), SkillItemState.learning);
      expect(skillItemPlaceOf(const MasteryState.initial('x')),
          SkillItemState.learning);
    });

    test('already yours counts the items Mastered before the skill began', () {
      expect(alreadyYours(orderSkill(skillItems()), mastery()), 1);
    });
  });

  group('the skill detail screen', () {
    late JpStoreMemory store;

    Future<void> pumpPlain(WidgetTester tester) async {
      store = (await tester.runAsync(() => storeWith(mastery())))!;
      await pumpDetail(
          tester,
          MaterialApp(
              home: SkillDetailWidget(
                  skillId: 'order',
                  goals: FakeGoals(goals()),
                  store: store,
                  catalog: catalog)));
    }

    testWidgets('groups the items in three sections with counts',
        (tester) async {
      await pumpPlain(tester);
      final w = words;

      expect(inside(section('mastered'), find.text('$kSectionMastered · 2')),
          findsOneWidget);
      expect(inside(section('waiting'), find.text('$kSectionWaiting · 2')),
          findsOneWidget);
      expect(inside(section('learning'), find.text('$kSectionLearning · 2')),
          findsOneWidget);

      for (final id in [w[0].id, w[1].id]) {
        expect(inside(section('mastered'), row(id)), findsOneWidget);
        expect(inside(row(id), find.text(kMasteredLabel)), findsOneWidget);
      }
      for (final id in [w[2].id, w[3].id]) {
        expect(inside(section('waiting'), row(id)), findsOneWidget);
        expect(inside(row(id), find.text(kWaitingLabel)), findsOneWidget);
      }
      for (final id in [w[4].id, oddId]) {
        expect(inside(section('learning'), row(id)), findsOneWidget);
        expect(inside(row(id), find.text(kLearningLabel)), findsOneWidget);
      }
      expect(
          inside(row(w[0].id), find.text(itemHeading(w[0]))), findsOneWidget);
      expect(inside(row(oddId), find.text(oddId)), findsOneWidget);
    });

    testWidgets('counts the grown items and says what grown means',
        (tester) async {
      await pumpPlain(tester);
      // The two Mastered and the two waiting words, of all seven items.
      expect(find.text('4 of 7 grown'), findsOneWidget);
      expect(
          inside(find.byKey(const ValueKey('skill-grown-means')),
              find.text(kGrownMeansLine)),
          findsOneWidget);
    });

    testWidgets('puts the grammar points under Patterns', (tester) async {
      await pumpPlain(tester);
      expect(inside(section('patterns'), find.text('$kPatternsHeading · 1')),
          findsOneWidget);
      expect(inside(section('patterns'), row(pattern.id)), findsOneWidget);
      expect(inside(row(pattern.id), find.text(itemHeading(pattern))),
          findsOneWidget);
      for (final s in ['mastered', 'waiting', 'learning']) {
        expect(inside(section(s), row(pattern.id)), findsNothing);
      }
    });

    testWidgets('a Learning item shows its W/S/H/P tick dots, and no date',
        (tester) async {
      await pumpPlain(tester);
      final w4 = words[4];
      final dots = inside(row(w4.id), find.byType(FormatTickRow));
      expect(dots, findsOneWidget);
      final marks = tester.widget<FormatTickRow>(dots);
      expect(marks.ticks[AttemptFormat.write], 1);
      expect(marks.formats, w4.formats);
      expect(inside(row(w4.id), find.byType(FormatTickDots)), findsNWidgets(4));

      final p = inside(row(pattern.id), find.byType(FormatTickRow));
      expect(p, findsOneWidget);
      expect(tester.widget<FormatTickRow>(p).ticks[AttemptFormat.write], 1);

      // Items past Learning draw no tick dots.
      for (final id in [words[0].id, words[2].id]) {
        expect(inside(row(id), find.byType(FormatTickRow)), findsNothing);
      }
      // An item the catalog lacks has no formats to draw.
      expect(inside(row(oddId), find.byType(FormatTickRow)), findsNothing);

      expect(find.textContaining('Next review'), findsNothing);
      expect(find.textContaining('Seen clear'), findsNothing);
    });

    testWidgets('shows the key phrase, the milestone and N already yours',
        (tester) async {
      await pumpPlain(tester);
      expect(
          inside(find.byKey(const ValueKey('skill-key-phrase')),
              find.textContaining('コーヒーをください')),
          findsOneWidget);
      expect(
          inside(find.byKey(const ValueKey('skill-milestone')),
              find.text('Milestone: ${dayLabel(milestoneDay)}')),
          findsOneWidget);
      expect(
          inside(find.byKey(const ValueKey('skill-already-yours')),
              find.text('1 already yours')),
          findsOneWidget);
    });

    testWidgets('the back link opens the goal\'s tree', (tester) async {
      await pumpPlain(tester);
      final back = find.byKey(const ValueKey('skill-back-to-goal'));
      expect(inside(back, find.textContaining('Coffee with Takako-san.')),
          findsOneWidget);

      await tester.tap(back);
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byType(SkillDetailWidget), findsNothing);
      final tree = tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget));
      expect(tree.goalId, 'coffee');
    });

    testWidgets(
        'the back link goes to the goal\'s tree route when the skill is the only route',
        (tester) async {
      store = (await tester.runAsync(() => storeWith(mastery())))!;
      final opened = <String?>[];
      final router = GoRouter(initialLocation: '/skill', routes: [
        GoRoute(
            path: '/skill',
            builder: (_, __) => SkillDetailWidget(
                skillId: 'order',
                goals: FakeGoals(goals()),
                store: store,
                catalog: catalog)),
        GoRoute(
            name: GoalTreeWidget.routeName,
            path: GoalTreeWidget.routePath,
            builder: (_, s) {
              opened.add(s.uri.queryParameters['goal']);
              return const Text('the tree route');
            }),
      ]);
      addTearDown(router.dispose);
      await pumpDetail(tester, MaterialApp.router(routerConfig: router));

      await tester.tap(find.byKey(const ValueKey('skill-back-to-goal')));
      await tester.pumpAndSettle();

      expect(find.text('the tree route'), findsOneWidget);
      expect(opened.last, 'coffee');
    });
  });
}
