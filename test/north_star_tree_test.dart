// Tests for the Big tree (plan 2026-12-11 onboarding, Task 10, #394, End state 6; plan
// 2026-12-26 two trees and design gaps, Task 2.2, #639, End state 7): a big goal can support
// another, the big goal setup offers "This supports…" with the account's other goals and never
// a cycle, and the Goals tab draws the north star with its supporting goals as branches, a goal
// under a goal included. The Goals tab is the Big tree in every case, titled "Your goals" with
// "+ Add a goal or a skill": with no goal supporting another it draws every goal as a branch,
// and it never hands the tab to the main goal's tree. Tapping a branch opens that goal's tree.
//
// The goals are made up (D4).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/goals/big_goal_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart'
    show GoalSetupWidget;
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart';
import 'package:habit_craft/quiet_room/quiet_room_controls.dart'
    show QrSecondaryButton;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';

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
        String? supports,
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
      supportsGoalId: supports,
    );

SmallGoal small(String id, String bigId, {int? doneDay}) => SmallGoal(
      id: id,
      bigGoalId: bigId,
      canDo: 'I can $id.',
      itemIds: const [],
      startDay: 1,
      endDay: 40,
      milestoneDay: 38,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// The north star "A year in Japan". "Read the Little Prince" and "Pass N4" support it, and
/// "Kanji from zero" supports the reading goal. "A trip" stands alone.
GoalSnapshot starGoals() => GoalSnapshot(bigGoals: [
      big('trip', due: 50, endState: 'A trip.'),
      big('life', due: 900, endState: 'A year in Japan.'),
      big('read',
          due: 400, supports: 'life', endState: 'Read the Little Prince.'),
      big('n4', due: 300, supports: 'life', endState: 'Pass N4.'),
      big('kanji', due: 200, supports: 'read', endState: 'Kanji from zero.'),
    ], smallGoals: [
      small('page-one', 'read', doneDay: 30),
      small('chapter', 'read'),
      small('radicals', 'kanji'),
    ]);

/// The same goals with no link between them.
GoalSnapshot plainGoals() => GoalSnapshot(bigGoals: [
      big('trip', due: 50, endState: 'A trip.'),
      big('life', due: 900, endState: 'A year in Japan.'),
    ]);

/// A made-up course with no items: the trees here hold no items.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': <Map<String, dynamic>>[],
});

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
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pumpAndSettle();
}

QuietRoomTab? navCurrent(WidgetTester tester) =>
    tester.widget<QuietRoomNavBar>(find.byType(QuietRoomNavBar).last).current;

NorthStarTreeWidget screenOf(GoalSnapshot goals) => NorthStarTreeWidget(
    goals: FakeGoals(goals), store: JpStoreMemory(), catalog: catalog);

void main() {
  setUpAll(holdHttpRequests);

  group('the north star tree, pure', () {
    test('with no goal supporting another there is no north star', () {
      expect(northStarsOf(plainGoals()), isEmpty);
      expect(northStarsOf(GoalSnapshot.empty), isEmpty);
    });

    test('the north star holds its supporting goals, a goal under a goal too',
        () {
      final stars = northStarsOf(starGoals());
      expect(stars, hasLength(1));
      final star = stars.single;
      expect(star.goal.id, 'life');
      // Supporting goals due first.
      expect([for (final b in star.supporters) b.goal.id], ['n4', 'read']);
      final read = star.supporters[1];
      expect([for (final b in read.supporters) b.goal.id], ['kanji']);
      expect(read.supporters.single.supporters, isEmpty);
      // A goal on no chain is not on the tree.
      expect(star.all.map((n) => n.goal.id), isNot(contains('trip')));
    });

    test('each node counts its skills done', () {
      final read = northStarsOf(starGoals()).single.supporters[1];
      expect(read.skills, 2);
      expect(read.done, 1);
      expect(skillsDoneLine(read), '1 of 2 skills done');
    });

    test('a link to a goal not on the account, or to itself, makes no star',
        () {
      final goals = GoalSnapshot(bigGoals: [
        big('lost', supports: 'gone'),
        big('self', supports: 'self'),
      ]);
      expect(northStarsOf(goals), isEmpty);
    });

    test('a cycle a broken save left draws each goal once and never loops', () {
      final goals = GoalSnapshot(bigGoals: [
        big('a', due: 10, supports: 'b'),
        big('b', due: 20, supports: 'a'),
        big('c', due: 30, supports: 'b'),
      ]);
      final stars = northStarsOf(goals);
      expect(stars, isNotEmpty);
      final ids = [
        for (final s in stars)
          for (final n in s.all) n.goal.id
      ];
      expect(ids..sort(), ['a', 'b', 'c']);
    });

    test('the goals on no chain are loose: active first, then due first', () {
      final goals = GoalSnapshot(bigGoals: [
        ...starGoals().bigGoals,
        big('rest', due: 10, status: GoalStatus.paused),
        big('soon', due: 20),
      ], smallGoals: [
        small('pack', 'trip', doneDay: 3),
        small('book', 'trip'),
      ]);
      final loose = looseGoalsOf(goals, northStarsOf(goals));
      expect([for (final n in loose) n.goal.id], ['soon', 'trip', 'rest']);
      expect(loose[1].supporters, isEmpty);
      expect(skillsDoneLine(loose[1]), '1 of 2 skills done');
      // With no link every goal is loose.
      expect([for (final n in looseGoalsOf(plainGoals(), const [])) n.goal.id],
          ['trip', 'life']);
    });

    test('two north stars draw the active one due first, first', () {
      final goals = GoalSnapshot(bigGoals: [
        big('late', due: 900),
        big('soon', due: 500),
        big('paused', due: 100, status: GoalStatus.paused),
        big('x', supports: 'late'),
        big('y', supports: 'soon'),
        big('z', supports: 'paused'),
      ]);
      expect([for (final s in northStarsOf(goals)) s.goal.id],
          ['soon', 'late', 'paused']);
    });
  });

  group('the Goals tab', () {
    testWidgets(
        'draws the north star with its supporting goals as branches, a goal '
        'under a goal included', (tester) async {
      await pumpScreen(tester, screenOf(starGoals()));

      expect(find.byType(GoalTreeWidget), findsNothing);
      final star = find.byKey(const ValueKey('north-star-life'));
      expect(star, findsOneWidget);
      expect(find.descendant(of: star, matching: find.text('A year in Japan.')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('north-trunk')), findsOneWidget);
      for (final (id, title) in [
        ('n4', 'Pass N4.'),
        ('read', 'Read the Little Prince.'),
        ('kanji', 'Kanji from zero.'),
      ]) {
        final branch = find.byKey(ValueKey('north-branch-$id'));
        expect(branch, findsOneWidget, reason: id);
        expect(find.descendant(of: branch, matching: find.text(title)),
            findsOneWidget,
            reason: id);
      }
      // The kanji goal hangs under the reading goal, not under the north star.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('north-supporters-read')),
              matching: find.byKey(const ValueKey('north-branch-kanji'))),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('north-branch-read')),
              matching: find.text('1 of 2 skills done')),
          findsOneWidget);
      // The trip is on no chain: it hangs from the loose trunk, not under the north star.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('north-supporters-life')),
              matching: find.byKey(const ValueKey('north-branch-trip'))),
          findsNothing);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('north-loose')),
              matching: find.byKey(const ValueKey('north-branch-trip'))),
          findsOneWidget);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('north-add')), findsOneWidget);
      expect(navCurrent(tester), QuietRoomTab.goals);
    });

    // #639: the Big tree in every case, so no hand-off to the main goal's tree.
    for (final (name, goals) in [
      ('with no goal supporting another', plainGoals()),
      ('with a north star', starGoals()),
      ('with no goal', GoalSnapshot.empty),
    ]) {
      testWidgets(
          '$name, shows the Big tree titled "Your goals" with '
          '"+ Add a goal or a skill"', (tester) async {
        await pumpScreen(tester, screenOf(goals));

        expect(find.byType(GoalTreeWidget), findsNothing);
        expect(find.text(kNorthStarTitle), findsOneWidget);
        final add = find.byKey(const ValueKey('north-add'));
        expect(tester.widget(add), isA<QrSecondaryButton>());
        expect(
            find.descendant(of: add, matching: find.text(kAddGoalOrSkillLine)),
            findsOneWidget);
        expect(navCurrent(tester), QuietRoomTab.goals);
        // Every goal is on the Big tree: a north star or a branch.
        for (final g in goals.bigGoals) {
          final on = find
                  .byKey(ValueKey('north-star-${g.id}'))
                  .evaluate()
                  .length +
              find.byKey(ValueKey('north-branch-${g.id}')).evaluate().length;
          expect(on, 1, reason: g.id);
        }
      });
    }

    testWidgets('with no goal supporting another, every goal is a branch',
        (tester) async {
      await pumpScreen(tester, screenOf(plainGoals()));
      expect(find.byKey(const ValueKey('north-trunk')), findsNothing);
      for (final (id, title) in [
        ('trip', 'A trip.'),
        ('life', 'A year in Japan.')
      ]) {
        final branch = find.byKey(ValueKey('north-branch-$id'));
        expect(find.descendant(of: branch, matching: find.text(title)),
            findsOneWidget,
            reason: id);
      }
      await tapThrough(tester, find.byKey(const ValueKey('north-branch-life')));
      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          'life');
    });

    testWidgets(
        'with no goal, says so, and the add action opens the big goal setup',
        (tester) async {
      await pumpScreen(tester, screenOf(GoalSnapshot.empty));
      expect(find.byKey(const ValueKey('north-no-goal')), findsOneWidget);
      await tapThrough(tester, find.byKey(const ValueKey('north-add')));
      expect(find.byType(BigGoalWidget), findsOneWidget);
    });

    testWidgets(
        'with an active goal, the add action offers a new goal or a skill for '
        'the main goal', (tester) async {
      await pumpScreen(tester, screenOf(plainGoals()));
      await tapThrough(tester, find.byKey(const ValueKey('north-add')));
      expect(find.text(kAddAGoalLine), findsOneWidget);
      expect(find.text(kAddASkillLine), findsOneWidget);
      await tapThrough(tester, find.byKey(const ValueKey('north-add-skill')));
      final setup =
          tester.widget<GoalSetupWidget>(find.byType(GoalSetupWidget));
      // The main goal: the active goal due first.
      expect(setup.bigGoalId, 'trip');
    });

    testWidgets('the add action\'s goal choice opens the big goal setup',
        (tester) async {
      await pumpScreen(tester, screenOf(plainGoals()));
      await tapThrough(tester, find.byKey(const ValueKey('north-add')));
      await tapThrough(tester, find.byKey(const ValueKey('north-add-goal')));
      expect(find.byType(BigGoalWidget), findsOneWidget);
      expect(tester.widget<BigGoalWidget>(find.byType(BigGoalWidget)).goalId,
          isNull);
    });

    test('the title is "Your goals", and "Your north star" is gone from lib/',
        () {
      expect(kNorthStarTitle, 'Your goals');
      expect(kAddGoalOrSkillLine, '+ Add a goal or a skill');
      final hits = [
        for (final f in Directory('lib').listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              f.readAsStringSync().contains('Your north star'))
            f.path
      ];
      expect(hits, isEmpty);
    });

    testWidgets('tapping a branch opens that goal\'s tree', (tester) async {
      await pumpScreen(tester, screenOf(starGoals()));

      await tapThrough(
          tester, find.byKey(const ValueKey('north-branch-kanji')));

      final tree = tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget));
      expect(tree.goalId, 'kanji');
      expect(find.text('Kanji from zero.'), findsOneWidget);
      expect(
          find.byKey(const ValueKey('tree-branch-radicals')), findsOneWidget);
    });

    testWidgets('tapping the north star opens its own tree', (tester) async {
      await pumpScreen(tester, screenOf(starGoals()));

      await tapThrough(tester, find.byKey(const ValueKey('north-star-life')));

      expect(tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId,
          'life');
    });
  });

  group('big goal setup: "This supports…"', () {
    final now = DateTime(2026, 12, 4, 12);
    final today = localDay(now);

    BigGoalWidget setup(List<BigGoal> saved, GoalSnapshot goals) =>
        BigGoalWidget(
          goals: FakeGoals(goals),
          clock: FixedClock(now),
          newId: () => 'new-big',
          save: (g) async => saved.add(g),
        );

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

    Future<void> fill(WidgetTester tester) async {
      await tap(tester, find.byKey(const ValueKey('big-free')));
      await type(tester, 'big-end-state', 'Kanji from zero.');
      await type(tester, 'big-why', 'I want to read signs.');
      await type(tester, 'big-if', 'I am too tired after work');
      await type(tester, 'big-then', 'do one card before dinner');
      await tap(tester, find.byKey(const ValueKey('big-due-26')));
    }

    testWidgets(
        'offers each of the account\'s other goals, and saves the one '
        'picked', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved, starGoals()));
      await fill(tester);

      expect(find.text(kSupportsHeading), findsOneWidget);
      for (final id in ['trip', 'life', 'read', 'n4', 'kanji']) {
        expect(find.byKey(ValueKey('big-supports-$id')), findsOneWidget,
            reason: id);
      }
      expect(find.byKey(const ValueKey('big-supports-none')), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('big-supports-read')));
      await tap(tester, find.byKey(const ValueKey('big-save')));

      expect(saved.single.supportsGoalId, 'read');
      expect(saved.single.dueDay, today + 26 * 7);
    });

    testWidgets('a goal that supports none saves no link', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved, starGoals()));
      await fill(tester);
      await tap(tester, find.byKey(const ValueKey('big-supports-read')));
      await tap(tester, find.byKey(const ValueKey('big-supports-none')));
      await tap(tester, find.byKey(const ValueKey('big-save')));

      expect(saved.single.supportsGoalId, isNull);
      expect(saved.single.toMap().containsKey('supportsGoalId'), isFalse);
    });

    testWidgets('with no other goal, offers no link', (tester) async {
      final saved = <BigGoal>[];
      await pumpScreen(tester, setup(saved, GoalSnapshot.empty));
      await fill(tester);

      expect(find.text(kSupportsHeading), findsNothing);
      expect(find.byKey(const ValueKey('big-supports-none')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('big-save')));
      expect(saved.single.supportsGoalId, isNull);
    });
  });
}
