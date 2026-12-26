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
//
// No test may run against the live Firebase project (docs/standards.md S10;
// docs/plans/2026-12-23-standards-enforcement.md, Task 5, End state 3).
// Before the test file, before each test and after each test,
// `refuseProductionFirebase` throws if `Firebase.apps` holds an app whose
// project is the live one, so that test fails.

import 'dart:async';

import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart';

/// The live Firebase project's id. No test may hold an app on it.
const productionFirebaseProjectId = 'tiny-habits-jf61nl';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  refuseProductionFirebase();
  LessonCatalog.useSourceForTest(const FixtureCourseSource());
  debugAnswerChimeOverride = SilentAnswerChime();
  setUp(refuseProductionFirebase);
  setUp(LessonCatalog.resetForTest);
  tearDown(refuseProductionFirebase);
  await testMain();
}

/// Throws a [StateError] if `Firebase.apps` holds an app whose project is
/// [productionFirebaseProjectId].
///
/// It reads the apps from `FirebasePlatform.instance`, the list `Firebase.apps` wraps. A read
/// of `Firebase.apps` itself would pin `Firebase`'s delegate to the platform instance at that
/// moment, so a test that sets a fake `FirebasePlatform.instance` later would reach the real
/// method channel instead.
void refuseProductionFirebase() {
  for (final app in FirebasePlatform.instance.apps) {
    if (app.options.projectId == productionFirebaseProjectId) {
      throw StateError('Firebase app "${app.name}" is on the live project '
          '${app.options.projectId}. Tests never run against it.');
    }
  }
}

/// A chime that counts its plays and makes no sound.
class SilentAnswerChime implements AnswerChime {
  int plays = 0;

  @override
  Future<void> play() async => plays++;
}
