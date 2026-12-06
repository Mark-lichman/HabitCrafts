// The course the widget tests read through LessonCatalog (plan
// 2026-11-30-learning-mastery-build, Task 19).
//
// The app reads the course from the signed-in account (lib/quiet_room/course_source.dart).
// A test has no account, so flutter_test_config.dart points LessonCatalog at
// [BundleCourseSource] before every test file runs: the course files and pictures through
// the test binding's asset bundle, as the screens read them before Task 19. A test that
// mocks the `flutter/assets` channel still reaches the loader through it.
//
// [kTestCourseDir] is the one place that names the folder. The repo still ships the course
// there. Task 27 points the tests at the made-up course before Task 20 removes the real
// one. test/fixtures/course/ holds that made-up course, and test/lesson_catalog_test.dart
// already loads it through the account source.

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:habit_craft/quiet_room/course_source.dart';

/// The folder [BundleCourseSource] reads.
const String kTestCourseDir = 'assets/lessons';

/// A [CourseSource] over an asset bundle: the course files at `<dir>/<name>` and each
/// picture at `<dir>/img/<file>`.
class BundleCourseSource implements CourseSource {
  const BundleCourseSource({this.bundle, this.dir = kTestCourseDir});

  /// The bundle; null reads [rootBundle].
  final AssetBundle? bundle;
  final String dir;

  @override
  Object? get owner => 'test';

  @override
  Future<String> readFile(String name) =>
      (bundle ?? rootBundle).loadString('$dir/$name');

  @override
  ImageProvider picture(String file) =>
      AssetImage('$dir/img/$file', bundle: bundle);
}
