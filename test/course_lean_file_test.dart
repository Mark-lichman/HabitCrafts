// The app reads the lean lesson file (plan 2026-12-16-lessons-and-learning-tree, Task 19,
// operator ruling 2026-12-17).
//
// course_upload.py sends `jp_lessons_lean.json` with the account's course. The manifest
// keeps it as an optional file, the account source downloads it into the device cache, and
// loadLessonSheets reads the lean branch. A manifest without it still loads, and the
// lessons then come from the words and grammar files. The name check on every manifest key
// stays.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

Uint8List _b(String s) => Uint8List.fromList(utf8.encode(s));

/// The made-up pipeline course folder, which holds all three files.
const String _pipelineCourseDir = 'pipeline/jp/tests/fixtures/course';

/// An account whose course is [files], by path, under the manifest [manifestJson].
class _Account implements CourseRemote {
  _Account(this.manifestJson, this.files, {this.failing = const {}});

  final Map<String, Object?> manifestJson;
  final Map<String, String> files;

  /// Paths whose download fails.
  final Set<String> failing;

  final List<String> downloads = [];

  @override
  Future<CourseManifest?> manifest() async =>
      CourseManifest.fromJson(manifestJson);

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    downloads.add(path);
    if (failing.contains(path)) throw StateError('offline: $path');
    final text = files[path];
    if (text == null) throw StateError('no $path on the account');
    return _b(text);
  }
}

/// The course files of [dir], with the lean file when [withLean].
Map<String, String> _files(String dir, {bool withLean = false}) => {
      kCourseLessonsFile: disk.readText('$dir/$kCourseLessonsFile'),
      kCourseGrammarFile: disk.readText('$dir/$kCourseGrammarFile'),
      if (withLean) kCourseLeanFile: disk.readText(kLeanFixturePath),
    };

Map<String, Object?> _manifest(
        {bool withLean = false,
        String leanHash = 'lean-v1',
        Map<String, Object?> extra = const {}}) =>
    {
      'files': {
        kCourseLessonsFile: 'lessons-v1',
        kCourseGrammarFile: 'grammar-v1',
        if (withLean) kCourseLeanFile: leanHash,
        ...extra,
      },
      'pictures': const <String, Object?>{},
    };

AccountCourseSource _source(_Account account, MemoryCourseCache cache) =>
    AccountCourseSource(
      uid: () => 'alice',
      remote: (_) => account,
      cache: (_) async => cache,
    );

/// The course's lessons through [source], as the app loads them.
Future<List<LessonSheet>> _sheets(AccountCourseSource source) =>
    loadLessonSheets(
      readFile: source.readFile,
      words: () async => JpLessonsDoc.fromJson(
          json.decode(await source.readFile(kCourseLessonsFile))
              as Map<String, Object?>),
      grammar: () async => JpGrammarDoc.fromJson(
          json.decode(await source.readFile(kCourseGrammarFile))
              as Map<String, Object?>),
    );

/// The sheet ids of the lean fixture, read from the file itself.
List<String> _leanIds() => LeanDoc.fromJson(
        json.decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>)
    .sheets
    .map((s) => s.id)
    .toList();

void main() {
  group('the manifest keeps the lean file', () {
    test('keeps the lean file key beside the two course files', () {
      final m = CourseManifest.fromJson(_manifest(withLean: true));
      expect(m.files, {
        kCourseLessonsFile: 'lessons-v1',
        kCourseGrammarFile: 'grammar-v1',
        kCourseLeanFile: 'lean-v1',
      });
    });

    test('still drops a key the name check refuses, and any other file', () {
      final m = CourseManifest.fromJson(_manifest(withLean: true, extra: {
        '../$kCourseLeanFile': 'h',
        'img/$kCourseLeanFile': 'h',
        '.$kCourseLeanFile': 'h',
        'jp_lessons_lean.json.part': 'h',
      }));
      expect(m.files.keys.toSet(),
          {kCourseLessonsFile, kCourseGrammarFile, kCourseLeanFile});
    });
  });

  group('through the account source', () {
    test(
        'a manifest that lists the lean file caches it, and the lessons '
        'come from the lean records', () async {
      final account = _Account(_manifest(withLean: true),
          _files(_pipelineCourseDir, withLean: true));
      final cache = MemoryCourseCache(keepsOffline: true);
      final source = _source(account, cache);

      final sheets = await _sheets(source);

      expect(account.downloads, contains(kCourseLeanFile));
      expect(cache.files[kCourseLeanFile], isNotNull);
      expect(utf8.decode(cache.files[kCourseLeanFile]!),
          disk.readText(kLeanFixturePath));
      expect(sheets.map((s) => s.id), _leanIds());
    });

    test('a manifest without the lean file still loads, from the course files',
        () async {
      final account =
          _Account(_manifest(), _files(kTestCourseDir, withLean: false));
      final cache = MemoryCourseCache(keepsOffline: true);
      final source = _source(account, cache);

      final sheets = await _sheets(source);

      expect(account.downloads, [kCourseLessonsFile, kCourseGrammarFile]);
      expect(cache.files[kCourseLeanFile], isNull);
      expect(sheets.map((s) => s.id), contains('L06'));
      expect(
          source.readFile(kCourseLeanFile), throwsA(isA<CourseUnavailable>()));
    });

    test(
        'an upload that drops the lean file is not read from an older cached '
        'copy', () async {
      final cache = MemoryCourseCache(keepsOffline: true);
      final first = _Account(
          _manifest(withLean: true), _files(kTestCourseDir, withLean: true));
      expect(
          (await _sheets(_source(first, cache))).map((s) => s.id), _leanIds());

      // A later upload has no lean file. The cache still holds the old copy.
      final later = _Account(_manifest(), _files(kTestCourseDir));
      final sheets = await _sheets(_source(later, cache));

      expect(cache.files[kCourseLeanFile], isNotNull);
      expect(sheets.map((s) => s.id), contains('L06'));
    });

    test('a failed lean download still opens the course from the course files',
        () async {
      final account = _Account(
          _manifest(withLean: true), _files(kTestCourseDir, withLean: true),
          failing: {kCourseLeanFile});
      final source = _source(account, MemoryCourseCache(keepsOffline: true));
      final reasons = <String>[];
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required String reason, required bool fatal}) async {
        reasons.add(reason);
      };
      addTearDown(() {
        debugIsWebOverride = null;
        debugCrashRecorderOverride = null;
      });

      final sheets = await _sheets(source);

      expect(account.downloads, contains(kCourseLeanFile));
      expect(sheets.map((s) => s.id), contains('L06'));
      expect(reasons, ['course lean file download']);
    });
  });
}
