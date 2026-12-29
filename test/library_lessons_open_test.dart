// Tests for opening lessons from the Library (onboarding plan 2026-12-11, Task 22, issue #424;
// plan 2026-12-16-lessons-and-learning-tree, Task 12).
//
// On the phone a signed-in learner had no way to open an uploaded lesson: no screen linked
// to the lesson path, the Library's Lessons rows took no tap, and a Sheets row held only its
// Studied switch. Since Task 12, the Sheets tab is gone. Since plan
// 2026-12-19-navigation-and-journeys, Task 1, the Lessons chip lists the sheet lessons and has
// no link to the lesson path (PIN-6). Since Task 5 of that plan, each lesson row opens the
// sheet lesson page (PIN-1). Since plan 2026-12-26, Task 3.1, the Library's tree view is
// retired and each course sheet's Studied switch sits under its rows on the Lessons chip. The
// cases: a row on the Lessons chip opens that lesson's sheet lesson page, under the app router
// by its route name and with no router as a page; a Studied switch there keeps its own tap;
// the Library has no course row and no Sheets tab left; and on the Sheets list, which the
// Library no longer shows, a row opens its lesson's sheet lesson page (hosted alone and under
// the app router) and the Studied switch keeps its own tap. Task 6 of that plan deleted the
// numbered lesson page, so a Sheets row of 第N課 opens the sheet lesson page of `LNN.1`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonParam;
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart'
    show SheetLessonPage;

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
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

/// The sheet lesson page of [lessonId], such as `L02.1`.
Finder sheetLessonPage(String lessonId) => find
    .byWidgetPredicate((w) => w is SheetLessonPage && w.lessonId == lessonId);

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets(
      'a row on the Lessons chip pushes that lesson\'s sheet lesson route, '
      'and the chip has no lesson path link', (tester) async {
    await preloadCourse(tester);
    String? pushed;
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => library()),
      GoRoute(
        name: SheetLessonPage.routeName,
        path: SheetLessonPage.routePath,
        builder: (_, state) {
          pushed = state.uri.queryParameters[kLessonParam];
          return const Text('the sheet lesson page');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);

    expect(find.text('Every lesson in your course, in order'), findsNothing,
        reason: 'the Lessons link to the lesson path is gone (PIN-6)');
    final row = find.byKey(libraryLessonRowKey('L30.1'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await settle(tester);
    expect(find.text('the sheet lesson page'), findsOneWidget);
    expect(pushed, 'L30.1');
  });

  testWidgets(
      'a row on the Lessons chip with no router opens the sheet lesson page',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);

    final row = find.byKey(libraryLessonRowKey('L02.1'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await settle(tester);
    expect(
        find.byWidgetPredicate(
            (w) => w is SheetLessonPage && w.lessonId == 'L02.1'),
        findsOneWidget);
    expect(find.byType(LessonSessionPage), findsNothing);
  });

  // The Studied switch moved from the retired Library tree view to the Lessons chip, under
  // its sheet's lesson rows (plan 2026-12-26, Task 3.1). Its tap asks for a confirm and pushes
  // no sheet lesson route.
  testWidgets(
      'a Studied switch on the Lessons chip keeps its own tap and pushes no route',
      (tester) async {
    await preloadCourse(tester);
    String? pushed;
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => library()),
      GoRoute(
        name: SheetLessonPage.routeName,
        path: SheetLessonPage.routePath,
        builder: (_, state) {
          pushed = state.uri.queryParameters[kLessonParam];
          return const Text('the sheet lesson page');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);

    final toggle = find.byKey(sheetStudiedSwitchKey(30));
    expect(
        find.descendant(
            of: find.byKey(libraryStudiedRowKey('L30')), matching: toggle),
        findsOneWidget);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await settle(tester);
    expect(find.byKey(kStudiedConfirmKey), findsOneWidget);
    expect(find.text('the sheet lesson page'), findsNothing);
    expect(pushed, isNull);
  });

  testWidgets('the Library has no Sheets tab and opens no page on a chip tap',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    for (final chip in LibraryChip.values) {
      await tester.tap(find.byKey(libraryChipKey(chip)));
      await settle(tester);
      expect(find.text('Sheets'), findsNothing);
      expect(find.byType(StudiedSheetsList), findsNothing);
      expect(find.byType(SheetLessonPage), findsNothing);
    }
  });

  testWidgets('a Sheets row opens its lesson\'s sheet lesson page',
      (tester) async {
    await preloadCourse(tester);
    final store = JpStoreMemory();
    await pumpStudyScreen(tester,
        Scaffold(body: StudiedSheetsList(store: store, catalog: catalog)));
    await settle(tester);

    final title = find.text('第2課 words');
    expect(title, findsOneWidget);
    await tester.tap(title);
    await settle(tester);
    expect(sheetLessonPage('L02.1'), findsOneWidget);

    Navigator.of(tester.element(sheetLessonPage('L02.1'))).pop();
    await settle(tester);
    expect(find.byType(SheetLessonPage), findsNothing);
    final grammarRow = find.byKey(sheetOpenKey(StudiedKind.grammar, 26));
    await tester.ensureVisible(grammarRow);
    await tester.tap(grammarRow);
    await settle(tester);
    expect(sheetLessonPage('L26.1'), findsOneWidget);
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
    expect(find.byType(SheetLessonPage), findsNothing);
    expect(find.byType(StudiedSheetsList), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
    final set = await tester.runAsync(() => studiedLessons(store));
    expect(set!.wordLessons, {2});
  });

  testWidgets(
      'a Sheets row under the app router pushes the sheet lesson route of its '
      'lesson', (tester) async {
    await preloadCourse(tester);
    String? pushed;
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              Scaffold(body: StudiedSheetsList(catalog: catalog))),
      GoRoute(
        name: SheetLessonPage.routeName,
        path: SheetLessonPage.routePath,
        builder: (_, state) {
          pushed = state.uri.queryParameters[kLessonParam];
          return const Text('the sheet lesson page');
        },
      ),
    ]);
    addTearDown(router.dispose);
    await pumpStudyScreen(tester, const SizedBox());
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);

    await tester.tap(find.text('第5課 words'));
    await settle(tester);
    expect(find.text('the sheet lesson page'), findsOneWidget);
    expect(pushed, 'L05.1');
  });
}
