// Item rows open the item page and carry the Discuss toggle (plan
// 2026-12-19-navigation-and-journeys, Task 8, End state 6).
//
// Two screens list items in rows: the Library's Search chip (`QuietRoomTopicsWidget`, while a
// query is typed) and the sheet lesson page (`SheetLessonPage`, In this lesson). On both, a
// row opens the item page, and each row shows `DiscussToggle` for its own item. A tap on the
// toggle sets the item's mark in the store and opens no page.
//
// Each test reads the made-up test course (course_fixture.dart) and a memory store.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussToggle, kDiscussMarked, kDiscussWithMari;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show ItemDetailWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeRequest;
import 'package:habit_craft/components/pages/quiet_room_mastery/topics_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/sheet_lesson_page.dart';

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammar = _read('test/fixtures/course/jp_grammar.json');
final catalog = ItemCatalog.fromDocs(
    grammar, _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

final clock = FixedClock(dayStart(day0).add(const Duration(hours: 6)));

Widget fakeProbe(BuildContext context, SessionProbeRequest r) =>
    Text('probe ${r.item.id}');

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Lets a route push run its transition and the new screen's loads finish.
Future<void> transition(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 600));
  await settle(tester);
}

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await transition(tester);
}

Finder toggleOf(String itemId) =>
    find.byKey(ValueKey('discuss-toggle-$itemId'));

/// The test course's sheets, through the app's own lesson load.
Future<List<LessonSheet>> loadSheets(WidgetTester tester) async =>
    (await tester.runAsync(courseLessonSheets))!;

/// The first lesson of L26, the sheet with grammar and words.
Lesson l26(List<LessonSheet> sheets) =>
    sheets.firstWhere((s) => s.id == 'L26').lessons.first;

/// The ids of [lesson]'s items that [from] holds (the course catalog by default), in
/// lesson order.
List<String> knownIds(Lesson lesson, {ItemCatalog? from}) => [
      for (final i in lesson.items)
        if ((from ?? catalog).byId(i.id) != null) i.id
    ];

/// An uploaded sheet with one word, which the course catalog does not hold.
const LessonSheet ownSheet = LessonSheet(
  id: 'S-own',
  number: null,
  title: 'My sheet',
  own: true,
  lessons: [
    Lesson(
      sheetId: 'S-own',
      number: 1,
      items: [
        LessonItem(
            id: 'own.S-own.w1',
            kind: LessonItemKind.word,
            label: 'ねこ',
            en: 'cat'),
      ],
      tries: [],
      minutes: 1,
    ),
  ],
);

Future<void> pumpSearch(WidgetTester tester, JpStore store) async {
  await pumpStudyScreen(
      tester,
      QuietRoomTopicsWidget(
        store: store,
        catalog: catalog,
        grammar: grammar,
        clock: clock,
        probeBuilder: fakeProbe,
      ));
  await settle(tester);
  await tester.enterText(find.byType(TextField), 'book');
  await settle(tester);
}

Future<void> pumpLessonPage(WidgetTester tester, JpStore store,
    List<LessonSheet> sheets, String lessonId,
    {ItemCatalog? withCatalog}) async {
  await pumpStudyScreen(
      tester,
      SheetLessonPage(
        lessonId: lessonId,
        store: store,
        sheets: sheets,
        catalog: withCatalog ?? catalog,
        clock: clock,
        probeBuilder: fakeProbe,
      ));
  await settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);

  group('a search item row', () {
    testWidgets('shows the Discuss toggle for its own item', (tester) async {
      await pumpSearch(tester, JpStoreMemory());
      expect(find.byKey(const ValueKey('item-L02_03')), findsOneWidget);
      expect(toggleOf('L02_03'), findsOneWidget);
      expect(
          find.descendant(
              of: toggleOf('L02_03'), matching: find.text(kDiscussWithMari)),
          findsOneWidget);
    });

    testWidgets('a tap on the toggle sets the mark and opens no page',
        (tester) async {
      final store = JpStoreMemory();
      await pumpSearch(tester, store);
      expect(await tester.runAsync(() => store.discuss('L02_03')), isNull);

      await tapAndSettle(tester, toggleOf('L02_03'));
      expect(await tester.runAsync(() => store.discuss('L02_03')), isNotNull);
      expect(find.byType(ItemDetailWidget), findsNothing);
      expect(
          find.descendant(
              of: toggleOf('L02_03'), matching: find.text(kDiscussMarked)),
          findsOneWidget);
    });

    testWidgets(
        'the row opens the item page, and a mark made there shows '
        'on the row after the return', (tester) async {
      final store = JpStoreMemory();
      await pumpSearch(tester, store);
      await tapAndSettle(tester, find.byKey(const ValueKey('item-L02_03')));
      expect(find.byType(ItemDetailWidget), findsOneWidget);

      await tester.runAsync(
          () => store.setDiscuss('L02_03', atUtc: clock.now().toUtc()));
      Navigator.of(tester.element(find.byType(ItemDetailWidget))).pop();
      await transition(tester);
      expect(find.byType(ItemDetailWidget), findsNothing);
      expect(
          find.descendant(
              of: toggleOf('L02_03'), matching: find.text(kDiscussMarked)),
          findsOneWidget);
    });
  });

  group('a sheet lesson page item row', () {
    testWidgets('each row shows the Discuss toggle for its own item',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      await pumpLessonPage(tester, JpStoreMemory(), sheets, lesson.id);

      final ids = knownIds(lesson);
      expect(ids, isNotEmpty);
      for (final id in ids) {
        final row = find.byKey(sheetLessonItemKey(id));
        expect(row, findsOneWidget, reason: id);
        expect(find.descendant(of: row, matching: toggleOf(id)), findsOneWidget,
            reason: id);
      }
    });

    testWidgets('a tap on the toggle sets the mark and opens no page',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      final id = knownIds(lesson).first;
      final store = JpStoreMemory();
      await pumpLessonPage(tester, store, sheets, lesson.id);

      await tapAndSettle(tester, toggleOf(id));
      expect(await tester.runAsync(() => store.discuss(id)), isNotNull);
      expect(find.byType(ItemDetailWidget), findsNothing);
    });

    testWidgets('a row opens the item page of its item', (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      final id = knownIds(lesson).last;
      await pumpLessonPage(tester, JpStoreMemory(), sheets, lesson.id);

      await tapAndSettle(
          tester,
          find.descendant(
              of: find.byKey(sheetLessonItemKey(id)),
              matching: find
                  .text(lesson.items.firstWhere((i) => i.id == id).listLabel)));
      final page = find.byType(ItemDetailWidget);
      expect(page, findsOneWidget);
      expect(tester.widget<ItemDetailWidget>(page).itemId, id);
    });

    /// Opens [id]'s item page from its row, runs [change] on the store, and pops back.
    Future<void> changeOnItemPage(WidgetTester tester, Lesson lesson, String id,
        Future<void> Function() change) async {
      await tapAndSettle(
          tester,
          find.descendant(
              of: find.byKey(sheetLessonItemKey(id)),
              matching: find
                  .text(lesson.items.firstWhere((i) => i.id == id).listLabel)));
      expect(find.byType(ItemDetailWidget), findsOneWidget);
      await tester.runAsync(change);
      Navigator.of(tester.element(find.byType(ItemDetailWidget))).pop();
      await transition(tester);
      expect(find.byType(ItemDetailWidget), findsNothing);
    }

    testWidgets(
        'a mark made on the item page shows on the row after the return',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      final id = knownIds(lesson).first;
      final store = JpStoreMemory();
      await pumpLessonPage(tester, store, sheets, lesson.id);
      expect(
          find.descendant(
              of: toggleOf(id), matching: find.text(kDiscussWithMari)),
          findsOneWidget);

      await changeOnItemPage(tester, lesson, id,
          () => store.setDiscuss(id, atUtc: clock.now().toUtc()));
      expect(
          find.descendant(
              of: toggleOf(id), matching: find.text(kDiscussMarked)),
          findsOneWidget);
    });

    testWidgets(
        'a mark cleared on the item page leaves the row after the return',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      final id = knownIds(lesson).first;
      final store = JpStoreMemory();
      await tester
          .runAsync(() => store.setDiscuss(id, atUtc: clock.now().toUtc()));
      await pumpLessonPage(tester, store, sheets, lesson.id);
      expect(
          find.descendant(
              of: toggleOf(id), matching: find.text(kDiscussMarked)),
          findsOneWidget);

      await changeOnItemPage(tester, lesson, id, () => store.clearDiscuss(id));
      expect(
          find.descendant(
              of: toggleOf(id), matching: find.text(kDiscussWithMari)),
          findsOneWidget);
    });

    testWidgets(
        'under the app router a course item pushes the item route, and an '
        "uploaded sheet's item opens the page over the sheet's items",
        (tester) async {
      final sheets = [...await loadSheets(tester), ownSheet];
      final lesson = l26(sheets);
      final id = knownIds(lesson).first;
      String? pushed;
      GoRouter routerFor(String lessonId) => GoRouter(routes: [
            GoRoute(
                path: '/',
                // No injected store: the page uses the shared one, as in the app.
                builder: (_, __) => SheetLessonPage(
                      lessonId: lessonId,
                      sheets: sheets,
                      catalog: catalog,
                      clock: clock,
                      probeBuilder: fakeProbe,
                    )),
            GoRoute(
                name: ItemDetailWidget.routeName,
                path: ItemDetailWidget.routePath,
                builder: (_, s) {
                  pushed = s.uri.queryParameters['item'];
                  return const Text('the item route');
                }),
          ]);

      final router = routerFor(lesson.id);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      await tapAndSettle(
          tester,
          find.descendant(
              of: find.byKey(sheetLessonItemKey(id)),
              matching: find
                  .text(lesson.items.firstWhere((i) => i.id == id).listLabel)));
      expect(find.text('the item route'), findsOneWidget);
      expect(pushed, id);

      // The item route loads the course catalog alone, which holds no uploaded item, so
      // an uploaded sheet's row opens the page with the catalog this page holds.
      final ownRouter = routerFor('S-own.1');
      addTearDown(ownRouter.dispose);
      pushed = null;
      await pumpStudyScreen(
          tester, MaterialApp.router(routerConfig: ownRouter));
      await settle(tester);
      // The toggle on the row writes to the shared store the page reads.
      final shared = (await tester.runAsync(sharedJpStore))!;
      expect(
          await tester.runAsync(() => shared.discuss('own.S-own.w1')), isNull);
      await tapAndSettle(tester, toggleOf('own.S-own.w1'));
      expect(await tester.runAsync(() => shared.discuss('own.S-own.w1')),
          isNotNull);
      expect(find.byType(ItemDetailWidget), findsNothing);
      await tapAndSettle(tester, find.text('ねこ'));
      expect(pushed, isNull);
      final page = find.byType(ItemDetailWidget);
      expect(page, findsOneWidget);
      expect(tester.widget<ItemDetailWidget>(page).itemId, 'own.S-own.w1');
      expect(
          tester.widget<ItemDetailWidget>(page).catalog?.byId('own.S-own.w1'),
          isNotNull);
    });

    testWidgets('an item the catalog does not hold has no tap and no toggle',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = l26(sheets);
      // A catalog with the grammar and no words, so L26's words are unknown.
      final noWords =
          ItemCatalog.fromDocs(grammar, <String, dynamic>{'lessons': []});
      final unknown = [
        for (final i in lesson.items)
          if (noWords.byId(i.id) == null) i.id
      ];
      expect(unknown, isNotEmpty);
      final known = knownIds(lesson, from: noWords);
      expect(known, isNotEmpty);
      await pumpLessonPage(tester, JpStoreMemory(), sheets, lesson.id,
          withCatalog: noWords);
      for (final id in unknown) {
        final row = find.byKey(sheetLessonItemKey(id));
        expect(row, findsOneWidget, reason: id);
        expect(toggleOf(id), findsNothing, reason: id);
        expect(find.descendant(of: row, matching: find.byType(InkWell)),
            findsNothing,
            reason: id);
      }
      for (final id in known) {
        expect(
            find.descendant(
                of: find.byKey(sheetLessonItemKey(id)),
                matching: find.byType(InkWell)),
            findsWidgets,
            reason: id);
      }
      expect(find.byType(DiscussToggle), findsNWidgets(known.length));
    });
  });
}
