// Tests for opening lessons from the Library (onboarding plan 2026-12-11, Task 22, issue #424;
// plan 2026-12-16-lessons-and-learning-tree, Task 12).
//
// On the phone a signed-in learner had no way to open an uploaded lesson: no screen linked
// to the lesson path, the Library's Lessons rows took no tap, and a Sheets row held only its
// Studied switch. Since Task 12, Your tree holds the course lessons in place of the Sheets tab
// and the Lessons tab's course rows. The cases: the Library's Lessons link opens the lesson
// path by its route name; a lesson pill on the Library's Your tree opens that lesson's session;
// the Library has no course row and no Sheets tab left; and on the Sheets list, which the
// Library no longer shows, a row opens its lesson's page (hosted alone and under the app
// router) and the Studied switch keeps its own tap.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart'
    show ArticlesRecord, LessonsRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/lesson_page_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/lessons_path_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonParam;

import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammar = _read('test/fixtures/course/jp_grammar.json');
final lessons = _read('test/fixtures/course/jp_lessons.json');
final catalog = ItemCatalog.fromDocs(grammar, lessons);

/// Reads the test course outside the test's fake async zone. LessonCatalog caches each read,
/// and a cached read first made inside one test's fake zone never completes in the next test.
Future<void> preloadCourse(WidgetTester tester) => tester.runAsync(() async {
      await LessonCatalog.lessons();
      await LessonCatalog.grammar();
      await ItemCatalog.load();
    });

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

QuietRoomLibraryWidget library() => QuietRoomLibraryWidget(
      lessons: Stream<List<LessonsRecord>>.value(const []),
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

Finder lessonPage(int lesson) =>
    find.byWidgetPredicate((w) => w is LessonPageWidget && w.lesson == lesson);

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('the Lessons tab links to the lesson path by its route name',
      (tester) async {
    await preloadCourse(tester);
    final opened = <String>[];
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => library()),
      GoRoute(
        name: LessonsPathWidget.routeName,
        path: LessonsPathWidget.routePath,
        builder: (_, __) {
          opened.add(LessonsPathWidget.routeName);
          return const Text('the lesson path');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);

    final link = find.byKey(kLibraryLessonsLinkKey);
    expect(link, findsOneWidget);
    await tester.tap(link);
    await settle(tester);
    expect(find.text('the lesson path'), findsOneWidget);
    expect(opened, [LessonsPathWidget.routeName]);
  });

  testWidgets(
      'a lesson pill on the Library\'s Your tree pushes that lesson\'s session route',
      (tester) async {
    await preloadCourse(tester);
    String? pushed;
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => library()),
      GoRoute(
        name: LessonSessionPage.routeName,
        path: LessonSessionPage.routePath,
        builder: (_, state) {
          pushed = state.uri.queryParameters[kLessonParam];
          return const Text('the lesson session');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);
    await tester.tap(find.byKey(kLibraryTreeTabKey));
    await settle(tester);

    final pill = find.byKey(const ValueKey('tree-lesson-pill L30.1'));
    await tester.ensureVisible(pill);
    await tester.tap(pill);
    await settle(tester);
    expect(find.text('the lesson session'), findsOneWidget);
    expect(pushed, 'L30.1');
  });

  testWidgets('the Library has no course lesson rows and no Sheets tab',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(find.text('Sheets'), findsNothing);
    expect(find.byType(StudiedSheetsList), findsNothing);
    for (final l in [5, 30, 31, 45]) {
      expect(find.textContaining('第$l課'), findsNothing, reason: '第$l課');
    }
    expect(find.byType(LessonPageWidget), findsNothing);
  });

  testWidgets('a Sheets row opens its lesson page', (tester) async {
    await preloadCourse(tester);
    final store = JpStoreMemory();
    await pumpStudyScreen(tester,
        Scaffold(body: StudiedSheetsList(store: store, catalog: catalog)));
    await settle(tester);

    final title = find.text('第2課 words');
    expect(title, findsOneWidget);
    await tester.tap(title);
    await settle(tester);
    expect(lessonPage(2), findsOneWidget);

    Navigator.of(tester.element(lessonPage(2))).pop();
    await settle(tester);
    final grammarRow = find.byKey(sheetOpenKey(StudiedKind.grammar, 26));
    await tester.ensureVisible(grammarRow);
    await tester.tap(grammarRow);
    await settle(tester);
    expect(lessonPage(26), findsOneWidget);
  });

  testWidgets('the Studied switch keeps its own tap and opens no page',
      (tester) async {
    await preloadCourse(tester);
    final store = JpStoreMemory();
    await pumpStudyScreen(tester,
        Scaffold(body: StudiedSheetsList(store: store, catalog: catalog)));
    await settle(tester);

    final key = studiedSwitchKey(StudiedKind.words, 2);
    expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);
    await tester.tap(find.byKey(key));
    await settle(tester);
    expect(find.byType(LessonPageWidget), findsNothing);
    expect(find.byType(StudiedSheetsList), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
    final set = await tester.runAsync(() => studiedLessons(store));
    expect(set!.wordLessons, {2});
  });

  testWidgets('a Sheets row under the app router pushes the lesson page route',
      (tester) async {
    await preloadCourse(tester);
    String? pushed;
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              Scaffold(body: StudiedSheetsList(catalog: catalog))),
      GoRoute(
        name: LessonPageWidget.routeName,
        path: LessonPageWidget.routePath,
        builder: (_, state) {
          pushed = state.uri.queryParameters['lesson'];
          return const Text('the lesson page');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);

    await tester.tap(find.text('第5課 words'));
    await settle(tester);
    expect(find.text('the lesson page'), findsOneWidget);
    expect(pushed, '5');
  });
}
