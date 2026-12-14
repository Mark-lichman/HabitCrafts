// Tests for the course file name check (plan 2026-12-11-onboarding, Task 20, sub-issue #418).
//
// Every file key and picture key of a manifest, from the account's course or from a sample,
// becomes a path in the device cache. [isCourseFileName] refuses a name that is empty,
// starts with a dot, holds `/`, `\` or `..`, or holds a control character. A refused entry is
// skipped and reported, the other entries still load, and a refused name never reaches the
// cache or a download.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/materials.dart';

import 'jp_screen_harness.dart' show ReportCapture;

const _fixtureDir = 'test/fixtures/course';

/// The cache's own record of which hash each cached path holds.
const _indexPath = '.index.json';

Uint8List _b(String s) => Uint8List.fromList(utf8.encode(s));

Uint8List _fixture(String name) => File('$_fixtureDir/$name').readAsBytesSync();

/// Each shape the check refuses, by what it shows.
const Map<String, String> _refused = {
  'empty': '',
  'a leading dot': '.hidden.webp',
  'the cache index': '.index.json',
  'a slash': 'img/L02_00.webp',
  'a leading slash': '/L02_00.webp',
  'a backslash': r'sub\L02_00.webp',
  'a parent step': '../L02_00.webp',
  'two dots inside': 'a..b.webp',
  'only two dots': '..',
  'a newline': 'L02\n00.webp',
  'a NUL': 'L02\u000000.webp',
  'a tab': 'L02\t00.webp',
  'a DEL': 'L02\u007f00.webp',
  'a C1 control': 'L02\u008500.webp',
};

/// A cache that records every path read and written.
class _RecordingCache extends MemoryCourseCache {
  _RecordingCache() : super(keepsOffline: true);

  final List<String> reads = [];
  final List<String> writes = [];

  @override
  Future<Uint8List?> read(String path) {
    reads.add(path);
    return super.read(path);
  }

  @override
  Future<void> write(String path, Uint8List bytes) {
    writes.add(path);
    return super.write(path, bytes);
  }

  /// Every path read or written.
  Iterable<String> get touched => [...reads, ...writes];
}

/// An account with a course: its manifest is [manifestJson].
class _Account implements CourseRemote {
  _Account(this.manifestJson);

  final Map<String, Object?>? manifestJson;
  final List<String> downloads = [];

  @override
  Future<CourseManifest?> manifest() async {
    final m = manifestJson;
    return m == null ? null : CourseManifest.fromJson(m);
  }

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    downloads.add(path);
    if (path == kCourseLessonsFile || path == kCourseGrammarFile) {
      return _fixture(path);
    }
    return _b('bytes of $path');
  }
}

/// The account's material: one sample whose manifest is [sampleManifest].
class _Materials implements MaterialsRemote {
  _Materials(this.sampleManifest);

  final Map<String, Object?> sampleManifest;
  final List<String> downloads = [];

  @override
  Future<List<CourseMaterial>> materials() async =>
      [CourseMaterial.sample('mari-l30')];

  @override
  Future<void> add(CourseMaterial material) async {}

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) async {
    downloads.add('samples/jp/$sampleId/$path');
    if (path == kSampleManifestFile) return _b(json.encode(sampleManifest));
    if (path == kCourseLessonsFile || path == kCourseGrammarFile) {
      return _fixture(path);
    }
    return _b('bytes of $path');
  }
}

/// The good names in today's starter course and course fixture: the course files, the
/// sample manifest, each picture a words file names and each word's own picture.
List<String> _goodNames() {
  final names = <String>{
    kCourseLessonsFile,
    kCourseGrammarFile,
    kSampleManifestFile,
    'S_01.webp',
  };
  for (final path in [
    'assets/jsons/starter_course/jp_lessons.json',
    '$_fixtureDir/jp_lessons.json',
  ]) {
    final doc = json.decode(File(path).readAsStringSync()) as Map;
    for (final lesson in doc['lessons'] as List) {
      for (final item in (lesson as Map)['items'] as List) {
        final word = item as Map;
        names.add(wordPicture(word['id'] as String));
        final image = word['image'];
        if (image is String) names.add(image.split('/').last);
      }
    }
  }
  return names.toList();
}

void main() {
  group('isCourseFileName', () {
    test("keeps every name in today's starter course and fixtures", () {
      final names = _goodNames();
      expect(names.where((n) => n.endsWith('.webp')).length, greaterThan(90),
          reason: 'the starter course and the fixture both name pictures');
      for (final name in names) {
        expect(isCourseFileName(name), isTrue, reason: name);
      }
    });

    for (final e in _refused.entries) {
      test('refuses a name with ${e.key}', () {
        expect(isCourseFileName(e.value), isFalse);
        expect(CourseManifest.isPlainPictureName(e.value), isFalse);
      });
    }
  });

  group("the account course's manifest", () {
    test('skips and reports each refused key, and the rest still load',
        () async {
      final capture = ReportCapture();
      final account = _Account({
        'files': {
          kCourseLessonsFile: 'lessons-v1',
          kCourseGrammarFile: 'grammar-v1',
          '.index.json': 'h',
          '../escape.json': 'h',
        },
        'pictures': {
          'L02_00.webp': 'pic-1',
          for (final name in _refused.values) name: 'bad',
        },
      });
      final cache = _RecordingCache();
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
      );
      await source.readFile(kCourseLessonsFile);
      await source.prefetched;
      final reports = capture.stop();

      expect(account.downloads,
          [kCourseLessonsFile, kCourseGrammarFile, 'img/L02_00.webp']);
      expect(cache.files.keys, contains('img/L02_00.webp'));
      // Only the course files, the good picture and the cache's own index are touched.
      expect(cache.touched.toSet(), {
        _indexPath,
        kCourseLessonsFile,
        kCourseGrammarFile,
        'img/L02_00.webp',
      });
      final refusedReports = reports
          .where((r) => r.context.toString().contains('course file name'))
          .toList();
      // Two refused file keys, and each refused picture key.
      expect(refusedReports, hasLength(2 + _refused.length));
      expect(refusedReports.first.exception, isA<CourseFileNameRefused>());
    });
  });

  group("a sample's manifest", () {
    test('skips and reports each refused key, and its good picture loads',
        () async {
      final capture = ReportCapture();
      final materials = _Materials({
        'files': {
          kCourseLessonsFile: 'mari-l',
          kCourseGrammarFile: 'mari-g',
          '../escape.json': 'h',
        },
        'pictures': {
          'S_01.webp': 'pic-1',
          for (final name in _refused.values) name: 'bad',
        },
      });
      final account = _Account(null);
      final cache = _RecordingCache();
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
        materials: (_) => materials,
      );
      await source.readFile(kCourseLessonsFile);
      expect(
          await source.pictureBytes('S_01.webp'), _b('bytes of img/S_01.webp'));
      final reports = capture.stop();

      expect(cache.writes, contains('img/S_01.webp'));
      // Only the joined course files, the sample's files, the good picture and the cache's
      // own index are touched, and only the good picture is downloaded.
      expect(cache.touched.toSet(), {
        _indexPath,
        kCourseLessonsFile,
        kCourseGrammarFile,
        'samples/mari-l30/$kCourseLessonsFile',
        'samples/mari-l30/$kCourseGrammarFile',
        'img/S_01.webp',
      });
      expect(materials.downloads, [
        'samples/jp/mari-l30/$kSampleManifestFile',
        'samples/jp/mari-l30/$kCourseLessonsFile',
        'samples/jp/mari-l30/$kCourseGrammarFile',
        'samples/jp/mari-l30/img/S_01.webp',
      ]);
      expect(account.downloads, isEmpty);
      expect(
          reports
              .where((r) => r.context.toString().contains('course file name'))
              .length,
          1 + _refused.length);
    });
  });

  group('a picture asked for by name', () {
    for (final e in _refused.entries) {
      test('with ${e.key} throws and touches no file', () async {
        final capture = ReportCapture();
        final account = _Account({
          'files': {
            kCourseLessonsFile: 'lessons-v1',
            kCourseGrammarFile: 'grammar-v1',
          },
        });
        final cache = _RecordingCache();
        final source = AccountCourseSource(
          uid: () => 'alice',
          remote: (_) => account,
          cache: (_) async => cache,
        );
        await source.readFile(kCourseLessonsFile);
        cache.reads.clear();
        cache.writes.clear();
        account.downloads.clear();

        await expectLater(
            source.pictureBytes(e.value), throwsA(isA<CourseUnavailable>()));
        final reports = capture.stop();

        expect(cache.touched, isEmpty);
        expect(account.downloads, isEmpty);
        expect(reports.map((r) => r.context.toString()),
            [contains('course file name')]);
      });
    }

    test('a good name still loads', () async {
      final account = _Account({
        'files': {
          kCourseLessonsFile: 'lessons-v1',
          kCourseGrammarFile: 'grammar-v1',
        },
        'pictures': {'L02_00.webp': 'pic-1'},
      });
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => MemoryCourseCache(),
      );
      expect(await source.pictureBytes('L02_00.webp'),
          _b('bytes of img/L02_00.webp'));
    });
  });
}
