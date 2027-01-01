// The sheet lesson page (plan 2026-12-19-navigation-and-journeys, Task 4, D1, D15, PIN-1,
// PIN-15, End state 4).
//
// One page per sheet lesson. It offers Start lesson, then Grammar, Words, Speak this lesson
// and Review these as a guided path with a Next after each part. Grammar, Words and Speak
// open the numbered screens on the sheet's number (assumption A1: `ItemDef.lesson` equals
// `LessonSheet.number`). Item rows list the lesson's items. The route is registered in
// `nav.dart`, and the adopted-files row of `nav.dart` says so.
//
// Each test reads the made-up test course (course_fixture.dart) through the app's own lesson
// load, and derives what it expects from the same sheets and catalog.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart'
    show SrsState;
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show SessionProbeRequest;
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonNotOpened;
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

final clock = FixedClock(at(day0));

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// The test course's sheets, through the app's own lesson load.
Future<List<LessonSheet>> loadSheets(WidgetTester tester) async =>
    (await tester.runAsync(courseLessonSheets))!;

LessonSheet sheetOf(List<LessonSheet> sheets, String id) =>
    sheets.firstWhere((s) => s.id == id);

Finder partRow(SheetLessonPart part) => find.byKey(sheetLessonPartKey(part));

final Finder loud = find.byKey(kSheetLessonLoudKey);

/// Every button labeled "Start lesson": the loud button, or the part row.
final Finder startLesson = find.ancestor(
    of: find.text('Start lesson'),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));

String loudLabel(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: loud, matching: find.byType(Text)))
    .data!;

bool loudEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
            find.descendant(of: loud, matching: find.byType(FilledButton)))
        .onPressed !=
    null;

bool rowEnabled(WidgetTester tester, SheetLessonPart part) =>
    tester.widget<OutlinedButton>(partRow(part)).onPressed != null;

/// The text each stub route shows: its name and its `lesson` query.
String stubText(String name, GoRouterState state) =>
    '$name ${state.uri.queryParameters['lesson']}';

/// A stub screen with a Back that pops it.
Widget stub(String name, GoRouterState state) => Scaffold(
      body: Column(children: [
        Text(stubText(name, state)),
        Builder(
            builder: (context) => TextButton(
                onPressed: () => context.pop(), child: const Text('back'))),
      ]),
    );

/// A router whose `/` is the page of [lessonId], and whose part routes are stubs.
GoRouter routerFor(String lessonId,
        {required JpStore store, required List<LessonSheet> sheets}) =>
    GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => SheetLessonPage(
                lessonId: lessonId,
                store: store,
                sheets: sheets,
                catalog: catalog,
                clock: clock,
                probeBuilder: fakeProbe,
              )),
      GoRoute(
          name: LessonSessionPage.routeName,
          path: LessonSessionPage.routePath,
          builder: (_, s) => stub('session', s)),
      GoRoute(
          name: QuietRoomGrammarWidget.routeName,
          path: QuietRoomGrammarWidget.routePath,
          builder: (_, s) => stub('grammar', s)),
      GoRoute(
          name: QuietRoomLessonWidget.routeName,
          path: QuietRoomLessonWidget.routePath,
          builder: (_, s) => stub('words', s)),
      GoRoute(
          name: QuietRoomSpeakWidget.routeName,
          path: QuietRoomSpeakWidget.routePath,
          builder: (_, s) => stub('speak', s)),
    ]);

Future<void> pumpRouted(WidgetTester tester, GoRouter router) async {
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
}

/// Lets a route push or pop run its transition and the screen's loads finish. A real
/// screen may show a spinner, so this never waits for the frames to settle.
Future<void> transition(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 600));
  await settle(tester);
}

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await transition(tester);
}

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.text('back'));
  await transition(tester);
}

/// The practice card of Review these: the item's id, and no real probe.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) =>
    Text('probe ${r.item.id}');

void main() {
  setUpAll(holdHttpRequests);

  group('the parts a lesson shows (D15, PIN-15)', () {
    testWidgets('a sheet whose number has grammar and words shows every part',
        (tester) async {
      final sheets = await loadSheets(tester);
      final l26 = sheetOf(sheets, 'L26');
      // A1: the numbered screens key on the sheet's number.
      expect(l26.number, 26);
      expect(
          catalog.items
              .any((i) => i.kind == ItemKind.grammar && i.lesson == 26),
          isTrue);
      expect(sheetLessonParts(l26, catalog), SheetLessonPart.values);
    });

    testWidgets('a sheet whose number has only words shows no Grammar or Speak',
        (tester) async {
      final l02 = sheetOf(await loadSheets(tester), 'L02');
      expect(sheetLessonParts(l02, catalog), [
        SheetLessonPart.start,
        SheetLessonPart.words,
        SheetLessonPart.review,
      ]);
    });

    test(
        'a sheet with no number, such as an uploaded one, shows no numbered part',
        () {
      const own = LessonSheet(
          id: 'S-own', number: null, title: 'Mine', lessons: [], own: true);
      expect(sheetLessonParts(own, catalog),
          [SheetLessonPart.start, SheetLessonPart.review]);
    });

    test('Next follows the parts in path order and ends after the last', () {
      const parts = SheetLessonPart.values;
      expect(nextSheetLessonPart(parts, SheetLessonPart.start),
          SheetLessonPart.grammar);
      expect(nextSheetLessonPart(parts, SheetLessonPart.speak),
          SheetLessonPart.review);
      expect(nextSheetLessonPart(parts, SheetLessonPart.review), isNull);
      expect(
          nextSheetLessonPart([SheetLessonPart.start, SheetLessonPart.words],
              SheetLessonPart.start),
          SheetLessonPart.words);
    });
  });

  group('the parts open on the sheet number (PIN-15)', () {
    for (final (part, name) in [
      (SheetLessonPart.grammar, 'grammar'),
      (SheetLessonPart.words, 'words'),
      (SheetLessonPart.speak, 'speak'),
    ]) {
      testWidgets('${part.label} opens its screen on lesson 26 from L26',
          (tester) async {
        final sheets = await loadSheets(tester);
        final lesson = sheetOf(sheets, 'L26').lessons.first;
        await pumpRouted(tester,
            routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

        await tapAndSettle(tester, partRow(part));

        expect(find.text('$name 26'), findsOneWidget);
      });
    }

    testWidgets('Start lesson opens the lesson session of the lesson',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      await pumpRouted(
          tester, routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

      await tapAndSettle(tester, startLesson);

      expect(find.text('session ${lesson.id}'), findsOneWidget);
    });

    testWidgets(
        'with no router, Grammar and Words push the screens on the number',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      final store = JpStoreMemory();
      await pumpStudyScreen(
          tester,
          SheetLessonPage(
              lessonId: lesson.id,
              store: store,
              sheets: sheets,
              catalog: catalog,
              clock: clock));
      await settle(tester);

      await tapAndSettle(tester, partRow(SheetLessonPart.grammar));
      final grammar = tester
          .widget<QuietRoomGrammarWidget>(find.byType(QuietRoomGrammarWidget));
      expect(grammar.initialLesson, 26);
      expect(grammar.store, same(store));
      Navigator.of(tester.element(find.byType(QuietRoomGrammarWidget))).pop();
      await tester.pumpAndSettle();
      await settle(tester);

      await tapAndSettle(tester, partRow(SheetLessonPart.words));
      final words = tester
          .widget<QuietRoomLessonWidget>(find.byType(QuietRoomLessonWidget));
      expect(words.initialLesson, 26);
      expect(words.store, same(store));
    });

    testWidgets('a words-only lesson has no Grammar or Speak row',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L02').lessons.first;
      await pumpRouted(
          tester, routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

      expect(partRow(SheetLessonPart.words), findsOneWidget);
      expect(partRow(SheetLessonPart.review), findsOneWidget);
      expect(partRow(SheetLessonPart.grammar), findsNothing);
      expect(partRow(SheetLessonPart.speak), findsNothing);

      await tapAndSettle(tester, partRow(SheetLessonPart.words));
      expect(find.text('words 2'), findsOneWidget);
    });
  });

  group('the guided path (PIN-1)', () {
    testWidgets('Start lesson, then a Next after each part, in path order',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      final store = JpStoreMemory();
      // One item due today, so Review these is on at the path's end.
      await store.appendSeed(lesson.items.first.id, day0,
          atUtc: at(day0).toUtc());
      await pumpRouted(
          tester, routerFor(lesson.id, store: store, sheets: sheets));

      expect(loudLabel(tester), 'Start lesson');
      await tapAndSettle(tester, loud);
      expect(find.text('session ${lesson.id}'), findsOneWidget);
      await back(tester);

      for (final (label, shown) in [
        ('Next: Grammar', 'grammar 26'),
        ('Next: Words', 'words 26'),
        ('Next: Speak this lesson', 'speak 26'),
      ]) {
        expect(loudLabel(tester), label);
        await tapAndSettle(tester, loud);
        expect(find.text(shown), findsOneWidget);
        await back(tester);
      }

      expect(loudLabel(tester), 'Next: Review these');
      expect(loudEnabled(tester), isTrue);
      await tapAndSettle(tester, loud);
      expect(find.byType(PracticeSessionWidget), findsOneWidget);
    });

    testWidgets(
        'a page with no part done has exactly one Start lesson, the loud button',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      await pumpRouted(
          tester, routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

      expect(startLesson, findsOneWidget);
      expect(find.descendant(of: loud, matching: startLesson), findsOneWidget);
      // Only the Start lesson row is left out. Every other part keeps its row.
      for (final part in SheetLessonPart.values) {
        expect(partRow(part),
            part == SheetLessonPart.start ? findsNothing : findsOneWidget,
            reason: part.label);
      }
    });

    testWidgets('the Start lesson row shows once a part is done',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      await pumpRouted(
          tester, routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

      await tapAndSettle(tester, partRow(SheetLessonPart.words));
      await back(tester);

      expect(loudLabel(tester), 'Next: Speak this lesson');
      expect(startLesson, findsOneWidget);
      for (final part in SheetLessonPart.values) {
        expect(partRow(part), findsOneWidget, reason: part.label);
      }
      await tapAndSettle(tester, partRow(SheetLessonPart.start));
      expect(find.text('session ${lesson.id}'), findsOneWidget);
    });

    testWidgets('a part opened from its own row moves Next past it',
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      await pumpRouted(
          tester, routerFor(lesson.id, store: JpStoreMemory(), sheets: sheets));

      // Speak a lesson in two taps from the page's opener: the page, then Speak (rank 4).
      await tapAndSettle(tester, partRow(SheetLessonPart.speak));
      expect(find.text('speak 26'), findsOneWidget);
      await back(tester);

      expect(loudLabel(tester), 'Next: Review these');
      // Nothing is due on a fresh store, so Review these is off and says so.
      expect(loudEnabled(tester), isFalse);
      expect(rowEnabled(tester, SheetLessonPart.review), isFalse);
      expect(find.text(kSheetNothingDueLine), findsOneWidget);
    });
  });

  group('Review these', () {
    testWidgets("opens practice over the lesson's due items only",
        (tester) async {
      final sheets = await loadSheets(tester);
      final lesson = sheetOf(sheets, 'L26').lessons.first;
      final ids = [for (final i in lesson.items) i.id];
      expect(ids.length, greaterThan(1), reason: 'the lesson has items');
      final store = JpStoreMemory();
      final now = at(day0).toUtc();
      await store.appendSeed(ids[0], day0, atUtc: now);
      await store.appendSeed(ids[1], day0 + 3, atUtc: now);
      await pumpStudyScreen(
          tester,
          SheetLessonPage(
              lessonId: lesson.id,
              store: store,
              sheets: sheets,
              catalog: catalog,
              clock: clock,
              probeBuilder: fakeProbe));
      await settle(tester);

      expect(find.text(sheetDueTodayLine(1)), findsOneWidget);
      await tapAndSettle(tester, partRow(SheetLessonPart.review));

      final practice = tester
          .widget<PracticeSessionWidget>(find.byType(PracticeSessionWidget));
      expect([for (final i in practice.items) i.id], [ids[0]]);
    });

    test('the due ids: schedule first, else the earliest seed, soonest first',
        () {
      final lesson = Lesson(
        sheetId: 'L09',
        number: 1,
        items: const [
          LessonItem(id: 'a', kind: LessonItemKind.word, label: 'a'),
          LessonItem(id: 'b', kind: LessonItemKind.word, label: 'b'),
          LessonItem(id: 'c', kind: LessonItemKind.word, label: 'c'),
          LessonItem(id: 'd', kind: LessonItemKind.word, label: 'd'),
          LessonItem(id: 'a', kind: LessonItemKind.word, label: 'a'),
        ],
        tries: const [],
        minutes: 1,
      );
      final now = DateTime.utc(2026);
      final due = sheetLessonDueIds(
        lesson,
        srs: {
          'c': const SrsState(
              stability: 1,
              difficulty: 5,
              lastReviewDay: 4,
              dueDay: 5,
              interval: 1)
        },
        seeds: [
          SeedEvent(itemId: 'a', dueDay: 9, atUtc: now),
          SeedEvent(itemId: 'b', dueDay: 4, atUtc: now),
          SeedEvent(itemId: 'b', dueDay: 2, atUtc: now),
          SeedEvent(itemId: 'c', dueDay: 1, atUtc: now),
          SeedEvent(itemId: 'd', dueDay: 1, atUtc: now),
        ],
        today: 6,
        known: (id) => id != 'd',
      );
      // a is due on 9, after today; d is unknown; c follows its schedule, not its seed.
      expect(due, ['b', 'c']);
    });
  });

  testWidgets("the item rows list the lesson's items", (tester) async {
    final sheets = await loadSheets(tester);
    final lesson = sheetOf(sheets, 'L26').lessons.first;
    await pumpStudyScreen(
        tester,
        SheetLessonPage(
            lessonId: lesson.id,
            store: JpStoreMemory(),
            sheets: sheets,
            catalog: catalog,
            clock: clock));
    await settle(tester);

    expect(find.text(kSheetLessonItemsHeading), findsOneWidget);
    for (final item in lesson.items) {
      final row = find.byKey(sheetLessonItemKey(item.id));
      expect(row, findsOneWidget, reason: item.id);
      expect(find.descendant(of: row, matching: find.text(item.listLabel)),
          findsOneWidget);
    }
  });

  group(
      'the page title of sibling pages of one upload '
      '(Phase 5 Checkpoint ruling, fork A)', () {
    Lesson one(String sheet) => Lesson(
        sheetId: sheet,
        number: 1,
        items: const [],
        tries: const [],
        minutes: 1);
    const snack = SheetSkill(id: 'sheet:u1', title: 'Snack menu');
    LessonSheet page(String id, {String title = '', bool lessons = true}) =>
        LessonSheet(
            id: id,
            number: null,
            title: title,
            own: true,
            sheetSkill: snack,
            lessons: lessons ? [one(id)] : const []);

    test('two pages that read one name add their place in the whole upload',
        () {
      // u1b holds no lesson: it counts toward the place, and shows no title.
      final sheets = [page('u1a'), page('u1b', lessons: false), page('u1c')];
      expect(sheetLessonPageName(sheets[0], sheets), 'Snack menu, page 1');
      expect(sheetLessonPageName(sheets[2], sheets), 'Snack menu, page 3');
    });

    test('equal titles collide the same way, distinct ones do not', () {
      final same = [page('u1a', title: 'Menu'), page('u1b', title: 'Menu')];
      expect(sheetLessonPageName(same[1], same), 'Menu, page 2');
      final distinct = [page('u1a', title: 'Menu'), page('u1b')];
      expect(sheetLessonPageName(distinct[0], distinct), 'Menu');
      expect(sheetLessonPageName(distinct[1], distinct), 'Snack menu');
      // A page with no sibling that holds a lesson reads its title alone.
      final alone = [page('u1a'), page('u1b', lessons: false)];
      expect(sheetLessonPageName(alone[0], alone), 'Snack menu');
      expect(sheetLessonPageName(alone[0], null), 'Snack menu');
    });

    testWidgets('the page title reads the page position', (tester) async {
      final sheets = [...await loadSheets(tester), page('u1a'), page('u1b')];
      await pumpStudyScreen(
          tester,
          SheetLessonPage(
              lessonId: 'u1b.1',
              store: JpStoreMemory(),
              sheets: sheets,
              catalog: catalog,
              clock: clock,
              probeBuilder: fakeProbe));
      await settle(tester);
      expect(find.text('Snack menu, page 2 · Lesson 1'), findsOneWidget);
      expect(find.text('Snack menu · Lesson 1'), findsNothing);
    });
  });

  testWidgets('a lesson id the course does not hold says so (S4)',
      (tester) async {
    final sheets = await loadSheets(tester);
    final capture = ReportCapture();
    await pumpStudyScreen(
        tester,
        SheetLessonPage(
            lessonId: 'L99.9',
            store: JpStoreMemory(),
            sheets: sheets,
            catalog: catalog,
            clock: clock));
    await settle(tester);
    final reports = capture.stop();

    expect(find.textContaining(kLessonNotOpened), findsOneWidget);
    expect(reports, isNotEmpty);
  });

  group('the route (nav.dart and its adopted-files row)', () {
    test('nav.dart registers the sheet lesson route with its lesson parameter',
        () {
      final nav = File('lib/flutter_flow/nav/nav.dart').readAsStringSync();
      expect(SheetLessonPage.routePath, '/quietRoomSheetLesson');
      expect(nav, contains('name: SheetLessonPage.routeName,'));
      expect(nav, contains('path: SheetLessonPage.routePath,'));
      expect(
          nav,
          matches(RegExp(r'SheetLessonPage\(\s+lessonId: params\.getParam\('
              r'kLessonParam, ParamType\.String\)')));
    });

    test('the nav.dart row names the sheet lesson route', () {
      final row = File('docs/architecture/adopted-files.md')
          .readAsLinesSync()
          .firstWhere(
              (l) => l.startsWith('| `lib/flutter_flow/nav/nav.dart` |'));
      expect(row,
          contains('registers the sheet lesson route `/quietRoomSheetLesson`'));
      expect(
          row,
          contains('A regenerate would also drop the sheet lesson route, so a '
              'web reload or link to `/quietRoomSheetLesson` would open the '
              'error page.'));
    });
  });
}
