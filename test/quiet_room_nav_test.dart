// Tests for the shared Quiet Room nav bar and the main quest card on Today (plan 2026-12-06
// design update, Task 1; End states 1 and 2).
//
// One router holds Today, the Goals tab (the Big tree with no goal named, a goal's Little tree
// with one, as nav.dart builds it), the quest log (All goals) and the Library, each built
// on a memory store, the test course and a fixed goal source, so a tap on a tab lands on the
// real screen. The You page (Task 2) and the big goal setup are stubs that say they opened.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/home_page/home_page_widget.dart'
    show HomePageWidget;
import 'package:habit_craft/components/pages/library_page/library_page_widget.dart'
    show LibraryPageWidget;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart'
    show MasteryDebugWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/all_goals_widget.dart';
import 'package:habit_craft/quiet_room/goals/big_goal_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget, kAddGoalOrSkillLine, kNorthStarTitle;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// A goal source that hands back one fixed snapshot.
class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

const String goalName = 'Coffee with Takako-san.';

SmallGoal skill(String id, String canDo, List<String> items, {int? doneDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'coffee',
      canDo: canDo,
      itemIds: items,
      startDay: day0 - 30,
      endDay: day0 + 30,
      milestoneDay: day0 + 28,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// The coffee goal: Greetings done, Food talk ready (its one word waits for a check), and
/// Directions growing (its one word still in Learning).
GoalSnapshot coffee() {
  final words = catalog.ofKind(ItemKind.word);
  return GoalSnapshot(bigGoals: const [
    BigGoal(
      id: 'coffee',
      why: 'To talk.',
      endState: goalName,
      startDay: day0 - 30,
      dueDay: day0 + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
    ),
  ], smallGoals: [
    skill('greet', 'Greetings', [words[0].id], doneDay: day0 - 1),
    skill('food', 'Food talk', [words[1].id]),
    skill('ways', 'Directions', [words[2].id]),
  ]);
}

Future<JpStoreMemory> coffeeStore() async {
  final words = catalog.ofKind(ItemKind.word);
  final store = JpStoreMemory();
  await store.putMastery(
      MasteryState(itemId: words[1].id, status: MasteryStatus.waiting));
  await store.putMastery(
      MasteryState(itemId: words[2].id, status: MasteryStatus.learning));
  return store;
}

/// Lets the stores' futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// The app's tab screens under one router, opened on Today. [opened] collects each stub
/// route's name as it builds.
class TabApp {
  TabApp(this.router, this.opened);

  final GoRouter router;
  final List<String> opened;

  /// How many pages the router's navigator holds.
  int get depth => router.routerDelegate.currentConfiguration.matches.length;
}

Future<TabApp> pumpTabs(WidgetTester tester,
    {required GoalSnapshot goals, JpStoreMemory? store}) async {
  final s = store ?? JpStoreMemory();
  final source = _FixedGoals(goals);
  final opened = <String>[];
  GoRoute stub(String name, String path) => GoRoute(
        name: name,
        path: path,
        builder: (_, __) {
          opened.add(name);
          return Scaffold(body: Text('opened $name'));
        },
      );
  final router = GoRouter(
    initialLocation: HomePageWidget.routePath,
    routes: [
      GoRoute(
        name: HomePageWidget.routeName,
        path: HomePageWidget.routePath,
        builder: (_, __) => QuietRoomTodayWidget(
          store: s,
          catalog: catalog,
          clock: FixedClock(dayStart(day0).add(const Duration(hours: 10))),
          goals: source,
        ),
      ),
      // Built as nav.dart builds it: no goal named is the Goals tab page, the Big tree, and a
      // named goal is that goal's Little tree (plan 2026-12-26, Task 2.2, #639).
      GoRoute(
        name: GoalTreeWidget.routeName,
        path: GoalTreeWidget.routePath,
        builder: (_, state) {
          final goal = state.uri.queryParameters['goal'];
          return goal == null || goal.isEmpty
              ? NorthStarTreeWidget(goals: source, store: s, catalog: catalog)
              : GoalTreeWidget(
                  goalId: goal,
                  goals: source,
                  store: s,
                  catalog: catalog,
                );
        },
      ),
      GoRoute(
        name: AllGoalsWidget.routeName,
        path: AllGoalsWidget.routePath,
        builder: (_, __) =>
            AllGoalsWidget(goals: source, store: s, catalog: catalog),
      ),
      GoRoute(
        name: LibraryPageWidget.routeName,
        path: LibraryPageWidget.routePath,
        builder: (_, __) => QuietRoomLibraryWidget(
          articles: Stream<List<ArticlesRecord>>.value(const []),
        ),
      ),
      stub(kQuietRoomYouRoute, '/quietRoomYou'),
      stub(BigGoalWidget.routeName, BigGoalWidget.routePath),
      stub(MasteryDebugWidget.routeName, MasteryDebugWidget.routePath),
    ],
  );
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  return TabApp(router, opened);
}

Finder get navBar => find.byType(QuietRoomNavBar);

QuietRoomTab? currentTab(WidgetTester tester) =>
    tester.widget<QuietRoomNavBar>(navBar).current;

Future<void> tapTab(WidgetTester tester, QuietRoomTab tab) async {
  await tester.tap(find.byKey(ValueKey('nav-${tab.name}')));
  await tester.pump();
  await settle(tester);
  await tester.pumpAndSettle();
}

/// Taps the control keyed [key], which opens a screen with Navigator.push.
Future<void> openPushed(WidgetTester tester, String key) async {
  final control = find.byKey(ValueKey(key));
  await tester.ensureVisible(control);
  await tester.tap(control);
  await tester.pump();
  await settle(tester);
  await tester.pumpAndSettle();
}

/// The router's navigator, read from the router's own key and not from the nav bar's code.
NavigatorState rootNavigator(TabApp app) =>
    app.router.routerDelegate.navigatorKey.currentState!;

/// The path the router holds.
String location(TabApp app) =>
    app.router.routerDelegate.currentConfiguration.uri.path;

/// The coffee goal, paused: no goal is active, so it hangs on the Big tree as a paused branch.
GoalSnapshot pausedCoffee() => GoalSnapshot(bigGoals: [
      coffee().bigGoals.single.copyWith(status: GoalStatus.paused),
    ], smallGoals: coffee().smallGoals);

void main() {
  setUpAll(holdHttpRequests);

  test('each tab goes to the route the plan names', () {
    expect(QuietRoomTab.values.map((t) => t.label),
        ['Today', 'Goals', 'Library', 'Progress', 'You']);
    expect(QuietRoomTab.today.routeName, HomePageWidget.routeName);
    expect(QuietRoomTab.goals.routeName, GoalTreeWidget.routeName);
    // nav.dart serves the Quiet Room Library at `libraryPage`.
    expect(QuietRoomTab.library.routeName, LibraryPageWidget.routeName);
    expect(QuietRoomTab.progress.routeName, AllGoalsWidget.routeName);
    expect(QuietRoomTab.you.routeName, 'quietRoomYou');
  });

  // Plan 2026-12-26 Task 1.2 (#642), End state 9: a tree icon replaces the flag on Goals.
  test(
      'the Goals tab uses the tree icon, and no file under lib/ uses the old flag',
      () {
    expect(QuietRoomTab.goals.icon, Icons.park_outlined);
    final flagUsers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('Icons.flag_outlined'))
        .map((f) => f.path)
        .toList();
    expect(flagUsers, isEmpty);
  });

  testWidgets('the nav bar draws the tree icon in the Goals tab',
      (tester) async {
    await pumpTabs(tester, goals: coffee(), store: await coffeeStore());

    final goalsTab = find.byKey(const ValueKey('nav-goals'));
    expect(
        find.descendant(
            of: goalsTab, matching: find.byIcon(Icons.park_outlined)),
        findsOneWidget);
    expect(find.byIcon(Icons.flag_outlined), findsNothing);
  });

  group('Today', () {
    testWidgets(
        'shows the shared nav bar with five tabs, Today current, and no habit card, '
        '"Add a habit" or 14-day dots', (tester) async {
      await pumpTabs(tester, goals: coffee(), store: await coffeeStore());

      expect(navBar, findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.today);
      for (final tab in QuietRoomTab.values) {
        expect(find.descendant(of: navBar, matching: find.text(tab.label)),
            findsOneWidget);
      }
      expect(find.text('Add a habit'), findsNothing);
      expect(find.text('Add your first habit'), findsNothing);
      expect(find.textContaining('days kept'), findsNothing);
      expect(find.text('Your habits did not load.'), findsNothing);
      expect(find.textContaining('left today'), findsNothing);
      // The Daily practice card stays. The quiet links are gone (plan
      // 2026-12-19-navigation-and-journeys, Task 9, PIN-5): only Progress opens the Study record.
      expect(find.byType(DailyPracticeCard), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Study record'), findsNothing);
      expect(find.text('Study record'), findsNothing);
    });

    testWidgets(
        'shows the main quest card: the goal, its skills done and the ready skill',
        (tester) async {
      await pumpTabs(tester, goals: coffee(), store: await coffeeStore());

      final card = find.byKey(const ValueKey('quest-card'));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(goalName)),
          findsOneWidget);
      expect(
          find.descendant(of: card, matching: find.text('1 of 3 skills done')),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Ready: Food talk')),
          findsOneWidget);
      expect(find.text('Set your first goal'), findsNothing);
      // The card sits above the Daily practice card.
      expect(tester.getRect(card).bottom,
          lessThan(tester.getRect(find.byType(DailyPracticeCard)).top));
    });

    testWidgets('with no skill ready the card names none', (tester) async {
      await pumpTabs(tester, goals: coffee());
      final card = find.byKey(const ValueKey('quest-card'));
      expect(find.descendant(of: card, matching: find.text(goalName)),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('Ready:')),
          findsNothing);
    });

    testWidgets('a tap on the quest card opens the main goal tree',
        (tester) async {
      await pumpTabs(tester, goals: coffee(), store: await coffeeStore());
      await tester.tap(find.byKey(const ValueKey('quest-card')));
      await tester.pump();
      await settle(tester);
      await tester.pumpAndSettle();

      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-crown')), findsOneWidget);
      expect(find.text('1 of 3 skills done'), findsWidgets);
    });

    testWidgets(
        'with no big goal the card reads "Set your first goal" and opens the big goal '
        'setup', (tester) async {
      final app = await pumpTabs(tester, goals: GoalSnapshot.empty);

      final card = find.byKey(const ValueKey('quest-card'));
      expect(
          find.descendant(of: card, matching: find.text('Set your first goal')),
          findsOneWidget);
      await tester.tap(card);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(app.opened, [BigGoalWidget.routeName]);
    });
  });

  testWidgets(
      'with goals but none active, Today and the Goals tab say so and lead to All goals',
      (tester) async {
    final paused = GoalSnapshot(bigGoals: [
      coffee().bigGoals.single.copyWith(status: GoalStatus.paused),
    ], smallGoals: coffee().smallGoals);
    await pumpTabs(tester, goals: paused);

    final card = find.byKey(const ValueKey('quest-card'));
    expect(find.descendant(of: card, matching: find.text('No goal is active')),
        findsOneWidget);
    expect(find.text(kSetFirstGoalLine), findsNothing);

    // The Goals tab is the Big tree: the paused goal hangs there, with "See all goals".
    await tapTab(tester, QuietRoomTab.goals);
    expect(find.byKey(const ValueKey('north-branch-coffee')), findsOneWidget);
    expect(find.text(kSetFirstGoalLine), findsNothing);
    await tester.tap(find.byKey(const ValueKey('north-all-goals')));
    await tester.pump();
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byType(AllGoalsWidget), findsOneWidget);
    expect(find.text(goalName), findsOneWidget);
  });

  group('the tabs', () {
    // Plan 2026-12-26, Task 2.2 (#639): the Goals tab is the Big tree in every case.
    testWidgets(
        'Goals opens the Big tree, under the same nav bar, and a goal '
        'there opens its Little tree', (tester) async {
      await pumpTabs(tester, goals: coffee(), store: await coffeeStore());
      await tapTab(tester, QuietRoomTab.goals);

      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(find.text(goalName), findsOneWidget);
      expect(navBar, findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.goals);

      await openPushed(tester, 'north-branch-coffee');
      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-branch-food')), findsOneWidget);
    });

    testWidgets(
        'with no big goal the Goals tab shows "+ Add a goal or a skill", which '
        'opens the big goal setup', (tester) async {
      await pumpTabs(tester, goals: GoalSnapshot.empty);
      await tapTab(tester, QuietRoomTab.goals);

      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.text(kNoGoalLine), findsOneWidget);
      final cta = find.byKey(const ValueKey('north-add'));
      expect(find.descendant(of: cta, matching: find.text(kAddGoalOrSkillLine)),
          findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.goals);

      await tester.tap(cta);
      await tester.pump();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(BigGoalWidget), findsOneWidget);
    });

    testWidgets('Progress opens the quest log, with a Study record link',
        (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.progress);

      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(navBar, findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.progress);

      final link = find.byKey(const ValueKey('goals-study-record'));
      expect(find.descendant(of: link, matching: find.text('Study record')),
          findsOneWidget);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(app.opened, [MasteryDebugWidget.routeName]);
    });

    testWidgets('Library opens the Quiet Room Library, under the same nav bar',
        (tester) async {
      await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.library);

      expect(find.byType(QuietRoomLibraryWidget), findsOneWidget);
      expect(navBar, findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.library);
    });

    testWidgets('You goes to the You page', (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.you);
      expect(app.opened, [kQuietRoomYouRoute]);
    });

    testWidgets('switching tabs never grows the back stack', (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      expect(app.depth, 1);
      for (final tab in [
        QuietRoomTab.goals,
        QuietRoomTab.progress,
        QuietRoomTab.library,
        QuietRoomTab.goals,
        QuietRoomTab.today,
      ]) {
        await tapTab(tester, tab);
        expect(app.depth, 1, reason: tab.name);
        expect(app.router.canPop(), isFalse, reason: tab.name);
        expect(currentTab(tester), tab);
      }
    });

    testWidgets('the current tab does nothing when tapped', (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.today);
      expect(app.depth, 1);
      expect(find.byType(QuietRoomTodayWidget), findsOneWidget);
    });
  });

  // A goal's tree opened from All goals, and All goals opened from the tree, are routes that
  // Navigator.push put over the router's page. The router's location does not change.
  group('a tab tapped on a screen opened by Navigator.push', () {
    testWidgets(
        'Progress on a goal opened from All goals closes the tree and shows All goals',
        (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.progress);
      await openPushed(tester, 'goal-row-coffee');
      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(location(app), AllGoalsWidget.routePath);
      expect(rootNavigator(app).canPop(), isTrue);

      await tapTab(tester, QuietRoomTab.progress);

      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.progress);
      expect(location(app), AllGoalsWidget.routePath);
      expect(rootNavigator(app).canPop(), isFalse);
    });

    testWidgets(
        'Goals on All goals opened from the Big tree closes All goals and shows '
        'the Big tree', (tester) async {
      final app = await pumpTabs(tester, goals: pausedCoffee());
      await tapTab(tester, QuietRoomTab.goals);
      await openPushed(tester, 'north-all-goals');
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(location(app), GoalTreeWidget.routePath);
      expect(rootNavigator(app).canPop(), isTrue);

      await tapTab(tester, QuietRoomTab.goals);

      expect(find.byType(AllGoalsWidget), findsNothing);
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.text(kNorthStarTitle), findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.goals);
      expect(location(app), GoalTreeWidget.routePath);
      expect(rootNavigator(app).canPop(), isFalse);
    });

    testWidgets(
        'a tab for another route leaves the pushed screen and opens that route',
        (tester) async {
      final app = await pumpTabs(tester, goals: coffee());
      await tapTab(tester, QuietRoomTab.progress);
      await openPushed(tester, 'goal-row-coffee');
      expect(find.byType(GoalTreeWidget), findsOneWidget);

      await tapTab(tester, QuietRoomTab.today);

      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.byType(AllGoalsWidget), findsNothing);
      expect(find.byType(QuietRoomTodayWidget), findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.today);
      expect(location(app), HomePageWidget.routePath);
      expect(app.depth, 1);
      expect(rootNavigator(app).canPop(), isFalse);
    });

    testWidgets(
        'with pushed screens stacked, a tab closes each of them, not only the top one',
        (tester) async {
      final app = await pumpTabs(tester, goals: pausedCoffee());
      await tapTab(tester, QuietRoomTab.goals);
      await openPushed(tester, 'north-all-goals');
      await openPushed(tester, 'goal-row-coffee');
      // The paused goal's tree, over All goals, over the Big tree page.
      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(find.text(goalName), findsOneWidget);
      expect(find.byType(AllGoalsWidget), findsNothing);
      expect(location(app), GoalTreeWidget.routePath);

      await tapTab(tester, QuietRoomTab.progress);

      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.byType(AllGoalsWidget), findsOneWidget);
      expect(currentTab(tester), QuietRoomTab.progress);
      expect(location(app), AllGoalsWidget.routePath);
      expect(app.depth, 1);
      expect(rootNavigator(app).canPop(), isFalse);
    });

    testWidgets(
        'goToQuietRoomTab closes each pushed screen over the location it goes to',
        (tester) async {
      final app = await pumpTabs(tester, goals: pausedCoffee());
      await tapTab(tester, QuietRoomTab.goals);
      await openPushed(tester, 'north-all-goals');
      await openPushed(tester, 'goal-row-coffee');
      // The top screen is the paused goal's tree. The call goes to the location under both
      // pushed screens.
      expect(find.byType(GoalTreeWidget), findsOneWidget);
      expect(location(app), GoalTreeWidget.routePath);

      goToQuietRoomTab(tester.element(navBar), QuietRoomTab.goals);
      await tester.pump();
      await settle(tester);
      await tester.pumpAndSettle();

      expect(find.byType(AllGoalsWidget), findsNothing);
      expect(find.byType(GoalTreeWidget), findsNothing);
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.byKey(const ValueKey('north-branch-coffee')), findsOneWidget);
      expect(location(app), GoalTreeWidget.routePath);
      expect(rootNavigator(app).canPop(), isFalse);
    });
  });
}
