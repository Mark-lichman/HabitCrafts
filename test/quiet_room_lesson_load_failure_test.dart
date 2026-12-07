// The vocabulary screen when the word file does not load (S4). It reads the file through
// LessonCatalog (plan 2026-11-28-habitcrafts-standards-hardening, Task 7). A failed load
// goes to reportCaught and the screen says it could not load, instead of a blank screen.
//
// Its own file: the course source here refuses the word file (course_fixture.dart), and
// LessonCatalog caches a load in a static, so no other screen test may share this isolate.

import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show kCourseLessonsFile;
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart';

/// Refuses the word file and serves the rest of the test course as is.
void _refuseWordFile() {
  LessonCatalog.useSourceForTest(
      const FixtureCourseSource(files: {kCourseLessonsFile: null}));
  addTearDown(
      () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
}

void main() {
  testWidgets(
      'a word file that does not load is reported and the screen says so',
      (tester) async {
    final reports = <(Object, String)>[];
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (error, stack, {required String reason, required bool fatal}) async {
      reports.add((error, reason));
    };
    addTearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });
    _refuseWordFile();

    // The premise: LessonCatalog itself refuses the word file.
    Object? loadError;
    await tester.runAsync(() async {
      try {
        await LessonCatalog.lessons();
      } catch (e) {
        loadError = e;
      }
    });
    expect(loadError, isNotNull);

    await pumpStudyScreen(
        tester,
        QuietRoomLessonWidget(
          initialLesson: 30,
          store: JpStoreMemory(),
          items: (_) => null,
          clock: FixedClock(DateTime(2026, 11, 3, 10)),
        ));
    for (var i = 0;
        i < 50 &&
            find.text('Could not load the vocabulary.').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    expect(find.text('Could not load the vocabulary.'), findsOneWidget);
    expect(reports, hasLength(1));
    expect(reports.single.$2, 'lesson: could not load the vocabulary');
  });
}
