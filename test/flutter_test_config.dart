// Runs before every test file under test/ (flutter_test's `flutter_test_config.dart` hook).
//
// The app reads an account's own course from the signed-in account, and a test has none,
// so every test starts with LessonCatalog on the test course (course_fixture.dart). A test
// that needs another source calls `LessonCatalog.useSourceForTest` itself.
//
// A right answer plays a chime (right_answer.dart). No test plays sound or opens the audio
// platform channel, so every test starts with a silent chime; a test that counts the chime sets
// its own `debugAnswerChimeOverride`.
//
// Every test starts with LessonCatalog's parsed files forgotten (plan 2026-12-16, Task 20).
// The app screens load the course's lessons on each launch (`launchLessons`, relaunch.dart).
// A parsed file cached by an earlier testWidgets case belongs to that case's fake-async zone,
// which no longer runs, so an await on it in a later case never returns.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LessonCatalog.useSourceForTest(const FixtureCourseSource());
  debugAnswerChimeOverride = SilentAnswerChime();
  setUp(LessonCatalog.resetForTest);
  await testMain();
}

/// A chime that counts its plays and makes no sound.
class SilentAnswerChime implements AnswerChime {
  int plays = 0;

  @override
  Future<void> play() async => plays++;
}
