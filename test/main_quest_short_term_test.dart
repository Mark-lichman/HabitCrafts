// Tests for Today's MAIN QUEST card and the Goals tab on a short-term goal's tree (plan
// 2026-12-11 onboarding, Task 23, #430; operator rulings 1 and 2A, 2026-12-13).
//
// Ruling 1: the card shows the short-term goal in progress ([shortTermGoalOf]), never the north
// star it supports, and a tap opens that goal's own tree. Ruling 2A, widened by plan
// 2026-12-26 Task 2.2 (#639): on a goal's own tree the Goals tab is never current, and it takes
// a tap and opens the Big tree (NorthStarTreeWidget, titled kNorthStarTitle), with a north star
// or without one.
//
// The router builds the goal tree route as nav.dart does: no goal named is the Goals tab page
// (NorthStarTreeWidget), a named goal is that goal's tree. The goals and items are made up (D4).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/home_page/home_page_widget.dart'
    show HomePageWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget, kNorthStarTitle;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

const String starName = 'Talk with Takako-san for an hour.';
const String shortName = 'Order coffee in Japanese.';

/// A goal source that hands back one fixed snapshot.
class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

BigGoal goal(String id, String endState, {required int due}) => BigGoal(
      id: id,
      why: 'Why $id.',
      endState: endState,
      startDay: day0 - 30,
      dueDay: due,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
    );

SmallGoal skill(String id, String bigId, String canDo, {int? doneDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: bigId,
      canDo: canDo,
      itemIds: [catalog.ofKind(ItemKind.word)[0].id],
      startDay: day0 - 30,
      endDay: day0 + 30,
      milestoneDay: day0 + 28,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// The north star, due on [starDue] (first, by default), and the short-term goal that supports
/// it, due on day0 + 90. The north star has three skills, one done; the short-term goal has
/// two, none done.
GoalSnapshot withNorthStar({int starDue = day0 + 50}) =>
    GoalSnapshot(bigGoals: [
      goal('star', starName, due: starDue),
      goal('coffee', shortName, due: day0 + 90)
          .copyWith(supportsGoalId: 'star'),
    ], smallGoals: [
      skill('a', 'star', 'I can greet.', doneDay: day0 - 1),
      skill('b', 'star', 'I can chat.'),
      skill('c', 'star', 'I can joke.'),
      skill('order', 'coffee', 'I can order.'),
      skill('pay', 'coffee', 'I can pay.'),
    ]);

/// The short-term goal alone: no goal supports another.
GoalSnapshot alone() => GoalSnapshot(bigGoals: [
      goal('coffee', shortName, due: day0 + 90),
    ], smallGoals: [
      skill('order', 'coffee', 'I can order.'),
      skill('pay', 'coffee', 'I can pay.'),
    ]);

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tapThrough(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await settle(tester);
  await tester.pumpAndSettle();
}

/// Today and the goal tree route under one router, opened on Today.
Future<GoRouter> pumpToday(WidgetTester tester, GoalSnapshot goals) async {
  final store = JpStoreMemory();
  final source = _FixedGoals(goals);
  final router = GoRouter(
    initialLocation: HomePageWidget.routePath,
    routes: [
      GoRoute(
        name: HomePageWidget.routeName,
        path: HomePageWidget.routePath,
        builder: (_, __) => QuietRoomTodayWidget(
          store: store,
          catalog: catalog,
          clock: FixedClock(dayStart(day0).add(const Duration(hours: 10))),
          goals: source,
        ),
      ),
      GoRoute(
        name: GoalTreeWidget.routeName,
        path: GoalTreeWidget.routePath,
        builder: (_, state) {
          final id = state.uri.queryParameters['goal'];
          return id == null || id.isEmpty
              ? NorthStarTreeWidget(
                  goals: source, store: store, catalog: catalog)
              : GoalTreeWidget(
                  goalId: id, goals: source, store: store, catalog: catalog);
        },
      ),
      for (final tab in [
        QuietRoomTab.library,
        QuietRoomTab.progress,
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
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  return router;
}

QuietRoomTab? navCurrent(WidgetTester tester) =>
    tester.widget<QuietRoomNavBar>(find.byType(QuietRoomNavBar)).current;

Uri location(GoRouter router) => router.routerDelegate.currentConfiguration.uri;

/// The goal id of the one goal tree on screen.
String? treeGoalId(WidgetTester tester) =>
    tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget)).goalId;

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'the card shows the short-term goal, not the north star due first, and its '
      'tap opens that goal\'s own tree', (tester) async {
    final router = await pumpToday(tester, withNorthStar());

    final card = find.byKey(const ValueKey('quest-card'));
    expect(find.descendant(of: card, matching: find.text(shortName)),
        findsOneWidget);
    expect(
        find.descendant(of: card, matching: find.text(starName)), findsNothing);
    expect(find.descendant(of: card, matching: find.text('0 of 2 skills done')),
        findsOneWidget);

    await tapThrough(tester, card);

    // A push sits over Today, so the router's own location stays Today's.
    expect(router.routerDelegate.currentConfiguration.matches,
        hasLength(greaterThan(1)));
    expect(find.byType(NorthStarTreeWidget), findsNothing);
    expect(treeGoalId(tester), 'coffee');
    expect(find.text(shortName), findsOneWidget);
    expect(find.text('0 of 2 skills done'), findsOneWidget);
  });

  // The north star due first, and due last: due last, the short-term goal is also the main goal
  // ([mainGoalOf]), and ruling 2A still leaves its tree off the Goals tab.
  for (final (starDue, order) in [
    (day0 + 50, 'due first'),
    (day0 + 150, 'due last'),
  ]) {
    testWidgets(
        'with a north star $order, the Goals tab on the short-term goal\'s tree '
        'takes a tap and opens the north star tree', (tester) async {
      final router = await pumpToday(tester, withNorthStar(starDue: starDue));
      await tapThrough(tester, find.byKey(const ValueKey('quest-card')));
      expect(treeGoalId(tester), 'coffee');
      expect(navCurrent(tester), isNull);

      await tapThrough(tester, find.byKey(const ValueKey('nav-goals')));

      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(location(router).queryParameters, isEmpty);
      expect(navCurrent(tester), QuietRoomTab.goals);
    });
  }

  // Plan 2026-12-26, Task 2.2 (#639): the Goals tab is the Big tree in every case, so with no
  // north star too the short-term goal's tree takes a Goals tap and opens the Big tree.
  testWidgets(
      'with no north star, the Goals tab on the short-term goal\'s tree takes '
      'a tap and opens the Big tree', (tester) async {
    final router = await pumpToday(tester, alone());
    final card = find.byKey(const ValueKey('quest-card'));
    expect(find.descendant(of: card, matching: find.text(shortName)),
        findsOneWidget);
    await tapThrough(tester, card);

    expect(treeGoalId(tester), 'coffee');
    expect(navCurrent(tester), isNull);
    await tapThrough(tester, find.byKey(const ValueKey('nav-goals')));

    expect(find.byType(NorthStarTreeWidget), findsOneWidget);
    expect(find.byType(GoalTreeWidget), findsNothing);
    expect(find.text(kNorthStarTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('north-branch-coffee')), findsOneWidget);
    expect(location(router).queryParameters, isEmpty);
    expect(navCurrent(tester), QuietRoomTab.goals);
  });
}
