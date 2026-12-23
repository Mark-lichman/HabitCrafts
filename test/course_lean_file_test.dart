// The app reads the lean lesson file (plan 2026-12-16-lessons-and-learning-tree, Task 19,
// operator ruling 2026-12-17).
//
// course_upload.py sends `jp_lessons_lean.json` with the account's course. The manifest
// keeps it as an optional file, the account source downloads it into the device cache, and
// loadLessonSheets reads the lean branch. A manifest without it still loads, and the
// lessons then come from the words and grammar files. The name check on every manifest key
// stays.

import 'dart:async';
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

/// An account that starts offline: its manifest read fails until [online] is set, and its
/// watch delivers each manifest a test adds to [watch].
class _OfflineAccount implements CourseRemote {
  _OfflineAccount(this.files);

  final Map<String, String> files;
  final StreamController<CourseManifest?> watch =
      StreamController<CourseManifest?>.broadcast();

  /// The manifest the read returns once online.
  Map<String, Object?>? online;

  @override
  Future<CourseManifest?> manifest() async {
    final m = online;
    if (m == null) throw StateError('offline: manifest');
    return CourseManifest.fromJson(m);
  }

  @override
  Stream<CourseManifest?> manifests() => watch.stream;

  @override
  Future<Uint8List> download(String path) async {
    final text = files[path];
    if (text == null) throw StateError('no $path on the account');
    return _b(text);
  }
}

/// A cache whose every write fails while [full] is set, as on a full disk.
class _FullDiskCache implements CourseCache {
  _FullDiskCache(this.inner);

  final MemoryCourseCache inner;
  bool full = false;

  final List<String> refused = [];

  @override
  bool get keepsOffline => inner.keepsOffline;

  @override
  Future<Uint8List?> read(String path) => inner.read(path);

  @override
  Future<void> write(String path, Uint8List bytes) async {
    if (full) {
      refused.add(path);
      throw StateError('disk full: $path');
    }
    await inner.write(path, bytes);
  }

  @override
  Future<void> delete(String path) => inner.delete(path);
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

    test(
        'a failed index write that drops the lean record still opens the '
        'course', () async {
      final inner = MemoryCourseCache(keepsOffline: true);
      await _sheets(_source(
          _Account(_manifest(withLean: true),
              _files(kTestCourseDir, withLean: true)),
          inner));
      final cache = _FullDiskCache(inner)..full = true;
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => _Account(_manifest(), _files(kTestCourseDir)),
        cache: (_) async => cache,
      );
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

      expect(cache.refused, isNotEmpty);
      expect(reasons, ['course lean index drop']);
      expect(sheets.map((s) => s.id), contains('L06'));
      expect(
          source.readFile(kCourseLeanFile), throwsA(isA<CourseUnavailable>()));
    });
  });

  group('an offline start, then a manifest from the watch', () {
    /// Fills a cache from an online load of [first], then opens it offline. Returns the
    /// offline source, its account and each [CourseChanges.changes] emission from then on.
    Future<
            ({
              AccountCourseSource source,
              _OfflineAccount account,
              List<void> changes
            })>
        offlineOver(Map<String, Object?> first,
            {required bool withLean}) async {
      final cache = MemoryCourseCache(keepsOffline: true);
      await _sheets(_source(
          _Account(first, _files(kTestCourseDir, withLean: withLean)), cache));
      final account = _OfflineAccount(_files(kTestCourseDir));
      addTearDown(account.watch.close);
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
      );
      // The offline load starts the watch.
      await source.readFile(kCourseLessonsFile);
      final changes = <void>[];
      final sub = source.changes.listen(changes.add);
      addTearDown(sub.cancel);
      return (source: source, account: account, changes: changes);
    }

    test(
        'a manifest that drops the cached lean file reloads, and the old lean '
        'copy is not served', () async {
      final r = await offlineOver(_manifest(withLean: true), withLean: true);
      // Offline, the cached lean copy stands in.
      expect(await r.source.readFile(kCourseLeanFile),
          disk.readText(kLeanFixturePath));

      // The newest upload keeps the words and grammar hashes and drops the lean file.
      r.account.online = _manifest();
      r.account.watch.add(CourseManifest.fromJson(_manifest()));
      await pumpEventQueue();

      expect(r.changes, hasLength(1));
      await expectLater(r.source.readFile(kCourseLeanFile),
          throwsA(isA<CourseUnavailable>()));
      expect((await _sheets(r.source)).map((s) => s.id), contains('L06'));
    });

    test('a manifest that keeps the cached lean file keeps the offline sync',
        () async {
      final r = await offlineOver(_manifest(withLean: true), withLean: true);

      r.account.watch.add(CourseManifest.fromJson(_manifest(withLean: true)));
      await pumpEventQueue();

      expect(r.changes, isEmpty);
      expect(await r.source.readFile(kCourseLeanFile),
          disk.readText(kLeanFixturePath));
    });

    test('a manifest with no lean file over a cache with none keeps the sync',
        () async {
      final r = await offlineOver(_manifest(), withLean: false);

      r.account.watch.add(CourseManifest.fromJson(_manifest()));
      await pumpEventQueue();

      expect(r.changes, isEmpty);
      await expectLater(r.source.readFile(kCourseLeanFile),
          throwsA(isA<CourseUnavailable>()));
    });
  });
}
