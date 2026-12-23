// Tests for a course deleted on the server (plan 2026-12-19-navigation-and-journeys,
// Task 19, End state 13, #566).
//
// When the manifest read succeeds and finds no manifest, and the materials read succeeds and
// finds no material this build can load, the course is gone from the account. The source
// deletes the cached course files and their index entries, and the learner reads
// CourseNoMaterial. Offline, or when the materials read fails, the cached copy stays. A
// manifest that Firestore answers from its offline cache counts as offline.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/course_source_firebase.dart';
import 'package:habit_craft/quiet_room/materials.dart';

const _dir = 'test/fixtures/course';

Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

/// The account's own course, which the test deletes by clearing [hasCourse].
class _Account implements CourseRemote {
  bool hasCourse = true;
  bool online = true;

  @override
  Future<CourseManifest?> manifest() async {
    if (!online) throw const SocketException('offline');
    return hasCourse
        ? CourseManifest.fromJson({
            'files': {
              kCourseLessonsFile: 'own-l',
              kCourseGrammarFile: 'own-g',
              kCourseLeanFile: 'own-lean',
            },
            'pictures': {'S_01.webp': 'pic-1'},
          })
        : null;
  }

  @override
  Stream<CourseManifest?> manifests() => const Stream.empty();

  @override
  Future<Uint8List> download(String path) async {
    if (!online) throw const SocketException('offline');
    if (path.startsWith('img/')) return Uint8List.fromList([1, 2, 3]);
    if (path == kCourseLeanFile) return Uint8List.fromList(utf8.encode('{}'));
    return _bytes(path);
  }
}

/// The account's material documents, empty unless a test adds one.
class _Materials implements MaterialsRemote {
  final List<CourseMaterial> list = [];
  bool online = true;
  int reads = 0;

  @override
  Future<List<CourseMaterial>> materials() async {
    reads++;
    if (!online) throw const SocketException('offline');
    return [...list];
  }

  @override
  Future<void> add(CourseMaterial material) async => list.add(material);

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) async =>
      throw StateError('no sample $sampleId');
}

AccountCourseSource _source(
        _Account account, _Materials materials, CourseCache cache) =>
    AccountCourseSource(
      uid: () => 'learner',
      remote: (_) => account,
      cache: (_) async => cache,
      materials: (_) => materials,
      starterLessons: () async => '{}',
    );

Map<String, Object?> _index(MemoryCourseCache cache) =>
    (json.decode(utf8.decode(cache.files['.index.json']!)) as Map)
        .cast<String, Object?>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A cache that holds the account's course, its lean file and one picture.
  Future<MemoryCourseCache> loaded(
      _Account account, _Materials materials) async {
    final cache = MemoryCourseCache(keepsOffline: true);
    final source = _source(account, materials, cache);
    await source.readFile(kCourseLessonsFile);
    await source.prefetched;
    expect(cache.files.keys,
        containsAll([kCourseLessonsFile, kCourseGrammarFile, kCourseLeanFile]));
    expect(cache.files.keys, contains('img/S_01.webp'));
    return cache;
  }

  test('a course deleted on the server leaves the phone', () async {
    final account = _Account();
    final materials = _Materials();
    final cache = await loaded(account, materials);

    account.hasCourse = false;
    await expectLater(
        _source(account, materials, cache).readFile(kCourseLessonsFile),
        throwsA(isA<CourseNoMaterial>()));
    expect(cache.files.keys, isNot(contains(kCourseLessonsFile)));
    expect(cache.files.keys, isNot(contains(kCourseGrammarFile)));
    expect(cache.files.keys, isNot(contains(kCourseLeanFile)));
    expect(cache.files.keys, isNot(contains('img/S_01.webp')));
    final index = _index(cache);
    expect(index.keys, isNot(contains(kCourseLessonsFile)));
    expect(index.keys, isNot(contains(kCourseGrammarFile)));
    expect(index.keys, isNot(contains(kCourseLeanFile)));
    expect(index.keys, isNot(contains('img/S_01.webp')));

    // A later load still finds nothing to open.
    await expectLater(
        _source(account, materials, cache).readFile(kCourseLessonsFile),
        throwsA(isA<CourseNoMaterial>()));
  });

  test('offline, the cached course stays', () async {
    final account = _Account();
    final materials = _Materials();
    final cache = await loaded(account, materials);

    account
      ..hasCourse = false
      ..online = false;
    materials.online = false;
    final text =
        await _source(account, materials, cache).readFile(kCourseLessonsFile);
    expect(text, utf8.decode(_bytes(kCourseLessonsFile)));
    expect(cache.files.keys, contains(kCourseGrammarFile));
    expect(_index(cache).keys, contains(kCourseLessonsFile));
  });

  test('offline for the manifest alone, the cached course stays', () async {
    final account = _Account();
    final materials = _Materials();
    final cache = await loaded(account, materials);

    account
      ..hasCourse = false
      ..online = false;
    final text =
        await _source(account, materials, cache).readFile(kCourseLessonsFile);
    expect(text, utf8.decode(_bytes(kCourseLessonsFile)));
    expect(materials.reads, 0, reason: 'a cached course is not replaced');
  });

  test('a failed materials read keeps the cached course', () async {
    final account = _Account();
    final materials = _Materials();
    final cache = await loaded(account, materials);

    account.hasCourse = false;
    materials.online = false;
    final text =
        await _source(account, materials, cache).readFile(kCourseLessonsFile);
    expect(text, utf8.decode(_bytes(kCourseLessonsFile)));
    expect(materials.reads, 1);
    expect(cache.files.keys,
        containsAll([kCourseLessonsFile, kCourseGrammarFile, kCourseLeanFile]));
    expect(_index(cache).keys, contains(kCourseLessonsFile));
  });

  test('a cache that cannot delete still tells the learner to pick material',
      () async {
    final account = _Account();
    final materials = _Materials();
    final memory = await loaded(account, materials);
    final cache = _NoDeleteCache(memory);

    account.hasCourse = false;
    await expectLater(
        _source(account, materials, cache).readFile(kCourseLessonsFile),
        throwsA(isA<CourseNoMaterial>()));
  });

  test('an account with no course writes no index on each load', () async {
    final account = _Account()..hasCourse = false;
    final materials = _Materials();
    final cache = _CountingCache(MemoryCourseCache(keepsOffline: true));
    final source = _source(account, materials, cache);

    for (var i = 0; i < 3; i++) {
      await expectLater(source.readFile(kCourseLessonsFile),
          throwsA(isA<CourseNoMaterial>()));
    }
    expect(materials.reads, 3, reason: 'each failed load runs again');
    expect(cache.indexWrites, 0);
    expect(cache.inner.files.keys, isNot(contains('.index.json')));
  });

  test('a deleted course writes the index once, then not again', () async {
    final account = _Account();
    final materials = _Materials();
    final cache = _CountingCache(await loaded(account, materials));

    account.hasCourse = false;
    final source = _source(account, materials, cache);
    await expectLater(
        source.readFile(kCourseLessonsFile), throwsA(isA<CourseNoMaterial>()));
    expect(cache.indexWrites, 1);
    await expectLater(
        source.readFile(kCourseLessonsFile), throwsA(isA<CourseNoMaterial>()));
    expect(cache.indexWrites, 1);
  });

  group('the Firebase manifest read', () {
    test('a reply from the server reads as the manifest', () {
      expect(serverManifest(fromCache: false, data: null), isNull);
      final m = serverManifest(fromCache: false, data: {
        'files': {kCourseLessonsFile: 'h'},
      });
      expect(m!.files, {kCourseLessonsFile: 'h'});
    });

    test("a reply from Firestore's offline cache reads as offline", () {
      expect(() => serverManifest(fromCache: true, data: null),
          throwsA(isA<CourseUnavailable>()));
      expect(
          () => serverManifest(fromCache: true, data: {
                'files': {kCourseLessonsFile: 'h'},
              }),
          throwsA(isA<CourseUnavailable>()));
    });
  });
}

/// A cache that counts its writes of the index file.
class _CountingCache implements CourseCache {
  _CountingCache(this.inner);

  final MemoryCourseCache inner;
  int indexWrites = 0;

  @override
  bool get keepsOffline => inner.keepsOffline;

  @override
  Future<Uint8List?> read(String path) => inner.read(path);

  @override
  Future<void> write(String path, Uint8List bytes) {
    if (path == '.index.json') indexWrites++;
    return inner.write(path, bytes);
  }

  @override
  Future<void> delete(String path) => inner.delete(path);
}

/// A cache whose every delete fails.
class _NoDeleteCache implements CourseCache {
  _NoDeleteCache(this.inner);

  final MemoryCourseCache inner;

  @override
  bool get keepsOffline => inner.keepsOffline;

  @override
  Future<Uint8List?> read(String path) => inner.read(path);

  @override
  Future<void> write(String path, Uint8List bytes) => inner.write(path, bytes);

  @override
  Future<void> delete(String path) async => throw StateError('locked: $path');
}
