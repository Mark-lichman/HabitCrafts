// Tests for the course cache hardening (plan 2026-11-30-learning-mastery-build, Task 30,
// #297 and #302).
//
// A manifest key becomes a path in the device cache, so [CourseManifest.fromJson] keeps a
// file key only when it names a course file (the lean file is covered in
// course_lean_file_test.dart), and a picture key only when it
// is a plain `.webp` name. A shown picture and the background prefetch can ask for the same
// path at once, so [AccountCourseSource] keeps one download in flight per path: one
// download, one cache write, never two writers on one `.part` file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/course_source.dart';

Uint8List _b(String s) => Uint8List.fromList(utf8.encode(s));

/// A cache that counts the writes per path.
class _CountingCache extends MemoryCourseCache {
  _CountingCache() : super(keepsOffline: true);

  final Map<String, int> writes = {};

  @override
  Future<void> write(String path, Uint8List bytes) {
    writes[path] = (writes[path] ?? 0) + 1;
    return super.write(path, bytes);
  }
}

/// An account whose picture downloads wait for [release].
class _SlowAccount implements CourseRemote {
  _SlowAccount(this.manifestJson);

  final Map<String, Object?> manifestJson;
  final Completer<void> release = Completer<void>();
  final List<String> downloads = [];

  @override
  Future<CourseManifest?> manifest() async =>
      CourseManifest.fromJson(manifestJson);

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    downloads.add(path);
    if (path.startsWith('img/')) await release.future;
    return _b('bytes of $path');
  }
}

Map<String, Object?> _manifest({
  Map<String, Object?> extraFiles = const {},
  Map<String, Object?> pictures = const {'L02_00.webp': 'pic-v1'},
}) =>
    {
      'files': {
        kCourseLessonsFile: 'lessons-v1',
        kCourseGrammarFile: 'grammar-v1',
        ...extraFiles,
      },
      'pictures': pictures,
    };

void main() {
  group('CourseManifest.fromJson keeps only safe keys (#297)', () {
    test('keeps the two course files and drops any other file key', () {
      final m = CourseManifest.fromJson(_manifest(extraFiles: {
        '../escape.json': 'h',
        'img/L02_00.webp': 'h',
        'other.json': 'h',
        '.index.json': 'h',
        r'..\escape.json': 'h',
      }));
      expect(m.files, {
        kCourseLessonsFile: 'lessons-v1',
        kCourseGrammarFile: 'grammar-v1',
      });
    });

    test('keeps a plain .webp picture name and drops every other picture key',
        () {
      final m = CourseManifest.fromJson(_manifest(pictures: {
        'L02_00.webp': 'ok-1',
        'L30_02.webp': 'ok-2',
        '../L02_01.webp': 'h',
        'img/L02_01.webp': 'h',
        r'sub\L02_01.webp': 'h',
        '..webp': 'h',
        'a..b.webp': 'h',
        '.webp': 'h',
        'L02_01.png': 'h',
        'L02_01.webp.part': 'h',
        '/L02_01.webp': 'h',
        '': 'h',
      }));
      expect(m.pictures, {'L02_00.webp': 'ok-1', 'L30_02.webp': 'ok-2'});
    });

    test('a non-string hash or a non-map section still reads as empty', () {
      final m = CourseManifest.fromJson({
        'files': {kCourseLessonsFile: 3},
        'pictures': ['L02_00.webp'],
      });
      expect(m.files, isEmpty);
      expect(m.pictures, isEmpty);
    });

    test('a bad manifest key never reaches the account download or the cache',
        () async {
      final account = _SlowAccount(_manifest(
        extraFiles: {'../escape.json': 'h'},
        pictures: {'../escape.webp': 'h'},
      ));
      final cache = _CountingCache();
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
      );
      await source.readFile(kCourseLessonsFile);
      await source.prefetched;
      expect(account.downloads, [kCourseLessonsFile, kCourseGrammarFile]);
      expect(cache.files.keys.where((k) => k.contains('..')), isEmpty);
    });
  });

  group('one download in flight per path (#302)', () {
    test('a shown picture and the prefetch share one download and one write',
        () async {
      final account = _SlowAccount(_manifest());
      final cache = _CountingCache();
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
      );

      // The first load starts the background prefetch, which waits on the picture.
      await source.readFile(kCourseLessonsFile);
      await Future<void>.delayed(Duration.zero);
      expect(
          account.downloads.where((p) => p == 'img/L02_00.webp'), hasLength(1));

      // The picture is shown while the prefetch still downloads it.
      final shown = source.pictureBytes('L02_00.webp');
      await Future<void>.delayed(Duration.zero);
      account.release.complete();

      expect(utf8.decode(await shown), 'bytes of img/L02_00.webp');
      await source.prefetched;

      expect(
          account.downloads.where((p) => p == 'img/L02_00.webp'), hasLength(1));
      expect(cache.writes['img/L02_00.webp'], 1);
    });

    test('a later fetch of the same path downloads again once the first ends',
        () async {
      final account =
          _SlowAccount(_manifest(pictures: {'L02_00.webp': 'pic-v1'}))
            ..release.complete();
      final cache = MemoryCourseCache();
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => account,
        cache: (_) async => cache,
      );
      await source.pictureBytes('L02_00.webp');
      cache.files.remove('img/L02_00.webp');
      await source.pictureBytes('L02_00.webp');
      expect(
          account.downloads.where((p) => p == 'img/L02_00.webp'), hasLength(2));
    });

    test(
        'a failed shared download fails every waiter and the next fetch retries',
        () async {
      var fail = true;
      final remote = _FlakyAccount(() => fail);
      final source = AccountCourseSource(
        uid: () => 'alice',
        remote: (_) => remote,
        cache: (_) async => MemoryCourseCache(),
      );
      final a = source.pictureBytes('L02_00.webp');
      final b = source.pictureBytes('L02_00.webp');
      await expectLater(a, throwsA(isA<StateError>()));
      await expectLater(b, throwsA(isA<StateError>()));
      expect(remote.pictureDownloads, 1);

      fail = false;
      expect(utf8.decode(await source.pictureBytes('L02_00.webp')), 'ok');
      expect(remote.pictureDownloads, 2);
    });
  });
}

/// An account whose picture download fails while [failing] is true.
class _FlakyAccount implements CourseRemote {
  _FlakyAccount(this.failing);

  final bool Function() failing;
  int pictureDownloads = 0;

  @override
  Future<CourseManifest?> manifest() async =>
      CourseManifest.fromJson(_manifest());

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    if (!path.startsWith('img/')) return _b('course file');
    pictureDownloads++;
    await Future<void>.delayed(Duration.zero);
    if (failing()) throw StateError('offline');
    return _b('ok');
  }
}
