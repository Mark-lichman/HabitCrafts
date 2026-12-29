// Lesson rows and Today open the sheet lesson page (plan 2026-12-19-navigation-and-journeys,
// Task 5, D1, D12, PIN-1, PIN-12, End state 4).
//
// Every lesson row opens the one sheet lesson page (sheet_lesson_page.dart): a lesson's
// pill on a goal's Little tree (the retired Library tree page's place, plan 2026-12-26,
// Task 3.1), and a row on the Library's Lessons chip. Today's home lesson card
// keeps Start lesson, which opens the lesson's session, and adds All parts, which opens the
// lesson's page. Under the app's router each tap pushes the sheet lesson route with the
// lesson's id. With no router, as in a widget test, it pushes the page itself.
//
// Each test reads the made-up test course (course_fixture.dart) through the screens' own
// loads, and derives the lesson it expects from the same lessons and record.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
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
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/daily_choosing.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonParam;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart';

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

/// Reads the test course outside the test's fake async zone. LessonCatalog caches each read,
/// and a cached read first made inside one test's fake zone never completes in the next test.
Future<void> preloadCourse(WidgetTester tester) => tester.runAsync(() async {
      await LessonCatalog.lessons();
      await LessonCatalog.grammar();
      await ItemCatalog.load();
    });

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// The sheet lesson page of [lessonId] on screen.
Finder pageOf(String lessonId) => find
    .byWidgetPredicate((w) => w is SheetLessonPage && w.lessonId == lessonId);

/// A router whose `/` is [home], with the sheet lesson and lesson session routes as stubs
/// that show their name and lesson id.
GoRouter routerOver(Widget Function() home) {
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => home()),
    GoRoute(
      name: SheetLessonPage.routeName,
      path: SheetLessonPage.routePath,
      builder: (_, state) =>
          Text('sheet lesson page ${state.uri.queryParameters[kLessonParam]}'),
    ),
    GoRoute(
      name: LessonSessionPage.routeName,
      path: LessonSessionPage.routePath,
      builder: (_, state) =>
          Text('lesson session ${state.uri.queryParameters[kLessonParam]}'),
    ),
  ]);
  addTearDown(router.dispose);
  return router;
}

class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// Goals with one active goal, 'big', whose one skill holds [lesson]'s items, so its Little
/// tree draws [lesson] as a pill on that skill.
GoalSource goalsHolding(Lesson lesson) =>
    _FixedGoals(GoalSnapshot(bigGoals: const [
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
    ]));

/// The Little tree of a goal whose skill holds [lesson]'s items, over the course [sheets].
Widget tree(JpStore store, List<LessonSheet> sheets, Lesson lesson) =>
    GoalTreeWidget(
      goalId: 'big',
      goals: goalsHolding(lesson),
      store: store,
      catalog: catalog,
      loadSheets: () async => sheets,
      loadSheetGoals: () async => const {},
      clock: FixedClock(at(day0)),
    );

QuietRoomLibraryWidget library() => QuietRoomLibraryWidget(
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

Widget today(JpStore store) => QuietRoomTodayWidget(
      store: store,
      catalog: catalog,
      clock: FixedClock(at(day0)),
      goals: const EmptyGoalSource(),
    );

final Finder homeLessonCard = find.byKey(const ValueKey('home-lesson-card'));
final Finder allParts = find.byKey(kHomeLessonAllPartsKey);
final Finder startLesson = find.byKey(kHomeLessonStartKey);

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
  await tester.pumpAndSettle();
}

/// The oldest unfinished lesson of [store]: the one the home lesson card names.
Future<Lesson> suggestedOf(WidgetTester tester, JpStore store) async =>
    (await tester.runAsync(() async =>
        (await readLessonStanding(store, await courseLessonSheets()))
            .unfinished
            .first))!;

void main() {
  setUpAll(holdHttpRequests);

  group("a lesson pill on a goal's Little tree opens the sheet lesson page",
      () {
    testWidgets('with no router it pushes the page of that lesson',
        (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      final sheets = (await tester.runAsync(courseLessonSheets))!;
      final lesson = sheets.last.lessons.last;
      await pumpStudyScreen(tester, tree(store, sheets, lesson));
      await settle(tester);

      await tapAndSettle(
          tester, find.byKey(ValueKey('tree-lesson ${lesson.id}')));
      expect(pageOf(lesson.id), findsOneWidget);
      expect(find.byType(LessonSessionPage), findsNothing,
          reason: 'the cluster opens the page, not the session');

      // Back returns to the same tree.
      Navigator.of(tester.element(pageOf(lesson.id))).pop();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SheetLessonPage), findsNothing);
      expect(find.byType(GoalTreeWidget), findsOneWidget);
    });

    testWidgets('under the router it pushes the sheet lesson route',
        (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      final sheets = (await tester.runAsync(courseLessonSheets))!;
      final lesson = sheets.first.lessons.first;
      final router = routerOver(() => tree(store, sheets, lesson));
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);

      await tapAndSettle(
          tester, find.byKey(ValueKey('tree-lesson ${lesson.id}')));
      expect(find.text('sheet lesson page ${lesson.id}'), findsOneWidget);
      expect(find.textContaining('lesson session'), findsNothing);
    });
  });

  group("a row on the Library's Lessons chip opens the sheet lesson page", () {
    testWidgets('under the router it pushes the sheet lesson route',
        (tester) async {
      await preloadCourse(tester);
      final router = routerOver(library);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      await tester.tap(find.byKey(kLibraryLessonsTabKey));
      await settle(tester);

      await tapAndSettle(tester, find.byKey(libraryLessonRowKey('L30.1')));
      expect(find.text('sheet lesson page L30.1'), findsOneWidget);
      expect(find.textContaining('lesson session'), findsNothing);
    });

    testWidgets('with no router it pushes the page of that lesson',
        (tester) async {
      await preloadCourse(tester);
      await pumpStudyScreen(tester, library());
      await settle(tester);
      await tester.tap(find.byKey(kLibraryLessonsTabKey));
      await settle(tester);

      await tapAndSettle(tester, find.byKey(libraryLessonRowKey('L02.1')));
      expect(pageOf('L02.1'), findsOneWidget);
      expect(find.byType(LessonSessionPage), findsNothing);
    });
  });

  group("Today's lesson card keeps Start lesson and adds All parts (PIN-12)",
      () {
    testWidgets('the card shows Start lesson and All parts', (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      await pumpStudyScreen(tester, today(store));
      await settle(tester);

      Finder inCard(Finder f) =>
          find.descendant(of: homeLessonCard, matching: f);
      expect(inCard(startLesson), findsOneWidget);
      expect(inCard(find.text(kHomeLessonStart)), findsOneWidget);
      expect(inCard(allParts), findsOneWidget);
      expect(inCard(find.text(kHomeLessonAllParts)), findsOneWidget);
    });

    testWidgets("All parts opens the suggested lesson's page", (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      final lesson = await suggestedOf(tester, store);
      await pumpStudyScreen(tester, today(store));
      await settle(tester);

      await tapAndSettle(tester, allParts);
      expect(pageOf(lesson.id), findsOneWidget);
      expect(find.byType(LessonSessionPage), findsNothing);
    });

    testWidgets("Start lesson opens the suggested lesson's session",
        (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      final lesson = await suggestedOf(tester, store);
      await pumpStudyScreen(tester, today(store));
      await settle(tester);

      await tapAndSettle(tester, startLesson);
      expect(
          tester
              .widget<LessonSessionPage>(find.byType(LessonSessionPage))
              .lessonId,
          lesson.id);
      expect(find.byType(SheetLessonPage), findsNothing);
    });

    testWidgets('under the router All parts pushes the sheet lesson route',
        (tester) async {
      await preloadCourse(tester);
      final store = await seededStore();
      final lesson = await suggestedOf(tester, store);
      final router = routerOver(() => today(store));
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);

      await tapAndSettle(tester, allParts);
      expect(find.text('sheet lesson page ${lesson.id}'), findsOneWidget);
    });

    testWidgets('with no lesson to suggest the card shows no All parts',
        (tester) async {
      await pumpStudyScreen(
          tester,
          TonightCard(
              launch: null,
              homeLesson:
                  const HomeLesson(sheets: [], unfinished: [], garden: {}),
              onOpenLesson: (_) {},
              onOpenLessonPage: (_) {}));
      expect(homeLessonCard, findsOneWidget);
      expect(allParts, findsNothing);
      expect(startLesson, findsNothing);
    });
  });
}
