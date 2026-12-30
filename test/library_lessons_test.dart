// Library > Lessons manages sheets (plan 2026-12-26-two-trees-and-design-gaps, Task 4.1, #572,
// #573, D14, PIN-14, End state 11).
//
// The Lessons chip lists each sheet with its lessons, a Studied switch and a menu, and links
// to the Goals tab. Add a sheet sits at the top at every count (#572). Each sheet's header
// names its source file and the day it was added, such as "number.pdf · today" (#573). The
// upload saves the first picked file's name on the material, and the ready sheet read carries
// it with the add time, so the header reads them from the account. When two or more shown
// pages come from one upload, each header ends with its place, such as
// "number.pdf · today · page 2".
//
// The carried defect of Task 3.1 (Phase 3 ask ruled 2026-12-29, fork B): Home's no-sheet
// line says Add a sheet, but with no active goal its tap opened the Goals tab, which has no Add
// a sheet. It now opens Library > Lessons, where Add a sheet sits. With a goal it still opens
// the main goal's Little tree.

import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart'
    show FixedClock;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/quiet_room/course_source_firebase.dart'
    show ReadySheets, debugReadySheetLeanOverride, sheetLeanPath;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets, withReadySheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/materials.dart'
    show kSheetReady, kSheetSourceNameField;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart'
    show QuietRoomTab;
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show SheetUploadPage, kSheetPickLabel;
import 'package:habit_craft/quiet_room/sheets/sheet_list_widget.dart';
import 'package:habit_craft/quiet_room/sheets/sheet_upload.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart'
    show ItemStage, LessonPill;
import 'package:habit_craft/quiet_room/tree/lesson_pill.dart'
    show lessonPillLabelsOf;
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show sheetBranchTitle;

import 'course_fixture.dart' show FixtureCourseSource;
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;
import 'library_tree_test.dart' show preloadCourse, settle;

/// 10:00 local on 2026-12-29, the day the headers name "today" from.
final DateTime _now = DateTime(2026, 12, 29, 10);

const String _ownId = 'mine';

/// The course sheets of the test course, read outside the test's fake zone.
Future<List<LessonSheet>> _courseSheets(WidgetTester tester) async {
  await preloadCourse(tester);
  return (await tester.runAsync(courseLessonSheets))!;
}

/// The first numbered course sheet with lessons, which carries a Studied switch.
LessonSheet _courseSheet(List<LessonSheet> sheets) =>
    sheets.firstWhere((s) => s.number != null && s.lessons.isNotEmpty);

/// An own sheet added at [_now] from `number.pdf`, holding the lessons of the last course
/// sheet with lessons, so its rows have real items.
LessonSheet _ownSheet(List<LessonSheet> sheets) {
  final donor = sheets.lastWhere((s) => s.lessons.isNotEmpty);
  return LessonSheet(
    id: _ownId,
    number: null,
    title: 'Counting things',
    lessons: donor.lessons,
    own: true,
    sourceName: 'number.pdf',
    addedAt: _now.toUtc(),
  );
}

/// The routes the Library's Goals links reach, by name, as they open.
typedef _Opened = List<String>;

/// Pumps the Library under a router with a Goals tab stub, on [sheets], and returns the
/// list each stub appends its route name to.
Future<_Opened> _pumpLibrary(
    WidgetTester tester, List<LessonSheet> sheets) async {
  final opened = <String>[];
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => QuietRoomLibraryWidget(
        articles: Stream<List<ArticlesRecord>>.value(const []),
        loadSheets: () async => sheets,
        goals: const EmptyGoalSource(),
        uploadReady: false,
        clock: FixedClock(_now),
      ),
    ),
    GoRoute(
      name: QuietRoomTab.goals.routeName,
      path: '/${QuietRoomTab.goals.routeName}',
      builder: (_, __) {
        opened.add(QuietRoomTab.goals.routeName);
        return const Scaffold(body: Text('opened goals'));
      },
    ),
  ]);
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  return opened;
}

Finder _in(Key group, Finder matching) =>
    find.descendant(of: find.byKey(group), matching: matching);

const _big = BigGoal(
  id: 'big',
  why: 'to travel',
  endState: 'Order in a cafe in Japanese',
  startDay: 0,
  dueDay: 1000,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

const GoalSource _withGoal =
    _FixedGoals(GoalSnapshot(bigGoals: [_big], smallGoals: []));

Uint8List _encode(Object doc) =>
    Uint8List.fromList(utf8.encode(json.encode(doc)));

Map<String, Object?> _lean(String id) => {
      'sheets': [
        {
          'id': id,
          'title': 'Counting things',
          'items': [
            {'kind': 'vocabulary', 'surface': '一つ', 'kana': 'ひとつ', 'en': 'one'},
            {'kind': 'vocabulary', 'surface': '二つ', 'kana': 'ふたつ', 'en': 'two'},
          ],
          'examples': [
            {'text': '一つ ください。', 'en': 'One, please.'},
          ],
        },
      ],
    };

void main() {
  setUpAll(holdHttpRequests);

  group('the header line (PIN-14)', () {
    test('names the day: today, yesterday, a date this year, an older date',
        () {
      expect(sheetDateLabel(DateTime(2026, 12, 29, 0, 5), _now), 'today');
      expect(sheetDateLabel(DateTime(2026, 12, 28, 23, 50), _now), 'yesterday');
      expect(sheetDateLabel(DateTime(2026, 12, 23, 9), _now), 'Dec 23');
      expect(sheetDateLabel(DateTime(2026, 1, 2), _now), 'Jan 2');
      expect(sheetDateLabel(DateTime(2025, 12, 23), _now), 'Dec 23, 2025');
      expect(sheetDateLabel(_now.toUtc(), _now), 'today',
          reason: 'a UTC add time reads on the local calendar');
    });

    test('an own sheet reads its source file and day, a course sheet its title',
        () {
      const lessons = <Lesson>[];
      final own = LessonSheet(
          id: 's1',
          number: null,
          title: 'Counting things',
          lessons: lessons,
          own: true,
          sourceName: 'number.pdf',
          addedAt: _now.toUtc());
      expect(sheetSourceLine(own, _now), 'number.pdf · today');

      final unnamed = LessonSheet(
          id: 's2',
          number: null,
          title: 'Counting things',
          lessons: lessons,
          own: true,
          addedAt: DateTime(2026, 12, 23, 9).toUtc());
      expect(sheetSourceLine(unnamed, _now), 'Counting things · Dec 23',
          reason: 'an upload that saved no file name reads its title');

      const undated = LessonSheet(
          id: 's3',
          number: null,
          title: '',
          lessons: lessons,
          own: true,
          sourceName: 'cafe.png');
      expect(sheetSourceLine(undated, _now), 'cafe.png');

      const course =
          LessonSheet(id: 'L02', number: 2, title: '', lessons: lessons);
      expect(sheetSourceLine(course, _now), sheetBranchTitle(course));
    });
  });

  group('the sheet list', () {
    testWidgets(
        'lists each sheet with its header, lessons, Studied switch and menu, '
        'under Add a sheet and the Goals link', (tester) async {
      final course = await _courseSheets(tester);
      final courseSheet = _courseSheet(course);
      final own = _ownSheet(course);
      await _pumpLibrary(tester, [courseSheet, own]);

      final add = find.byKey(const ValueKey('sheets-add'));
      expect(add, findsOneWidget);
      expect(find.byKey(kSheetListGoalsLinkKey), findsOneWidget);

      expect(_in(sheetHeaderKey(_ownId), find.text('number.pdf · today')),
          findsOneWidget,
          reason: 'the own sheet names its source file and the day');
      expect(
          _in(sheetHeaderKey(courseSheet.id),
              find.text(sheetBranchTitle(courseSheet))),
          findsOneWidget,
          reason: 'a course sheet has no file, so it names its title');

      for (final sheet in [courseSheet, own]) {
        for (final lesson in sheet.lessons) {
          expect(
              _in(sheetGroupKey(sheet.id),
                  find.byKey(libraryLessonRowKey(lesson.id))),
              findsOneWidget,
              reason: '${lesson.id} sits in its sheet ${sheet.id}');
        }
        expect(_in(sheetGroupKey(sheet.id), find.byKey(sheetMenuKey(sheet.id))),
            findsOneWidget,
            reason: '${sheet.id} has its menu');
      }
      expect(
          _in(sheetGroupKey(courseSheet.id),
              find.byKey(libraryStudiedRowKey(courseSheet.id))),
          findsOneWidget,
          reason: 'the course sheet ends with its Studied switch');

      final addTop = tester.getRect(add).top;
      final linkTop = tester.getRect(find.byKey(kSheetListGoalsLinkKey)).top;
      final firstHeader =
          tester.getRect(find.byKey(sheetHeaderKey(courseSheet.id))).top;
      expect(addTop, lessThan(linkTop));
      expect(linkTop, lessThan(firstHeader));
      final lastRow = tester
          .getRect(find.byKey(libraryLessonRowKey(courseSheet.lessons.last.id)))
          .top;
      final studied =
          tester.getRect(find.byKey(libraryStudiedRowKey(courseSheet.id))).top;
      expect(studied, greaterThan(lastRow),
          reason: "the Studied switch follows the sheet's lessons");
    });

    testWidgets('Add a sheet sits at the top with no sheet too',
        (tester) async {
      await preloadCourse(tester);
      await _pumpLibrary(tester, const []);
      expect(find.byKey(const ValueKey('sheets-add')), findsOneWidget);
      expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
      expect(find.byKey(kSheetListGoalsLinkKey), findsOneWidget);
    });

    testWidgets("a sheet menu's See on Goals opens the Goals tab",
        (tester) async {
      final course = await _courseSheets(tester);
      final opened = await _pumpLibrary(tester, [_ownSheet(course)]);
      await tester.tap(find.byKey(sheetMenuKey(_ownId)));
      await tester.pumpAndSettle();
      expect(find.text(kSheetMenuGoalsLabel), findsOneWidget);
      await tester.tap(find.text(kSheetMenuGoalsLabel));
      await settle(tester);
      expect(opened, [QuietRoomTab.goals.routeName]);
      expect(find.text('opened goals'), findsOneWidget);
    });

    testWidgets('the page links to the Goals tab', (tester) async {
      final course = await _courseSheets(tester);
      final opened = await _pumpLibrary(tester, [_courseSheet(course)]);
      await tester.tap(find.byKey(kSheetListGoalsLinkKey));
      await settle(tester);
      expect(opened, [QuietRoomTab.goals.routeName]);
    });
  });

  group('the source file reaches the header', () {
    testWidgets('the upload saves the first picked file name on the material',
        (tester) async {
      final firestore = FakeFirebaseFirestore();
      final uploader = SheetUploader(
        uid: 'u1',
        firestore: firestore,
        putPage: (path, bytes, type) async {},
        pick: () async => [
          SheetFile(name: 'number.pdf', bytes: Uint8List.fromList([1, 2, 3])),
          SheetFile(name: 'page2.png', bytes: Uint8List.fromList([4, 5])),
        ],
        now: () => _now.toUtc(),
      );
      await tester
          .pumpWidget(MaterialApp(home: SheetUploadPage(uploader: uploader)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(kSheetPickLabel));
      await tester.pumpAndSettle();

      final docs =
          (await firestore.collection('users/u1/jp_materials').get()).docs;
      expect(docs, hasLength(1));
      expect(docs.single.data()[kSheetSourceNameField], 'number.pdf');

      await uploader.retry(docs.single.id);
      final again =
          (await firestore.doc('users/u1/jp_materials/${docs.single.id}').get())
              .data();
      expect(again?[kSheetSourceNameField], 'number.pdf',
          reason: 'Try again keeps the source file name');
    });

    test('a ready sheet carries its source file name and add time', () async {
      final firestore = FakeFirebaseFirestore();
      final files = {sheetLeanPath('u1', 'm1'): _encode(_lean('m1'))};
      final added = DateTime.utc(2026, 12, 29, 9);
      await firestore.doc('users/u1/jp_materials/m1').set({
        'kind': 'sheet',
        'status': kSheetReady,
        'addedAt': added,
        kSheetSourceNameField: 'number.pdf',
      });
      final ready = ReadySheets(
          uid: 'u1', firestore: firestore, read: (path) async => files[path]);
      final sheets =
          await withReadySheets(() async => const [], ready: ready.sheets);
      final own = sheets.single;
      expect(own.own, isTrue);
      expect(own.sourceName, 'number.pdf');
      expect(own.addedAt, added);
      expect(sheetSourceLine(own, _now), 'number.pdf · today');
    });

    // The carried defect of Task 4.1: every page of one upload copies the material's source
    // name and add time, so each page's header read the same "number.pdf · today". A page
    // that shares its source with another shown page now names its place in the upload.
    testWidgets(
        'the pages of one upload name their page, so the headers differ',
        (tester) async {
      await preloadCourse(tester);
      final firestore = FakeFirebaseFirestore();
      final lean = _lean('m1');
      final page2 = {
        ...(lean['sheets']! as List).single as Map<String, Object?>,
        'id': 'm1-p2',
        'title': 'More counting',
      };
      final files = {
        sheetLeanPath('u1', 'm1'): _encode({
          'sheets': [...lean['sheets']! as List, page2],
        }),
      };
      final sheets = (await tester.runAsync(() async {
        await firestore.doc('users/u1/jp_materials/m1').set({
          'kind': 'sheet',
          'status': kSheetReady,
          'addedAt': _now.toUtc(),
          kSheetSourceNameField: 'number.pdf',
        });
        final ready = ReadySheets(
            uid: 'u1', firestore: firestore, read: (path) async => files[path]);
        return withReadySheets(() async => const [], ready: ready.sheets);
      }))!;
      expect(sheets.map((s) => s.id), ['m1', 'm1-p2'],
          reason: 'one material with two lean pages makes two sheets');
      expect(sheets.map((s) => sheetSourceLine(s, _now)).toSet(),
          {'number.pdf · today'},
          reason: 'both pages copy the material source name and add time');

      await _pumpLibrary(tester, sheets);
      final first =
          _in(sheetHeaderKey('m1'), find.text('number.pdf · today · page 1'));
      final second = _in(
          sheetHeaderKey('m1-p2'), find.text('number.pdf · today · page 2'));
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      expect(tester.widget<Text>(first).data,
          isNot(tester.widget<Text>(second).data),
          reason: 'the learner can tell the two groups apart');
      for (final id in ['m1', 'm1-p2']) {
        expect(_in(sheetGroupKey(id), find.byKey(sheetMenuKey(id))),
            findsOneWidget,
            reason: 'each page keeps its own group and menu');
      }
    });

    test('a page number shows only when two shown sheets share a source', () {
      const skill = SheetSkill(id: 'sheet-skill-m1', title: 'Counting');
      const other = SheetSkill(id: 'sheet-skill-m2', title: 'Cafe');
      const lessons = [
        Lesson(sheetId: 'x', number: 1, items: [], tries: [], minutes: 1),
      ];
      LessonSheet page(String id, SheetSkill? s, {bool empty = false}) =>
          LessonSheet(
              id: id,
              number: null,
              title: id,
              lessons: empty ? const [] : lessons,
              own: true,
              sheetSkill: s);
      expect(
          sheetPageNumbers([
            page('a', skill),
            page('b', other),
            page('c', skill),
            page('d', null),
            page('e', null),
            page('f', other, empty: true),
          ]),
          {'a': 1, 'c': 2},
          reason: 'm2 shows one page, and a sheet with no skill has no source');
      expect(
          sheetPageNumbers([
            page('g', skill, empty: true),
            page('h', skill),
            page('i', skill),
          ]),
          {'h': 2, 'i': 3},
          reason: 'a page with no lesson keeps its place in the upload');
      expect(
          sheetPageNumbers([
            page('j', skill),
            page('k', skill, empty: true),
            page('l', skill),
          ]),
          {'j': 1, 'l': 3},
          reason: 'a hidden middle page keeps the later page at its place');
      expect(
          sheetPageNumbers([
            page('m', skill, empty: true),
            page('n', skill),
          ]),
          isEmpty,
          reason: 'one shown page beside a hidden page takes no number');
    });

    test('Library page numbers match the Little tree pill labels', () {
      const skill = SheetSkill(id: 'sheet-skill-m1', title: 'Counting');
      LessonSheet page(String id, {bool empty = false}) => LessonSheet(
          id: id,
          number: null,
          title: 'Counting',
          lessons: empty
              ? const []
              : [
                  Lesson(
                      sheetId: id, number: 1, items: [], tries: [], minutes: 1),
                ],
          own: true,
          sheetSkill: skill);
      final sheets = [page('g', empty: true), page('h'), page('i')];
      final pills = [
        for (final s in sheets)
          for (final l in s.lessons)
            LessonPill(lesson: l, items: const [], firstRunDone: false),
      ];
      final labels = lessonPillLabelsOf(pills, sheets);
      final numbers = sheetPageNumbers(sheets);
      for (final s in sheets.where((s) => s.lessons.isNotEmpty)) {
        expect(labels[s.lessons.single.id], contains('page ${numbers[s.id]}'),
            reason: 'one page reads one number on both screens');
      }
    });
  });

  group(
      "Home's no-sheet line (carried defect of Task 3.1, Phase 3 ask, fork B)",
      () {
    HomeLesson noSheet() => HomeLesson(
        sheets: const [],
        unfinished: const [],
        garden: {for (final s in ItemStage.values) s: 0});

    testWidgets('a tap on the no-sheet line calls its own opener',
        (tester) async {
      var noSheetTaps = 0;
      var treeTaps = 0;
      await pumpStudyScreen(
          tester,
          TonightCard(
            launch: null,
            homeLesson: noSheet(),
            onOpenLesson: (_) {},
            onOpenTree: () => treeTaps++,
            onOpenNoSheet: () => noSheetTaps++,
          ));
      expect(find.text(kHomeLessonNoSheet), findsOneWidget,
          reason: 'the line keeps its wording');
      await tester.tap(find.byKey(const ValueKey('home-lesson-card')));
      await tester.pump();
      expect(noSheetTaps, 1);
      expect(treeTaps, 0);
    });

    /// Pumps a button that runs [openNoSheetFromHome] on [goals] under a router with Library
    /// and goal tree stubs, taps it, and returns the routes opened with their queries.
    Future<List<String>> tapNoSheet(
        WidgetTester tester, GoalSource goals) async {
      final opened = <String>[];
      GoRoute stub(String name) => GoRoute(
            name: name,
            path: '/$name',
            builder: (_, state) {
              opened.add([name, ...state.uri.queryParameters.values].join(' '));
              return Scaffold(body: Text('opened $name'));
            },
          );
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (context, __) => Scaffold(
            body: TextButton(
              onPressed: () => openNoSheetFromHome(context, goals: goals),
              child: const Text('no-sheet line'),
            ),
          ),
        ),
        stub(QuietRoomTab.library.routeName),
        stub(QuietRoomTab.goals.routeName),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await tester.tap(find.text('no-sheet line'));
      await settle(tester);
      return opened;
    }

    testWidgets('with no active goal it opens Library > Lessons, not Goals',
        (tester) async {
      final opened = await tapNoSheet(tester, const EmptyGoalSource());
      expect(opened, [QuietRoomTab.library.routeName],
          reason:
              'Library > Lessons holds Add a sheet; the Goals tab has none');
    });

    // TonightPanel joins the card to its opener (`onOpenNoSheet` in TonightPanelState). The
    // card falls back to onOpenTree when no opener is passed, so this test fails if the panel
    // drops it: the tap would open Goals.
    testWidgets(
        'on Today, the no-sheet line of a course with no lesson opens the Library',
        (tester) async {
      // A course whose lean file holds no sheet, and no ready sheet of the learner's own.
      LessonCatalog.useSourceForTest(const FixtureCourseSource(
          files: {kCourseLeanFile: '{"sheets": []}'}));
      debugReadySheetLeanOverride = () async => const [];
      addTearDown(() {
        debugReadySheetLeanOverride = null;
        LessonCatalog.useSourceForTest(const FixtureCourseSource());
      });
      final store = (await tester.runAsync(() async {
        final s = JpStoreMemory(clock: () => _now.toUtc());
        await s.putMeta(kSeedFlag, _now.toUtc().toIso8601String());
        return s;
      }))!;
      final opened = <String>[];
      GoRoute stub(String name) => GoRoute(
            name: name,
            path: '/$name',
            builder: (_, __) {
              opened.add(name);
              return Scaffold(body: Text('opened $name'));
            },
          );
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: ListView(children: [
              TonightPanel(
                  store: store,
                  clock: FixedClock(_now),
                  goals: const EmptyGoalSource()),
            ]),
          ),
        ),
        stub(QuietRoomTab.library.routeName),
        stub(QuietRoomTab.goals.routeName),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      expect(find.text(kHomeLessonNoSheet), findsOneWidget,
          reason:
              'the course holds no lesson, so the card shows the no-sheet line');

      await tester.tap(find.byKey(const ValueKey('home-lesson-card')));
      await settle(tester);
      expect(opened, [QuietRoomTab.library.routeName]);
    });

    testWidgets("with a goal it still opens the main goal's Little tree",
        (tester) async {
      final opened = await tapNoSheet(tester, _withGoal);
      expect(opened, ['${QuietRoomTab.goals.routeName} ${_big.id}']);
    });

    testWidgets('with no router and no goal it pushes the Library',
        (tester) async {
      await preloadCourse(tester);
      await pumpStudyScreen(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  openNoSheetFromHome(context, goals: const EmptyGoalSource()),
              child: const Text('no-sheet line'),
            ),
          ));
      await tester.tap(find.text('no-sheet line'));
      await settle(tester);
      expect(find.byType(QuietRoomLibraryWidget), findsOneWidget);
      expect(find.byKey(kLibraryLessonsTabKey), findsOneWidget,
          reason: 'the Library opens on Lessons');
    });
  });
}
