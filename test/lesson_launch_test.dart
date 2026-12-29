// Opening a lesson (plan 2026-12-16-lessons-and-learning-tree, Task 13, End state 15).
//
// Tapping the home lesson card opens that lesson's session. A lesson pill on a goal's Little
// tree (the retired Library tree page's place, plan 2026-12-26, Task 3.1) opens that lesson's
// sheet lesson page (plan 2026-12-19-navigation-and-journeys, Task 5, PIN-1),
// whose Start lesson opens the session. The home card names the oldest unfinished lesson
// (PIN-11, daily_choosing.dart), on the signed-in Today, and "Choose another" opens one of the
// other unfinished lessons. Under the app's router each tap pushes its route with the lesson's
// id. With no router, as in a widget test, it pushes the page itself. The card's All parts is
// test/lesson_rows_open_page_test.dart's.
//
// Each test reads the made-up test course (course_fixture.dart) through the screens' own
// loads, and derives the lesson it expects from the same lessons and record.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show GoalTreeWidget;
import 'package:habit_craft/quiet_room/goals/north_star_tree_widget.dart'
    show NorthStarTreeWidget, kAddGoalOrSkillLine;
import 'package:habit_craft/quiet_room/lessons/daily_choosing.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart';
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart'
    show SheetLessonPage;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart'
    show ItemStage, stageOf;

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// A store whose first-launch seed ran on [day0] with the default studied lessons.
Future<JpStoreMemory> seededStore() async {
  final store = JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  return store;
}

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// The unfinished lessons of [store], oldest first, as the home card reads them.
Future<List<Lesson>> unfinishedOf(JpStore store) async {
  final sheets = await courseLessonSheets();
  return (await readLessonStanding(store, sheets)).unfinished;
}

final Finder homeLessonCard = find.byKey(const ValueKey('home-lesson-card'));

/// Taps the home lesson card's title, which sits inside the card's tap target.
Future<void> tapHomeLesson(WidgetTester tester) async {
  final title = find.descendant(
      of: homeLessonCard,
      matching: find.byKey(const ValueKey('home-lesson-title')));
  await tester.ensureVisible(title);
  await tester.tap(title);
  await settle(tester);
  await tester.pumpAndSettle();
}

/// The lesson id of the session page on screen.
String openedLesson(WidgetTester tester) =>
    tester.widget<LessonSessionPage>(find.byType(LessonSessionPage)).lessonId;

/// The home that shows the lesson card: the signed-in Today (the old Japanese home is deleted,
/// plan 2026-12-19-navigation-and-journeys, Task 3).
final Map<String, Widget Function(JpStore)> homes = {
  'the signed-in Today': (store) => QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: FixedClock(at(day0)),
        goals: const EmptyGoalSource(),
      ),
};

void main() {
  setUpAll(holdHttpRequests);

  group('the home lesson card opens its lesson (End state 15)', () {
    for (final MapEntry(key: name, value: build) in homes.entries) {
      testWidgets(
          "$name: a tap on the card opens the oldest unfinished lesson's session",
          (tester) async {
        final store = await seededStore();
        final unfinished = await tester.runAsync(() => unfinishedOf(store));
        expect(unfinished, isNotEmpty, reason: 'the test course has lessons');
        await pumpStudyScreen(tester, build(store));
        await settle(tester);

        expect(homeLessonCard, findsOneWidget);
        await tapHomeLesson(tester);

        expect(find.byType(LessonSessionPage), findsOneWidget);
        expect(openedLesson(tester), unfinished!.first.id);
      });

      testWidgets('$name: Choose another opens the lesson picked',
          (tester) async {
        final store = await seededStore();
        final unfinished = (await tester.runAsync(() => unfinishedOf(store)))!;
        expect(unfinished.length, greaterThan(1),
            reason: 'the test course has more than one lesson');
        await pumpStudyScreen(tester, build(store));
        await settle(tester);

        final choose = find.byKey(const ValueKey('home-lesson-choose'));
        await tester.ensureVisible(choose);
        await tester.tap(choose);
        await tester.pumpAndSettle();
        expect(find.text(kChooseALesson), findsOneWidget);
        // The list holds every other unfinished lesson, oldest first, and not the card's own.
        expect(find.byKey(ValueKey('home-lesson-other ${unfinished.first.id}')),
            findsNothing);
        final picked = unfinished.last;
        final row = find.byKey(ValueKey('home-lesson-other ${picked.id}'));
        await tester.ensureVisible(row);
        await tester.tap(row);
        await settle(tester);
        await tester.pumpAndSettle();

        expect(openedLesson(tester), picked.id);
      });
    }

    testWidgets(
        'under the router the card pushes the lesson session route with its id',
        (tester) async {
      final store = await seededStore();
      final unfinished = (await tester.runAsync(() => unfinishedOf(store)))!;
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => homes.values.first(store)),
        GoRoute(
          name: LessonSessionPage.routeName,
          path: LessonSessionPage.routePath,
          builder: (_, state) => Scaffold(
              body: Text('session ${state.uri.queryParameters[kLessonParam]} '
                  'from ${state.uri.queryParameters[kLessonFromParam]}')),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);

      await tapHomeLesson(tester);
      // Home is not a tree, so the route carries no tree marker.
      expect(find.text('session ${unfinished.first.id} from null'),
          findsOneWidget);
    });

    testWidgets(
        'a lesson whose first run ended leaves the card, and the next one takes its place',
        (tester) async {
      final store = await seededStore();
      final unfinished = (await tester.runAsync(() => unfinishedOf(store)))!;
      await tester.runAsync(() =>
          store.markLessonDone(unfinished.first.id, atUtc: at(day0).toUtc()));
      await pumpStudyScreen(tester, homes.values.first(store));
      await settle(tester);

      await tapHomeLesson(tester);
      expect(openedLesson(tester), unfinished[1].id);
    });
  });

  group("a lesson pill on a goal's Little tree opens its lesson (End state 15)",
      () {
    /// The Little tree of a goal whose one skill holds [lesson]'s items, over the course.
    Widget littleTree(JpStore store, List<LessonSheet> sheets, Lesson lesson) =>
        GoalTreeWidget(
          goalId: 'big',
          goals: _GoalsHolding(lesson),
          store: store,
          catalog: catalog,
          loadSheets: () async => sheets,
          loadSheetGoals: () async => const {},
          clock: FixedClock(at(day0)),
        );

    testWidgets("a tap on a pill opens that lesson's sheet lesson page",
        (tester) async {
      final store = await seededStore();
      final sheets = (await tester.runAsync(courseLessonSheets))!;
      final lesson = sheets.last.lessons.last;
      await pumpStudyScreen(tester, littleTree(store, sheets, lesson));
      await settle(tester);

      final pill = find.byKey(ValueKey('tree-lesson ${lesson.id}'));
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await settle(tester);
      await tester.pumpAndSettle();

      expect(
          tester.widget<SheetLessonPage>(find.byType(SheetLessonPage)).lessonId,
          lesson.id);
      expect(find.byType(LessonSessionPage), findsNothing,
          reason: "the page's Start lesson opens the session (PIN-1)");
    });

    testWidgets(
        'under the router a pill pushes the sheet lesson route with its id',
        (tester) async {
      final store = await seededStore();
      final sheets = (await tester.runAsync(courseLessonSheets))!;
      final lesson = sheets.first.lessons.first;
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => littleTree(store, sheets, lesson),
        ),
        GoRoute(
          name: SheetLessonPage.routeName,
          path: SheetLessonPage.routePath,
          builder: (_, state) => Scaffold(
              body: Text(
                  'sheet lesson page ${state.uri.queryParameters[kLessonParam]}')),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);

      final pill = find.byKey(ValueKey('tree-lesson ${lesson.id}'));
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(find.text('sheet lesson page ${lesson.id}'), findsOneWidget);
    });
  });

  group('the home lesson card with no lesson to suggest', () {
    // An account with no goal: the card opens the Goals tab, the Big tree, which offers to add
    // a goal (plan 2026-12-26, Task 3.1).
    testWidgets(
        'every lesson finished: the card says so and opens the Goals tab with no goal',
        (tester) async {
      final store = await seededStore();
      final unfinished = (await tester.runAsync(() => unfinishedOf(store)))!;
      for (final l in unfinished) {
        await tester.runAsync(
            () => store.markLessonDone(l.id, atUtc: at(day0).toUtc()));
      }
      await pumpStudyScreen(tester, homes.values.first(store));
      await settle(tester);

      expect(
          find.descendant(
              of: homeLessonCard, matching: find.text(kHomeLessonAllDone)),
          findsOneWidget);
      expect(find.byKey(const ValueKey('home-lesson-choose')), findsNothing);
      await tester.ensureVisible(homeLessonCard);
      await tester.tap(homeLessonCard);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(NorthStarTreeWidget), findsOneWidget);
      expect(find.text(kAddGoalOrSkillLine), findsOneWidget);
      expect(find.byType(LessonSessionPage), findsNothing);
    });
  });

  test('the garden count holds every item of the course once, by stage',
      () async {
    final store = await seededStore();
    final first = catalog.ofKind(ItemKind.word).first;
    for (final p in first.scoredProbes) {
      await store.recordAnswer(
          Attempt(
            itemId: first.id,
            probeId: p.id,
            template: p.template,
            production: p.production,
            selfGraded: p.selfGraded,
            atUtc: at(day0).toUtc(),
            localDay: day0,
            grade: Grade.clear,
            rating: fsrsRatingFor(Grade.clear),
            hintLevel: 0,
            wasDue: true,
            source: Source.review,
            sessionId: 'test',
          ),
          item: first,
          scheduler: const FsrsScheduler());
    }
    final sheets = await courseLessonSheets();
    final home = (await readHomeLesson(store, sheets, catalog.byId))!;
    final items = {
      for (final s in sheets)
        for (final l in s.lessons)
          for (final i in l.items) i.id
    };
    expect(home.garden.values.fold<int>(0, (a, b) => a + b), items.length);
    expect(items, contains(first.id));
    expect(home.garden[ItemStage.seed], items.length - 1,
        reason: 'only the answered word left Seed');
    final answered = stageOf(await store.mastery(first.id));
    expect(answered, isNot(ItemStage.seed));
    expect(home.garden[answered], greaterThanOrEqualTo(1));
    expect(home.lesson, isNotNull);
    expect(await readHomeLesson(store, null, catalog.byId), isNull,
        reason: 'lessons that did not load give no home lesson');
  });
}

/// Goals with one active goal, 'big', whose one skill holds [lesson]'s items, so its Little
/// tree draws [lesson] as a pill on that skill.
class _GoalsHolding extends GoalSource {
  _GoalsHolding(this.lesson);
  final Lesson lesson;
  @override
  Future<GoalSnapshot> load() async => GoalSnapshot(bigGoals: const [
        BigGoal(
          id: 'big',
          why: 'to travel',
          endState: 'Order in a cafe in Japanese',
          startDay: 0,
          dueDay: day0 + 100,
          checkInWeekday: DateTime.sunday,
          ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
        ),
      ], smallGoals: [
        SmallGoal(
          id: 'k1',
          bigGoalId: 'big',
          canDo: 'Order a drink',
          itemIds: [for (final i in lesson.items) i.id],
          startDay: 0,
          endDay: day0 + 100,
          milestoneDay: day0 + 90,
          keyPhrase: '',
          successQuestions: const [],
        ),
      ]);
}
