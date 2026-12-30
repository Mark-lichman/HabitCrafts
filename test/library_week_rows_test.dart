// The Library's Lessons chip lists sheet lessons and has no Week rows (plan
// 2026-12-16-sheet-upload-and-extraction, Task 10, issue #425, End state 9; plan
// 2026-12-19-navigation-and-journeys, Task 1).
//
// The Week rows listed the Firestore `lessons` collection: older HabitCrafts content with no
// subtitle and no tap. D11 of the sheet upload plan removed them, and with them the tab's
// stream of that collection. The Lessons chip now lists the sheet lessons the Little tree
// draws (`courseLessonSheets`). With none, it says so, and it never waits on a stream. Until the
// first read ends it shows no empty line, and a failed read says so and is reported.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/backend/backend.dart' show ArticlesRecord;
import 'package:habit_craft/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore;
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:shared_preferences/shared_preferences.dart';

import 'caught_capture.dart';
import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;

const String _widgetFile =
    'lib/components/pages/quiet_room_library/quiet_room_library_widget.dart';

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

/// The Library with no Firestore lessons stream to give: the Lessons chip must not read one.
/// A read of the Firestore `lessons` collection throws here, because a widget test has no
/// Firebase app.
QuietRoomLibraryWidget library() => QuietRoomLibraryWidget(
      articles: Stream<List<ArticlesRecord>>.value(const []),
    );

Future<void> openLessons(WidgetTester tester) async {
  await tester.tap(find.byKey(kLibraryLessonsTabKey));
  await tester.pump();
}

/// A course source with no course and no material.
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

/// A course source whose read waits until the test completes [read].
class HeldSource implements CourseSource {
  HeldSource();

  final Completer<String> read = Completer<String>();

  @override
  Object? get owner => 'held';

  @override
  Future<String> readFile(String name) => read.future;

  @override
  ImageProvider picture(String file) => TestCoursePicture(file);
}

/// The Library under a bare MaterialApp, with an empty store, before any course read ends.
Future<void> pumpLibraryFirstFrame(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(const {});
  debugSetSharedJpStore(JpStoreMemory());
  addTearDown(() => debugSetSharedJpStore(null));
  await tester.pumpWidget(MaterialApp(home: library()));
}

void main() {
  setUpAll(holdHttpRequests);

  testWidgets('the Lessons chip lists the sheet lessons, and no Week rows',
      (tester) async {
    await preloadCourse(tester);
    await pumpStudyScreen(tester, library());
    await settle(tester);
    await openLessons(tester);
    await settle(tester);

    expect(tester.takeException(), isNull,
        reason: 'the Lessons chip reads no Firestore lessons collection');
    final sheets = (await tester.runAsync(courseLessonSheets))!;
    final lessons = [for (final s in sheets) ...s.lessons];
    expect(lessons, isNotEmpty);
    for (final l in lessons) {
      expect(find.byKey(libraryLessonRowKey(l.id)), findsOneWidget,
          reason: 'one row for ${l.id}');
    }
    expect(find.textContaining('Week'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'the Lessons chip waits on no stream');
  });

  testWidgets(
      'an account with no material sees an empty Lessons chip, not a spinner',
      (tester) async {
    LessonCatalog.useSourceForTest(const NoMaterialSource());
    addTearDown(
        () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
    SharedPreferences.setMockInitialValues(const {});
    debugSetSharedJpStore(JpStoreMemory());
    addTearDown(() => debugSetSharedJpStore(null));
    await tester.pumpWidget(MaterialApp(home: library()));
    await settle(tester);
    await openLessons(tester);
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Week'), findsNothing);
  });

  testWidgets('the first frame of an account with material shows no empty line',
      (tester) async {
    await preloadCourse(tester);
    await pumpLibraryFirstFrame(tester);
    await openLessons(tester);

    expect(find.text(kLibraryLessonsEmpty), findsNothing,
        reason: 'the course read has not ended, so the chip is not empty yet');

    await settle(tester);
    expect(find.byKey(libraryLessonRowKey('L02.1')), findsOneWidget);
    expect(find.text(kLibraryLessonsEmpty), findsNothing);
  });

  testWidgets(
      'the empty line waits for the course read, then shows on no material',
      (tester) async {
    final source = HeldSource();
    LessonCatalog.useSourceForTest(source);
    addTearDown(
        () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
    await pumpLibraryFirstFrame(tester);
    await openLessons(tester);
    await settle(tester);

    expect(find.text(kLibraryLessonsEmpty), findsNothing,
        reason: 'the course read is still open');

    source.read.completeError(const CourseNoMaterial());
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(kLibraryLessonsEmpty), findsOneWidget);
  });

  testWidgets('a failed course read says so and is reported', (tester) async {
    final source = HeldSource();
    LessonCatalog.useSourceForTest(source);
    addTearDown(
        () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
    await pumpLibraryFirstFrame(tester);
    await openLessons(tester);
    await settle(tester);
    expect(find.text(kLibraryLessonsNotLoaded), findsNothing);

    final caught = CaughtCapture();
    source.read.completeError(StateError('the course read failed'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(kLibraryLessonsNotLoaded), findsOneWidget);
    expect(find.text(kLibraryLessonsEmpty), findsNothing);
    final reports =
        caught.stop().where((r) => r.reason == kLibraryLessonsReason).toList();
    // The read at the Library's start and the read of the Lessons tap both wait on the held
    // course read, so both fail, and each failed read is reported (#594).
    expect(reports, hasLength(2), reason: 'each failed read is reported');
    expect(reports.map((r) => r.error), everyElement(isA<StateError>()));
  });

  test('the Library source names no Firestore lessons collection or Week row',
      () {
    final source = File(_widgetFile).readAsStringSync();
    expect(source, isNot(contains('LessonsRecord')));
    expect(source, isNot(contains('queryLessonsRecord')));
    expect(source, isNot(contains('Week')));
  });
}
