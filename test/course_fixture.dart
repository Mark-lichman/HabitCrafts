// The course every Flutter test reads (plan 2026-11-30-learning-mastery-build, Tasks 19
// and 27).
//
// The app reads an account's own course from the signed-in account
// (lib/quiet_room/course_source.dart).
// A test has no account, so flutter_test_config.dart points LessonCatalog at
// [FixtureCourseSource] before every test file runs. It reads the made-up course in
// test/fixtures/course/, never course material (D4): the repo holds no real course.
//
// [kTestCourseDir] names the folder. A test that derives what it expects from the course
// reads the same files from disk. A test that needs another course calls
// `LessonCatalog.useSourceForTest` with its own source, often a [FixtureCourseSource] with
// `files` that serve an altered file or refuse one.
//
// A check that proves real course content (the #88 sentence, the Listening ladder) reads the
// folder `JP_COURSE_DIR` names and is skipped where it names none ([skipWithoutRealCourse],
// plan backstop 6).

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:habit_craft/quiet_room/course_source.dart';

import 'course_fixture_io.dart'
    if (dart.library.js_interop) 'course_fixture_web.dart' as disk;

/// The folder that holds the made-up course.
const String kTestCourseDir = 'test/fixtures/course';

/// The lean records of the made-up pipeline course (plan
/// 2026-12-16-lessons-and-learning-tree, Task 4). Dart tests read the pipeline's own file
/// in place, never a copy, so the Dart reader and pipeline/jp/lean.py share one fixture.
const String kLeanFixturePath =
    'pipeline/jp/tests/fixtures/course/jp_lessons_lean.json';

/// The real course folder that `JP_COURSE_DIR` names, or null when it names none (plan
/// 2026-11-30, backstop 6). The repo holds no real course, so a check that proves real
/// course content runs only on a machine that has one, and is skipped elsewhere.
String? get realCourseDir => disk.realCourseDir();

/// The skip reason for a real-course check, or false when [realCourseDir] names a folder.
Object get skipWithoutRealCourse => realCourseDir == null
    ? 'JP_COURSE_DIR names no real course folder (backstop 6)'
    : false;

/// A [CourseSource] over the made-up course: each file from [dir] on disk, and every
/// picture as a [TestCoursePicture].
///
/// In a browser test there is no disk, so a file is read through the asset bundle, which
/// the Flutter web test server never answers. Such a load stays pending, as it did before
/// the course left the repo.
///
/// [files] stands in for some course files: a name with text serves that text, and a name
/// with null fails to load. A test that serves an altered file or refuses one passes them.
class FixtureCourseSource implements CourseSource {
  const FixtureCourseSource(
      {this.dir = kTestCourseDir, this.files = const <String, String?>{}});

  final String dir;
  final Map<String, String?> files;

  @override
  Object? get owner => 'test';

  @override
  Future<String> readFile(String name) {
    if (files.containsKey(name)) {
      final text = files[name];
      return text == null
          ? Future<String>.error(StateError('$name: the test refuses it'))
          : Future<String>.value(text);
    }
    return kIsWeb
        ? rootBundle.loadString('$dir/$name')
        : Future<String>.sync(() => disk.readText('$dir/$name'));
  }

  @override
  ImageProvider picture(String file) => TestCoursePicture(file);
}

/// A made-up course picture: every file name shows the same one-pixel image. Two pictures
/// are equal when their file names are, so a test can check which picture a card shows.
class TestCoursePicture extends ImageProvider<TestCoursePicture> {
  const TestCoursePicture(this.file);

  /// The picture file name, such as `L02_00.webp`.
  final String file;

  @override
  Future<TestCoursePicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<TestCoursePicture>(this);

  @override
  ImageStreamCompleter loadImage(
          TestCoursePicture key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: ui.ImmutableBuffer.fromUint8List(_onePixelPng).then(decode),
        scale: 1.0,
        debugLabel: file,
      );

  @override
  bool operator ==(Object other) =>
      other is TestCoursePicture && other.file == file;

  @override
  int get hashCode => file.hashCode;

  @override
  String toString() => 'TestCoursePicture($file)';
}

/// A one-pixel PNG.
final Uint8List _onePixelPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
    'hQGAhKmMIQAAAABJRU5ErkJggg==');
