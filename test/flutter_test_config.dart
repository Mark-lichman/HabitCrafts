// Runs before every test file under test/ (flutter_test's `flutter_test_config.dart` hook).
//
// The app reads the course from the signed-in account, and a test has none, so every test
// starts with LessonCatalog on the test course (course_fixture.dart). A test that needs
// another source calls `LessonCatalog.useSourceForTest` itself.

import 'dart:async';

import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LessonCatalog.useSourceForTest(const FixtureCourseSource());
  await testMain();
}
