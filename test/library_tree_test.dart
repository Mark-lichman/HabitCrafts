// Library uses Your tree (plan 2026-12-16-lessons-and-learning-tree, Task 12, D13, D14,
// End state 8).
//
// Your tree replaces the Sheets tab and the course rows of the Lessons tab (PIN-13). The
// Lessons tab keeps the vocabulary card, the lesson path link and the Week rows. Each sheet
// on Your tree carries its Studied switch, and a change shows a one-line preview of what
// moves and waits for a confirm before it writes (PIN-14). An account with no material
// sees the empty tree with Add a sheet, not an error (#426 finding 4). A new course upload
// seen while the Library is open reloads Your tree, which the Library keys by
// LessonCatalog.changes.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart'
    show ArticlesRecord, LessonsRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart'
    show JpEventKind;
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
import 'package:habit_craft/quiet_room/lesson_label.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammar = _read('test/fixtures/course/jp_grammar.json');
final lessons = _read('test/fixtures/course/jp_lessons.json');
final catalog = ItemCatalog.fromDocs(grammar, lessons);

/// Every course lesson number of the made-up course: its word lists and its grammar.
final Set<int> courseNumbers = {
  for (final s in studiedSheetsOf(catalog)) s.lesson,
};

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

/// A Week row of the Firestore `lessons` collection.
LessonsRecord week(String id, String title) =>
    LessonsRecord.getDocumentFromData({'title': title, 'description': ''},
        FakeFirebaseFirestore().collection('lessons').doc(id));

QuietRoomLibraryWidget library({List<LessonsRecord> weeks = const []}) =>
    QuietRoomLibraryWidget(
      lessons: Stream<List<LessonsRecord>>.value(weeks),
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

Future<void> openTree(WidgetTester tester) async {
  await tester.tap(find.byKey(kLibraryTreeTabKey));
  await settle(tester);
}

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

  testWidgets('Your tree on the Library reloads when a new course upload lands',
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
    await openTree(tester);

    // 第2課 is a word-only sheet, so the upload without its words drops its branch.
    const dropped = ValueKey('tree-branch L02');
    expect(find.byKey(dropped), findsOneWidget);
    expect(find.byKey(const ValueKey('tree-branch L30')), findsOneWidget);

    await tester.runAsync(() async {
      source.upload(
          FixtureCourseSource(files: {kCourseLessonsFile: wordsWithout(2)}));
      await Future<void>.delayed(Duration.zero);
    });
    await preloadCourse(tester);
    await settle(tester);

    expect(find.byKey(dropped), findsNothing,
        reason: 'Your tree reads the new upload with no restart');
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    expect(sheets.map((s) => s.id), isNot(contains('L02')));
    for (final s in sheets) {
      expect(find.byKey(ValueKey('tree-branch ${s.id}')), findsOneWidget,
          reason: 'the branch of ${s.id} follows the new course');
    }
  });

  testWidgets('Library shows Your tree in place of the Sheets tab',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);

    expect(find.text('Sheets'), findsNothing);
    expect(find.byKey(kLibraryTreeTabKey), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(kLibraryTreeTabKey),
            matching: find.text(kYourTreeTitle)),
        findsOneWidget);

    await openTree(tester);
    expect(find.byType(YourTree), findsOneWidget);
    expect(find.byType(StudiedSheetsList), findsNothing);
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    expect(sheets, isNotEmpty);
    for (final s in sheets) {
      expect(find.byKey(ValueKey('tree-branch ${s.id}')), findsOneWidget,
          reason: 'one branch for sheet ${s.id}');
    }
    expect(find.text(kTreeNotLoaded), findsNothing);
  });

  testWidgets('the Lessons tab keeps the Week rows and drops the course rows',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(
        tester,
        library(weeks: [
          week('w1', 'Week 1: Hello'),
          week('w2', 'Week 2: Food'),
        ]));
    await settle(tester);

    expect(find.text('Week 1: Hello'), findsOneWidget);
    expect(find.text('Week 2: Food'), findsOneWidget);
    expect(find.byKey(kLibraryLessonsLinkKey), findsOneWidget,
        reason: 'the lesson path link is not a course row and stays');
    expect(find.text(JapaneseLibraryCard.title), findsOneWidget);
    for (final n in courseNumbers) {
      expect(find.textContaining(lessonLabel(n)), findsNothing,
          reason: 'no course row for ${lessonLabel(n)}');
    }
  });

  testWidgets(
      'a sheet\'s Studied switch shows a preview line and writes only on Confirm',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    final store = await libraryStore(tester);
    await settle(tester);
    await openTree(tester);

    // 第30課 has a word list and grammar, so its one switch covers both.
    final key = sheetStudiedSwitchKey(30);
    final branch = find.byKey(const ValueKey('tree-branch L30'));
    expect(
        find.descendant(of: branch, matching: find.byKey(key)), findsOneWidget);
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
    await openTree(tester);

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
      'an account with no material sees the empty tree with Add a sheet, not an error',
      (tester) async {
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
    await tester.pumpWidget(MaterialApp(home: library()));
    await settle(tester);
    await openTree(tester);

    expect(find.text(kEmptyTreeLine), findsOneWidget);
    expect(find.text(kAddASheet), findsOneWidget);
    expect(find.text(kTreeNotLoaded), findsNothing);
    expect(find.text('Could not open the sheets.'), findsNothing);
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
}
