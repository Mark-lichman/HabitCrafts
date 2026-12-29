// The Library's sheets and their Studied switches (plan 2026-12-16-lessons-and-learning-tree,
// Task 12, D13, D14, End state 8; plan 2026-12-26, Task 3.1, #638).
//
// The Sheets tab is gone (PIN-13). The Library's old tree view is retired too (plan
// 2026-12-26, Task 3.1), so Lessons is the Library's first chip. The Lessons chip lists the
// sheet lessons, with no vocabulary card and no lesson path link (its Week rows are gone: plan
// 2026-12-16-sheet-upload-and-extraction, Task 10, test/library_week_rows_test.dart). The
// Library has no search box of its own: its Search chip holds the topic search
// (test/library_hub_test.dart). Each course sheet in Lessons carries its Studied switch under
// its lessons, and a change shows a one-line preview of what moves and waits for a confirm
// before it writes (PIN-14). An account with no material sees an empty Lessons view with Add a
// sheet, not an error (#426 finding 4). A new course upload seen while the Library is open
// reloads the Lessons view.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart'
    show JpEvent, JpEventKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore, sharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show SeedLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart'
    show EmptyGoalSource;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart'
    show lessonPillLabel;
import 'package:habit_craft/quiet_room/sheets/sheet_job_widget.dart'
    show kAddASheet;
import 'package:habit_craft/quiet_room/tree/tree_labels.dart'
    show sheetBranchTitle;
import 'package:shared_preferences/shared_preferences.dart';

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;

/// The label of the retired Library tree view, built from parts. Task 5.1 (plan 2026-12-26,
/// PIN-20) renamed the tree label it shared to the Little tree.
const String _retiredTreeLabel = 'Your' ' tree';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammar = _read('test/fixtures/course/jp_grammar.json');
final lessons = _read('test/fixtures/course/jp_lessons.json');
final catalog = ItemCatalog.fromDocs(grammar, lessons);

/// Reads the test course outside the test's fake async zone (see library_lessons_open_test).
Future<void> preloadCourse(WidgetTester tester) => tester.runAsync(() async {
      await LessonCatalog.lessons();
      await LessonCatalog.grammar();
      await ItemCatalog.load();
    });

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

QuietRoomLibraryWidget library() => QuietRoomLibraryWidget(
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

/// Taps the Lessons chip, which also reads the lessons again.
Future<void> openLessons(WidgetTester tester) async {
  await tester.tap(find.byKey(kLibraryLessonsTabKey));
  await settle(tester);
}

/// The Studied row of course sheet [sheetId] in the Lessons view.
Finder studiedRow(String sheetId) => find.byKey(libraryStudiedRowKey(sheetId));

/// The store the Library reads: the shared one pumpStudyScreen set.
Future<JpStore> libraryStore(WidgetTester tester) async =>
    (await tester.runAsync(sharedJpStore))!;

/// The notice of what a sheet change moves, from the pure rule, for a store with no item
/// progress.
String expectedNotice(SeedLessons before, int lesson, bool on) {
  Set<int> moved(Set<int> held) =>
      on ? {...held, lesson} : ({...held}..remove(lesson));
  final kinds = {
    for (final s in studiedSheetsOf(catalog))
      if (s.lesson == lesson) s.kind
  };
  final after = SeedLessons(
    wordLessons: kinds.contains(StudiedKind.words)
        ? moved(before.wordLessons)
        : before.wordLessons,
    grammarLessons: kinds.contains(StudiedKind.grammar)
        ? moved(before.grammarLessons)
        : before.grammarLessons,
  );
  return studiedMoveNotice(studiedMove(
      items: catalog.items, before: before, after: after, statuses: const {}));
}

/// A course source with no course and no material: every file fails as the account
/// source fails for such an account.
class NoMaterialSource implements CourseSource {
  const NoMaterialSource();

  @override
  Object? get owner => 'no-material';

  @override
  Future<String> readFile(String name) =>
      Future<String>.error(const CourseNoMaterial());

  @override
  ImageProvider picture(String file) => TestCoursePicture(file);
}

/// A course source whose every file fails for a reason other than missing material.
class BrokenCourseSource implements CourseSource {
  const BrokenCourseSource();

  @override
  Object? get owner => 'broken';

  @override
  Future<String> readFile(String name) =>
      Future<String>.error(StateError('course read failed'));

  @override
  ImageProvider picture(String file) => TestCoursePicture(file);
}

/// The reason the Library reports a Lessons read that failed. A literal, so a reworded
/// reason fails here, not silently.
const String lessonsReason = 'library: could not load the lessons';

/// A memory store whose next studied read waits for [gate], so a test can finish a later
/// read first.
class GatedStudiedStore extends JpStoreMemory {
  Completer<void>? gate;

  @override
  Future<List<JpEvent>> eventsOfKind(JpEventKind kind) async {
    final wait = gate;
    if (kind == JpEventKind.studied && wait != null) {
      gate = null;
      await wait.future;
    }
    return super.eventsOfKind(kind);
  }
}

/// Hosts one unkeyed [SheetStudiedSwitch], so a new [lesson] reuses its State.
Widget hostSwitch(int lesson, JpStore store) => MaterialApp(
      home: Scaffold(
        body: SheetStudiedSwitch(
            lesson: lesson,
            store: store,
            catalog: catalog,
            goals: const EmptyGoalSource()),
      ),
    );

/// The made-up course that the test can replace with a new upload: [upload] swaps the
/// served files and emits on [changes], as the account source does for a new manifest.
class UploadingCourseSource implements CourseSource, CourseChanges {
  CourseSource _served = const FixtureCourseSource();
  final StreamController<void> _changes = StreamController<void>.broadcast();

  void upload(CourseSource next) {
    _served = next;
    _changes.add(null);
  }

  Future<void> close() => _changes.close();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  void watch() {}

  @override
  Object? get owner => 'uploading';

  @override
  Future<String> readFile(String name) => _served.readFile(name);

  @override
  ImageProvider picture(String file) => _served.picture(file);
}

/// The made-up words file without lesson [n], so its word-only sheet drops out.
String wordsWithout(int n) => json.encode({
      ...lessons,
      'lessons': [
        for (final l in lessons['lessons'] as List)
          if ((l as Map)['lesson'] != n) l
      ],
    });

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('the Lessons view reloads when a new course upload lands',
      (tester) async {
    final source = UploadingCourseSource();
    // The catalog listens to the source in the zone that sets it. Outside the fake async
    // zone, the read the upload starts completes for preloadCourse below.
    await tester.runAsync(() async => LessonCatalog.useSourceForTest(source));
    addTearDown(() {
      LessonCatalog.useSourceForTest(const FixtureCourseSource());
      source.close();
    });
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    // 第2課 is a word-only sheet, so the upload without its words drops its rows.
    final dropped = studiedRow('L02');
    expect(dropped, findsOneWidget);
    expect(studiedRow('L30'), findsOneWidget);

    await tester.runAsync(() async {
      source.upload(
          FixtureCourseSource(files: {kCourseLessonsFile: wordsWithout(2)}));
      await Future<void>.delayed(Duration.zero);
    });
    await preloadCourse(tester);
    await settle(tester);

    expect(dropped, findsNothing,
        reason: 'the Lessons view reads the new upload with no restart');
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    expect(sheets.map((s) => s.id), isNot(contains('L02')));
    for (final s in sheets) {
      if (s.lessons.isEmpty) continue;
      expect(studiedRow(s.id), findsOneWidget,
          reason: 'the Studied row of ${s.id} follows the new course');
    }
  });

  testWidgets(
      'the Library has no Sheets tab and no tree chip, and each sheet in Lessons '
      'carries its Studied switch', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(find.text('Sheets'), findsNothing);
    expect(LibraryChip.values,
        [LibraryChip.lessons, LibraryChip.search, LibraryChip.resources]);
    for (final c in LibraryChip.values) {
      expect(
          find.descendant(
              of: find.byKey(libraryChipKey(c)),
              matching: find.text(_retiredTreeLabel)),
          findsNothing,
          reason: 'no chip opens the retired tree view');
    }
    expect(find.byType(StudiedSheetsList), findsNothing);
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    expect(sheets, isNotEmpty);
    for (final s in sheets) {
      if (s.lessons.isEmpty || s.number == null) continue;
      expect(
          find.descendant(
              of: studiedRow(s.id),
              matching: find.byKey(sheetStudiedSwitchKey(s.number!))),
          findsOneWidget,
          reason: 'one Studied switch for sheet ${s.id}');
    }
    expect(find.text(kLibraryLessonsNotLoaded), findsNothing);
  });

  testWidgets('the Library opens on Lessons, with no search box of its own',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(find.byType(LibraryLessonsView), findsOneWidget,
        reason: 'Lessons is the first chip');
    expect(find.byType(TextField), findsNothing,
        reason: 'the old search box is gone; the Search chip holds the search');

    await openLessons(tester);
    expect(find.byType(TextField), findsNothing,
        reason: 'the Lessons chip has no search box either');
  });

  testWidgets(
      'the Lessons chip lists each sheet\'s lessons, with no vocabulary card, '
      'no lesson path link and no Week rows', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);

    expect(find.textContaining('Week'), findsNothing);
    expect(find.text('Japanese vocabulary'), findsNothing);
    expect(find.text('Every lesson in your course, in order'), findsNothing);
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    for (final s in sheets) {
      for (final l in s.lessons) {
        expect(
            find.descendant(
                of: find.byKey(libraryLessonRowKey(l.id)),
                matching: find
                    .text(lessonPillLabel(l, sheetTitle: sheetBranchTitle(s)))),
            findsOneWidget,
            reason: 'the row of ${l.id} names its sheet and its number');
      }
    }
    expect(sheets.expand((s) => s.lessons), isNotEmpty);
  });

  testWidgets(
      'a sheet\'s Studied switch shows a preview line and writes only on Confirm',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    final store = await libraryStore(tester);
    await settle(tester);
    await openLessons(tester);

    // 第30課 has a word list and grammar, so its one switch covers both.
    final key = sheetStudiedSwitchKey(30);
    expect(find.descendant(of: studiedRow('L30'), matching: find.byKey(key)),
        findsOneWidget);
    await tester.ensureVisible(find.byKey(key));
    expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);
    final before = (await tester.runAsync(() => studiedLessons(store)))!;
    final preview = expectedNotice(before, 30, true);
    expect(preview, contains('move from new to practice'));

    // Cancel writes nothing.
    await tester.tap(find.byKey(key));
    await settle(tester);
    expect(find.text(kSheetStudiedOnTitle), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(kStudiedPreviewKey)).data, preview);
    await tester.tap(find.byKey(kStudiedCancelKey));
    await settle(tester);
    expect(find.byKey(kStudiedPreviewKey), findsNothing);
    expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);
    expect(
        (await tester.runAsync(() => store.eventsOfKind(JpEventKind.studied)))!,
        isEmpty);

    // Confirm writes the word list and the grammar of 第30課.
    await tester.tap(find.byKey(key));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(kStudiedPreviewKey)).data, preview);
    await tester.tap(find.byKey(kStudiedConfirmKey));
    await settle(tester);
    expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
    final after = (await tester.runAsync(() => studiedLessons(store)))!;
    expect(after.wordLessons, {30});
    expect(after.grammarLessons, {30});
    expect(tester.widget<Text>(find.byKey(sheetStudiedNoticeKey(30))).data,
        preview);

    // Off again: the preview says the items move back to new.
    final back = expectedNotice(after, 30, false);
    expect(back, contains('move from practice to new'));
    await tester.tap(find.byKey(key));
    await settle(tester);
    expect(find.text(kSheetStudiedOffTitle), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(kStudiedPreviewKey)).data, back);
    await tester.tap(find.byKey(kStudiedConfirmKey));
    await settle(tester);
    expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);
    final off = (await tester.runAsync(() => studiedLessons(store)))!;
    expect(off.wordLessons, isEmpty);
    expect(off.grammarLessons, isEmpty);
  });

  testWidgets('a word-only sheet writes only its word list', (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    final store = await libraryStore(tester);
    await settle(tester);
    await openLessons(tester);

    final key = sheetStudiedSwitchKey(2);
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await settle(tester);
    await tester.tap(find.byKey(kStudiedConfirmKey));
    await settle(tester);
    final events =
        (await tester.runAsync(() => store.eventsOfKind(JpEventKind.studied)))!;
    expect(events, hasLength(1));
    final set = (await tester.runAsync(() => studiedLessons(store)))!;
    expect(set.wordLessons, {2});
    expect(set.grammarLessons, isEmpty);
  });

  testWidgets(
      'an account with no material sees an empty Lessons view with Add a sheet, not an '
      'error', (tester) async {
    LessonCatalog.useSourceForTest(const NoMaterialSource());
    addTearDown(
        () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
    // pumpStudyScreen loads the grammar first, which an account with no material lacks.
    SharedPreferences.setMockInitialValues(const {});
    debugSetSharedJpStore(JpStoreMemory());
    addTearDown(() => debugSetSharedJpStore(null));
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final caught = CaughtCapture();
    await tester.pumpWidget(MaterialApp(home: library()));
    await settle(tester);
    await openLessons(tester);

    expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
    expect(find.text(kAddASheet), findsOneWidget);
    expect(find.text(kLibraryLessonsNotLoaded), findsNothing);
    expect(find.text('Could not open the sheets.'), findsNothing);
    expect(caught.stop().where((r) => r.reason == lessonsReason), isEmpty,
        reason: 'no material is a state of the account, not a crash record');
  });

  testWidgets('a Lessons read that fails for another reason is reported',
      (tester) async {
    LessonCatalog.useSourceForTest(const BrokenCourseSource());
    addTearDown(
        () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
    SharedPreferences.setMockInitialValues(const {});
    debugSetSharedJpStore(JpStoreMemory());
    addTearDown(() => debugSetSharedJpStore(null));
    final caught = CaughtCapture();
    await tester.pumpWidget(MaterialApp(home: library()));
    await settle(tester);
    await tester.tap(find.byKey(kLibraryLessonsTabKey));
    await settle(tester);

    expect(find.text(kLibraryLessonsNotLoaded), findsOneWidget);
    final read = caught.stop().where((r) => r.reason == lessonsReason).toList();
    // The read at the Library's start and the read of the Lessons tap each failed, and each
    // failed read is reported (#594).
    expect(read, hasLength(2));
    expect(read.map((r) => r.error), everyElement(isA<StateError>()));
    expect(kLibraryLessonsReason, lessonsReason);
  });

  testWidgets(
      'a reused sheet switch writes the sheet whose preview was confirmed, '
      'and shows the new sheet', (tester) async {
    final store = JpStoreMemory();
    // 第2課 is studied and 第30課 is not, so each sheet shows its own state.
    await tester.runAsync(() => setStudied(store, StudiedKind.words, 2, true));
    var lesson = 30;
    late StateSetter setHost;
    await tester.pumpWidget(StatefulBuilder(builder: (context, set) {
      setHost = set;
      return hostSwitch(lesson, store);
    }));
    await settle(tester);
    expect(tester.widget<Switch>(find.byKey(sheetStudiedSwitchKey(30))).value,
        isFalse);

    await tester.tap(find.byKey(sheetStudiedSwitchKey(30)));
    await settle(tester);
    final before = (await tester.runAsync(() => studiedLessons(store)))!;
    expect(tester.widget<Text>(find.byKey(kStudiedPreviewKey)).data,
        expectedNotice(before, 30, true));

    // The host shows 第2課 while the confirm for 第30課 is open.
    setHost(() => lesson = 2);
    await settle(tester);
    await tester.tap(find.byKey(kStudiedConfirmKey));
    await settle(tester);

    final after = (await tester.runAsync(() => studiedLessons(store)))!;
    expect(after.wordLessons, {2, 30},
        reason: 'the write names the confirmed sheet, 第30課');
    expect(after.grammarLessons, {30});
    expect(tester.widget<Switch>(find.byKey(sheetStudiedSwitchKey(2))).value,
        isTrue,
        reason: 'the reused switch reads 第2課 afresh');
    expect(find.byKey(sheetStudiedNoticeKey(2)), findsNothing,
        reason: 'the notice of 第30課 does not land on 第2課');
  });

  testWidgets(
      'a reused sheet switch shows no confirm for the sheet it left mid-preview',
      (tester) async {
    final store = GatedStudiedStore();
    var lesson = 30;
    late StateSetter setHost;
    await tester.pumpWidget(StatefulBuilder(builder: (context, set) {
      setHost = set;
      return hostSwitch(lesson, store);
    }));
    await settle(tester);

    // The preview read of 第30課 waits while the host moves to 第2課.
    final gate = Completer<void>();
    store.gate = gate;
    await tester.tap(find.byKey(sheetStudiedSwitchKey(30)));
    await tester.pump();
    setHost(() => lesson = 2);
    await settle(tester);
    gate.complete();
    await settle(tester);

    expect(find.byKey(kStudiedPreviewKey), findsNothing,
        reason: 'no confirm for 第30課 opens over the switch of 第2課');
    expect(
        (await tester.runAsync(() => store.eventsOfKind(JpEventKind.studied)))!,
        isEmpty);
    expect(tester.widget<Switch>(find.byKey(sheetStudiedSwitchKey(2))).value,
        isFalse);
  });

  testWidgets('a reused sheet switch drops a read of the sheet it left',
      (tester) async {
    final store = GatedStudiedStore();
    await tester.runAsync(() => setStudied(store, StudiedKind.words, 2, true));
    final gate = Completer<void>();
    store.gate = gate;
    var lesson = 30;
    late StateSetter setHost;
    await tester.pumpWidget(StatefulBuilder(builder: (context, set) {
      setHost = set;
      return hostSwitch(lesson, store);
    }));
    // The read of 第30課 waits. The host moves to 第2課, whose read completes first.
    setHost(() => lesson = 2);
    await settle(tester);
    expect(tester.widget<Switch>(find.byKey(sheetStudiedSwitchKey(2))).value,
        isTrue);

    gate.complete();
    await settle(tester);
    expect(tester.widget<Switch>(find.byKey(sheetStudiedSwitchKey(2))).value,
        isTrue,
        reason: 'the late read of 第30課 (off) does not land on 第2課');
  });

  test(
      'changeSheetStudied writes nothing when the sheet already holds the state',
      () async {
    final store = JpStoreMemory();
    await setStudied(store, StudiedKind.words, 30, true);
    await setStudied(store, StudiedKind.grammar, 30, true);
    final move = await changeSheetStudied(store, catalog, 30, true,
        goals: const EmptyGoalSource());
    expect(move.isEmpty, isTrue);
    expect(await store.eventsOfKind(JpEventKind.studied), hasLength(2));
  });

  // The manual test docs must send the tester to a screen the Library still has. The Sheets
  // tab is gone (PIN-13), and a sheet change waits for a confirm (PIN-14). The names come
  // from the widgets' own constants, so a renamed tab or button fails here.
  group('the manual test docs follow the Library', () {
    final journeys = File('docs/testing/journeys.md').readAsStringSync();
    final plan =
        File('docs/testing/learning-mastery-test-plan.md').readAsStringSync();

    /// The text of the journey whose heading starts with `## [id] `, up to the next rule.
    String journey(String id) {
      final start = journeys.indexOf('## $id ');
      expect(start, isNot(-1), reason: 'journeys.md has a $id heading');
      final end = journeys.indexOf('\n---', start);
      return journeys.substring(start, end == -1 ? journeys.length : end);
    }

    /// The numbered step of the phone run that names the Studied change.
    String phoneStep() => plan.split('\n').singleWhere((l) =>
        RegExp(r'^\d+\. ').hasMatch(l) && l.contains('Unmark a studied'));

    test('no step names the removed Sheets tab', () {
      final tab = RegExp(r'\bSheets\b');
      for (final doc in {'journeys.md': journeys, 'test plan': plan}.entries) {
        final hits = [
          for (final l in doc.value.split('\n'))
            if (tab.hasMatch(l)) l,
        ];
        expect(hits, isEmpty, reason: '${doc.key} names a Sheets screen');
      }
    });

    final lessonsChip = libraryChipLabel(LibraryChip.lessons);

    test('J15 goes through Lessons, the preview line and Confirm', () {
      final j15 = journey('J15');
      final steps =
          j15.split('\n').singleWhere((l) => l.startsWith('**Steps:**'));
      expect(steps, contains('Library → $lessonsChip → a sheet'));
      expect(j15, isNot(contains('Library → $_retiredTreeLabel')));
      expect(steps, contains('$kStudiedLabel switch'));
      expect(steps, contains('preview line → $kStudiedConfirm'));
      expect(j15, contains('Nothing is written until $kStudiedConfirm'));
      expect(j15, contains(kStudiedCancel));
    });

    test('J18 opens Library > Lessons and a lesson', () {
      expect(journey('J18'), contains('Library > $lessonsChip and a lesson'));
    });

    test('the phone run opens Lessons and confirms the change', () {
      final step = phoneStep();
      expect(step, contains('Open $lessonsChip in the Library.'));
      expect(step, contains('$kStudiedConfirm the change.'));
    });

    // A course lesson and the daily practice are two things (PIN-15). J13 to J15 name the
    // daily practice as practice, so a tester checks the right trigger and the right session.
    test('J13 to J15 call the daily practice practice, never a lesson', () {
      // A Windows checkout may carry CRLF line ends.
      String lf(String s) => s.replaceAll('\r\n', '\n');
      expect(lf(journeys), contains('## J13 — Daily practice\n'));
      final j14 = lf(journey('J14'));
      expect(j14, contains("when the previous day's practice was finished"));
      expect(j14, isNot(contains('previous lesson')));
      final j15 = lf(journey('J15'));
      expect(j15, contains('Confirm →\nthe next daily practice.'));
      expect(j15, contains('5. The next daily practice treats'));
      expect(j15, isNot(contains('next lesson')));
      final j13 = lf(journey('J13'));
      final steps = j13
          .substring(j13.indexOf('**Steps:**'), j13.indexOf('**Assertions:**'))
          .replaceAll('\n', ' ');
      expect(
          steps,
          contains("the hero's Start → the cards: teach cards, then practice, "
              'then surprise checks → the done card → back to the home.'));
      for (final l in [
        ...j13.split('\n'),
        ...j14.split('\n'),
        ...j15.split('\n')
      ]) {
        expect(l.length, lessThanOrEqualTo(100),
            reason: 'over 100 columns: $l');
      }
    });
  });
}
