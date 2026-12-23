// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Where the course material comes from (plan 2026-11-30-learning-mastery-build, Task 19,
// D4, End state 12). An account's own course lives under that account, never in the repo:
//
// - Storage holds the files: `users/{uid}/course/jp_lessons.json`,
//   `users/{uid}/course/jp_grammar.json` and each picture at `users/{uid}/course/img/<file>`.
//   A course may also hold the optional lean file `users/{uid}/course/jp_lessons_lean.json`
//   (plan 2026-12-16-lessons-and-learning-tree, Task 19). A manifest without it still loads.
// - Firestore holds the manifest, `users/{uid}/jp_course/manifest`: a content hash per file
//   and per picture. pipeline/jp/publish.py writes the files first and the manifest last.
//
// [AccountCourseSource] reads the manifest at the first read of an app run and downloads only
// the files whose hash changed into a [CourseCache]. On the phone that cache is a folder on
// disk, so after the first load the course opens offline: a failed manifest read falls back
// to the cached copy. While the app runs it also watches the manifest (plan
// 2026-12-09-starter-tree, Task 1): a new upload drops the sync and emits on
// [AccountCourseSource.changes], so the phone and the web open on one account both load the
// new course with no restart. Offline, the watch delivers nothing new and the cached copy
// stays. Pictures are fetched into the same cache in the background after the first
// load, and a picture shows from the cache ([CoursePicture]). Only the owner may read these
// paths (firebase/storage.rules, firebase/firestore.rules).
//
// An account with no manifest studies its material instead (plan 2026-12-11-onboarding,
// Task 7, materials.dart): the starter course from the app bundle and each sample it added
// from Storage `samples/jp/{sampleId}/`, joined into the same two files in the same cache. An
// account with its own course keeps it unchanged: its materials are never read. With no
// course and no material, the load fails with [CourseNoMaterial].

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'lessons/lesson_model.dart' show kCourseLeanFile;
import 'materials.dart';
import 'report_caught.dart';

export 'lessons/lesson_model.dart' show kCourseLeanFile;

/// The two course files every course has. An account's own course may also hold the
/// optional lean file, [kCourseLeanFile] (plan 2026-12-16-lessons-and-learning-tree,
/// Task 19).
const String kCourseLessonsFile = 'jp_lessons.json';
const String kCourseGrammarFile = 'jp_grammar.json';

/// Where the app reads the course material from. The app uses [AccountCourseSource]. Tests
/// pass their own.
abstract class CourseSource {
  /// Whose course this is right now: the signed-in uid for the account source. The catalog
  /// drops its parsed files when it changes, so a second account never sees the first one's.
  Object? get owner;

  /// The text of the course file [name] ([kCourseLessonsFile], [kCourseGrammarFile] or
  /// [kCourseLeanFile]). A course with no lean file throws [CourseUnavailable] for it.
  Future<String> readFile(String name);

  /// The picture file [file], such as `L30_02.webp`.
  ImageProvider picture(String file);
}

/// A [CourseSource] that tells when the course it serves changed while the app runs, such
/// as a new upload from the pipeline. [LessonCatalog] drops its parsed files on each change.
abstract interface class CourseChanges {
  /// One event per change. The next read loads the new course.
  Stream<void> get changes;

  /// Starts the watch again for the signed-in account whose course is loaded, if it stopped.
  /// A reader that keeps its parsed files calls it, because it reads no file that would
  /// start the watch, such as after a sign-out and sign-in of the same account.
  void watch();
}

/// No course could be loaded: signed out, no course on the account, or offline before the
/// first load.
class CourseUnavailable implements Exception {
  const CourseUnavailable(this.message);

  final String message;

  @override
  String toString() => 'CourseUnavailable: $message';
}

/// What a learner with no course and no material reads (plan 2026-12-11-onboarding, Task 7,
/// #327).
const String kPickMaterialLine = 'Pick a sample or the starter course to begin';

/// The account has no course of its own and no material: nothing to study until the learner
/// picks a sample or the starter course.
class CourseNoMaterial extends CourseUnavailable {
  const CourseNoMaterial() : super(kPickMaterialLine);
}

/// True when [name] may become a file name in the device cache (plan
/// 2026-12-11-onboarding, Task 20, #418). It refuses a name that is empty, starts with a
/// dot, holds `/`, `\` or `..`, or holds a control character. Every manifest file key and
/// picture key, from the account's course or a sample, and every picture asked for by name
/// passes it before any cache path is built.
bool isCourseFileName(String name) {
  if (name.isEmpty || name.startsWith('.')) return false;
  if (name.contains('/') || name.contains(r'\') || name.contains('..')) {
    return false;
  }
  for (final c in name.codeUnits) {
    if (c < 0x20 || (c >= 0x7f && c <= 0x9f)) return false;
  }
  return true;
}

/// A course file name [isCourseFileName] refused. It is reported and skipped, never
/// written.
class CourseFileNameRefused implements Exception {
  const CourseFileNameRefused(this.name, this.where);

  /// The refused name.
  final String name;

  /// Where the name came from, such as a manifest's `pictures`.
  final String where;

  @override
  String toString() => 'CourseFileNameRefused: ${json.encode(name)} in $where';
}

/// Reports the refused [name] from [where] through the crash path.
void _reportRefusedName(String name, String where) =>
    reportCaught(CourseFileNameRefused(name, where), StackTrace.current,
        reason: 'course file name refused');

/// The manifest publish.py writes: a content hash per course file and per picture.
class CourseManifest {
  const CourseManifest({required this.files, required this.pictures});

  /// Reads the Firestore document's fields, or a sample's manifest file. Unknown keys are
  /// ignored. A missing or malformed map reads as empty. Each key becomes a path in the
  /// device cache, so a key [isCourseFileName] refuses is skipped and reported. Of the
  /// rest, a file key is kept only when it is in [courseFiles], and a picture key only when
  /// it is a plain `.webp` name ([isPlainPictureName]).
  factory CourseManifest.fromJson(Map<String, Object?> json) => CourseManifest(
        files: _hashes(json['files'], 'files', courseFiles.contains),
        pictures: _hashes(json['pictures'], 'pictures', isPlainPictureName),
      );

  /// The file keys a manifest may name: the two course files and the optional lean file.
  static const Set<String> courseFiles = {
    kCourseLessonsFile,
    kCourseGrammarFile,
    kCourseLeanFile,
  };

  /// Course file name to its hash.
  final Map<String, String> files;

  /// Picture file name (`L30_02.webp`) to its hash.
  final Map<String, String> pictures;

  /// True when [other] names the same files and pictures with the same hashes.
  bool sameHashes(CourseManifest other) =>
      mapEquals(files, other.files) && mapEquals(pictures, other.pictures);

  /// True when [name] is a plain picture file name such as `L30_02.webp`: it ends in
  /// `.webp`, has a name before it, and passes [isCourseFileName].
  static bool isPlainPictureName(String name) =>
      name.length > '.webp'.length &&
      name.endsWith('.webp') &&
      isCourseFileName(name);

  /// The string keys of the map [v] that [keep] accepts, to their string hashes. A key
  /// [isCourseFileName] refuses is reported as from [section] and skipped.
  static Map<String, String> _hashes(
      Object? v, String section, bool Function(String key) keep) {
    if (v is! Map) return const {};
    final out = <String, String>{};
    for (final e in v.entries) {
      final key = e.key;
      if (key is! String) continue;
      if (!isCourseFileName(key)) {
        _reportRefusedName(key, 'the course manifest $section');
        continue;
      }
      final hash = e.value;
      if (hash is String && keep(key)) out[key] = hash;
    }
    return out;
  }
}

/// The account's copy of the course: the manifest and the files it names.
abstract class CourseRemote {
  /// The manifest, or null when the account has no course.
  Future<CourseManifest?> manifest();

  /// The manifest each time it changes, starting with the one there now (plan
  /// 2026-12-09-starter-tree, Task 1). Null when the account has no course. The end of the
  /// stream stops the watch until the next read starts a new one. An error stops it until the
  /// next load, or until the account signs out or switches.
  Stream<CourseManifest?> manifests();

  /// The bytes of [path] under the account's course folder: a course file name, or
  /// `img/<file>` for a picture.
  Future<Uint8List> download(String path);
}

/// The device's copy of the course, keyed by the same paths as [CourseRemote.download].
abstract class CourseCache {
  /// The cached bytes of [path], or null.
  Future<Uint8List?> read(String path);

  /// Saves [bytes] as [path]. A failed write keeps the old copy.
  Future<void> write(String path, Uint8List bytes);

  /// Removes [path]. A path the cache does not hold is no error.
  Future<void> delete(String path);

  /// True when the copy outlives the app run (a folder on the phone). The source fetches
  /// every picture in the background only into a cache that keeps them.
  bool get keepsOffline;
}

/// A [CourseCache] in memory: the web's cache, and the tests' device.
class MemoryCourseCache implements CourseCache {
  MemoryCourseCache({this.keepsOffline = false});

  /// The cached files, by path.
  final Map<String, Uint8List> files = {};

  @override
  final bool keepsOffline;

  @override
  Future<Uint8List?> read(String path) async => files[path];

  @override
  Future<void> write(String path, Uint8List bytes) async => files[path] = bytes;

  @override
  Future<void> delete(String path) async => files.remove(path);
}

/// The path of the cache's own record of which hash each cached path holds.
const String _indexPath = '.index.json';

/// The course of the signed-in account, cached on the device.
///
/// While the app runs, the source watches the signed-in account's manifest
/// ([CourseRemote.manifests]) from its first read on. When a manifest arrives whose hashes
/// differ from the loaded one, the source drops that account's sync and emits on [changes],
/// so the next read loads the new course. A watch error, a null manifest or a manifest equal
/// to the loaded one changes nothing: offline, the cached copy stays.
class AccountCourseSource implements CourseSource, CourseChanges {
  AccountCourseSource({
    required String? Function() uid,
    required CourseRemote Function(String uid) remote,
    required Future<CourseCache> Function(String uid) cache,
    MaterialsRemote Function(String uid)? materials,
    Future<String> Function() starterLessons = loadStarterLessons,
    this.manifestTimeout = const Duration(seconds: 10),
  })  : _uid = uid,
        _remote = remote,
        _cache = cache,
        _materials = materials,
        _starterLessons = starterLessons;

  final String? Function() _uid;
  final CourseRemote Function(String uid) _remote;
  final Future<CourseCache> Function(String uid) _cache;

  /// The account's materials, read when it has no manifest. Null reads none, as before
  /// materials existed.
  final MaterialsRemote Function(String uid)? _materials;

  /// The starter course's words file ([loadStarterLessons] in the app).
  final Future<String> Function() _starterLessons;

  /// How long the manifest read may take before the cached copy is used.
  final Duration manifestTimeout;

  /// One sync per account while its manifest stays the same. A failed sync is dropped, so the
  /// next read retries, and so is a sync whose manifest a newer one replaced.
  final Map<String, Future<_Synced>> _synced = {};

  /// The manifest watch of the signed-in account, and whose it is.
  StreamSubscription<CourseManifest?>? _watch;
  String? _watchedUid;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  /// The background picture fetch of the last sync, for tests to await.
  @visibleForTesting
  Future<void> prefetched = Future.value();

  @override
  Object? get owner => _uid();

  /// Signed out, or with no loaded course, it does nothing: the next read starts the watch.
  @override
  void watch() {
    final uid = _uid();
    if (uid == null || uid.isEmpty || !_synced.containsKey(uid)) return;
    _startWatch(uid);
  }

  /// Loads the signed-in account's course again at the next read, and emits on [changes].
  /// Call it after the learner adds a material, so the catalog takes it in.
  void refresh() {
    final uid = _uid();
    if (uid == null || uid.isEmpty) return;
    final dropped = _synced.remove(uid);
    if (dropped != null) {
      unawaited(
          dropped.then((s) => s.superseded = true, onError: (Object _) {}));
    }
    _generation++;
    _changes.add(null);
  }

  @override
  Future<String> readFile(String name) async {
    final synced = await _sync();
    // The lean file is served only while the loaded course has one, so a lean file cached
    // from an older upload never stands in for a course that dropped it.
    if (name == kCourseLeanFile && !synced.have.containsKey(kCourseLeanFile)) {
      throw const CourseUnavailable('this course has no $kCourseLeanFile');
    }
    final bytes = await synced.cache.read(name);
    if (bytes == null) {
      throw CourseUnavailable('$name is not on this account or on this device');
    }
    return utf8.decode(bytes);
  }

  @override
  ImageProvider picture(String file) =>
      CoursePicture(this, file, owner, generation: _generation);

  /// Bumped each time a manifest from the watch replaces the one the loaded course was
  /// checked against. [CoursePicture] keys the image cache by it, so a re-uploaded picture
  /// with the same file name decodes again in place of the old image.
  int _generation = 0;

  /// The bytes of the picture [file]: the cached copy while it matches the manifest (or the
  /// sample's manifest, for a sample's picture), else downloaded and cached. Offline, any
  /// cached copy. A name [isCourseFileName] refuses is reported and throws
  /// [CourseUnavailable] before any cache read or download.
  Future<Uint8List> pictureBytes(String file) async {
    if (!isCourseFileName(file)) {
      _reportRefusedName(file, 'a picture asked for by name');
      throw CourseUnavailable(
          'not a course picture name: ${json.encode(file)}');
    }
    final synced = await _sync();
    final path = 'img/$file';
    final want =
        synced.manifest?.pictures[file] ?? synced.samplePictures[path]?.hash;
    final cached = await synced.cache.read(path);
    if (cached != null && (want == null || synced.have[path] == want)) {
      return cached;
    }
    try {
      return await synced.fetch(path, want);
    } catch (_) {
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<_Synced> _sync() {
    final uid = _uid();
    if (uid == null || uid.isEmpty) {
      _stopWatch();
      return Future.error(
          const CourseUnavailable('sign in to load your course material'));
    }
    final running = _synced[uid];
    if (running != null) {
      _startWatch(uid);
      return running;
    }
    // A new load also retries a watch that failed.
    if (_watchFailedFor == uid) _watchFailedFor = null;
    _startWatch(uid);
    return _synced[uid] = _load(uid).catchError((Object e) {
      _synced.remove(uid);
      throw e;
    });
  }

  /// The account whose watch ended in an error while it was signed in. Its watch starts again
  /// with its next load, or after a sign-out or account switch stops the watch, not with
  /// every read, so a refused listener is not reopened per picture.
  String? _watchFailedFor;

  /// The newest manifest the watch delivered, and for whom.
  CourseManifest? _latest;
  String? _latestFor;

  /// Watches [uid]'s manifest, and stops any other account's watch.
  void _startWatch(String uid) {
    if (_watchedUid == uid && _watch != null) return;
    if (_watchFailedFor == uid) return;
    _stopWatch();
    late final StreamSubscription<CourseManifest?> sub;
    void ended({required bool failed}) {
      if (!identical(_watch, sub)) return;
      _watch = null;
      _watchedUid = null;
      // Firestore refuses the listener when the account signs out. That refusal must not
      // hold the watch off once the same account signs in again.
      if (failed && _uid() == uid) _watchFailedFor = uid;
    }

    try {
      sub = _remote(uid).manifests().listen(
            (m) => _arrived(uid, m),
            // Offline or refused: the cached copy stays.
            onError: (Object _) => ended(failed: true),
            onDone: () => ended(failed: false),
            cancelOnError: true,
          );
    } catch (e, s) {
      reportCaught(e, s, reason: 'course manifest watch');
      _watchFailedFor = uid;
      return;
    }
    _watch = sub;
    _watchedUid = uid;
  }

  /// Stops the watch on sign-out or an account switch. [_startWatch] checks
  /// [_watchFailedFor] before it calls this, so clearing it here never reopens a refused
  /// watch per read.
  void _stopWatch() {
    final sub = _watch;
    _watch = null;
    _watchedUid = null;
    _watchFailedFor = null;
    _latest = null;
    _latestFor = null;
    if (sub != null) unawaited(sub.cancel());
  }

  /// A manifest from the watch. Once [uid]'s sync has loaded, a manifest that differs from
  /// the loaded one drops the sync and emits on [changes]. A null manifest (the course was
  /// removed, or the listener has no copy yet) changes nothing.
  void _arrived(String uid, CourseManifest? manifest) {
    if (manifest == null || _uid() != uid) return;
    _latest = manifest;
    _latestFor = uid;
    final loading = _synced[uid];
    // Nothing loaded: the next read loads the newest manifest anyway.
    if (loading == null) return;
    loading.then((synced) {
      final latest = _latest;
      if (!identical(_synced[uid], loading) ||
          _uid() != uid ||
          _latestFor != uid ||
          latest == null) {
        return;
      }
      final loaded = synced.manifest;
      if (loaded != null && loaded.sameHashes(latest)) return;
      if (loaded == null && synced.holdsFilesOf(latest)) {
        // Loaded offline, and the cached files are the newest: keep them, and check the
        // pictures against the manifest from now on.
        synced.manifest = latest;
        // A picture shown offline came from any cached copy, which this manifest may
        // replace.
        _generation++;
        if (synced.cache.keepsOffline) prefetched = synced.prefetchPictures();
        return;
      }
      // The old sync's picture prefetch stops, so it never meets the new sync's on one
      // `.part` file.
      synced.superseded = true;
      _synced.remove(uid);
      _generation++;
      _changes.add(null);
    }, onError: (Object _) {
      // A failed load is dropped already, so the next read loads the newest manifest.
    });
  }

  Future<_Synced> _load(String uid) async {
    final cache = await _cache(uid);
    final remote = _remote(uid);
    final synced = _Synced(cache, remote, await _readIndex(cache));

    var manifestRead = false;
    try {
      synced.manifest = await remote.manifest().timeout(manifestTimeout);
      manifestRead = true;
    } catch (_) {
      // Offline, or the read failed: the cached copy below stands in.
      synced.manifest = null;
    }

    final manifest = synced.manifest;
    if (manifest != null) {
      for (final e in manifest.files.entries) {
        if (synced.have[e.key] == e.value && await cache.read(e.key) != null) {
          continue;
        }
        try {
          await synced.fetch(e.key, e.value);
        } catch (e2, s) {
          // A copy from an earlier load still opens the course.
          if (await cache.read(e.key) != null) continue;
          // The lean file is optional: without it the lessons come from the course files.
          if (e.key != kCourseLeanFile) rethrow;
          reportCaught(e2, s, reason: 'course lean file download');
        }
      }
      // A course without the lean file drops the record of one from an earlier upload.
      if (!manifest.files.containsKey(kCourseLeanFile) &&
          synced.have.remove(kCourseLeanFile) != null) {
        try {
          await synced.saveIndex();
        } catch (e, s) {
          // The removal above stands for this session, so a failed write never closes a
          // course whose files are all cached.
          reportCaught(e, s, reason: 'course lean index drop');
        }
      }
    }

    // No course of its own: the account's materials. Offline with a cached copy, the copy
    // stands, so a course of the account's own is never replaced by its materials.
    var materials = _MaterialsLoad.notRead;
    final readMaterials = _materials;
    if (manifest == null &&
        readMaterials != null &&
        (manifestRead || await cache.read(kCourseLessonsFile) == null)) {
      materials = await _loadMaterials(synced, readMaterials(uid));
    }

    // The server answered with no course and no material: the course was deleted, so its
    // cached copy leaves the device (#566). Offline, or a failed materials read, keeps it.
    if (manifestRead && manifest == null && materials == _MaterialsLoad.none) {
      await synced.dropCourse();
      throw const CourseNoMaterial();
    }

    for (final name in const [kCourseLessonsFile, kCourseGrammarFile]) {
      if (await cache.read(name) == null) {
        if (manifest == null && materials == _MaterialsLoad.none) {
          throw const CourseNoMaterial();
        }
        throw CourseUnavailable(manifest == null
            ? 'no course material on this device yet: connect once to load it'
            : 'the course on this account has no $name');
      }
    }

    if (manifest != null && cache.keepsOffline) {
      prefetched = synced.prefetchPictures();
    }
    return synced;
  }

  /// Joins the starter course and the samples the account added into the cache's two course
  /// files. A failed materials read leaves the cache as it is. A sample that does not load
  /// is reported and left out, so the rest still opens. Nothing loaded leaves the cache as it
  /// is too.
  Future<_MaterialsLoad> _loadMaterials(
      _Synced synced, MaterialsRemote remote) async {
    final List<CourseMaterial> all;
    try {
      all = await remote.materials().timeout(manifestTimeout);
    } catch (_) {
      // Offline, or the read failed: the cached copy stands in.
      return _MaterialsLoad.notRead;
    }
    final chosen = [
      for (final m in all)
        if (m.loadable) m
    ];
    if (chosen.isEmpty) return _MaterialsLoad.none;

    Map<String, Object?>? starter;
    final samples = <SampleCourse>[];
    final pictures = <String, ({String sampleId, String? hash})>{};
    final seen = <String>{};
    for (final m in chosen) {
      if (m.kind == MaterialKind.starter) {
        if (starter != null) continue;
        try {
          starter = _jsonObject(await _starterLessons(), kStarterCourseAsset);
        } catch (e, s) {
          reportCaught(e, s, reason: 'starter course load');
        }
        continue;
      }
      final id = m.sampleId!;
      if (!seen.add(id)) continue;
      try {
        final sample = await synced.sample(id, remote, manifestTimeout);
        samples.add(sample.course);
        for (final e in sample.pictures.entries) {
          // The sample's manifest already skipped a refused name. Checked again here,
          // where the cache path is built.
          if (!isCourseFileName(e.key)) continue;
          pictures.putIfAbsent(
              'img/${e.key}', () => (sampleId: id, hash: e.value));
        }
      } catch (e, s) {
        reportCaught(e, s, reason: 'course sample load');
      }
    }
    if (starter == null && samples.isEmpty) return _MaterialsLoad.notRead;

    final joined = composeCourse(starterLessons: starter, samples: samples);
    final cache = synced.cache;
    await cache.write(
        kCourseLessonsFile, Uint8List.fromList(utf8.encode(joined.lessons)));
    await cache.write(
        kCourseGrammarFile, Uint8List.fromList(utf8.encode(joined.grammar)));
    // The joined files match no course manifest, so a course uploaded later downloads its
    // own files again. Materials have no lean file, so a cached one is no longer served.
    synced.have
      ..remove(kCourseLessonsFile)
      ..remove(kCourseGrammarFile)
      ..remove(kCourseLeanFile);
    await synced.saveIndex();
    synced.materials = remote;
    synced.samplePictures = pictures;
    return _MaterialsLoad.loaded;
  }

  static Future<Map<String, String>> _readIndex(CourseCache cache) async {
    try {
      final raw = await cache.read(_indexPath);
      if (raw == null) return {};
      final doc = json.decode(utf8.decode(raw));
      return doc is Map
          ? {
              for (final e in doc.entries)
                if (e.key is String && e.value is String)
                  e.key as String: e.value as String,
            }
          : {};
    } catch (_) {
      // A damaged index only costs a fresh download.
      return {};
    }
  }
}

/// How a load of the account's materials ended.
enum _MaterialsLoad {
  /// Not read, the read failed, or nothing it names loaded: the cached copy stands.
  notRead,

  /// Read, and the account has no material this build can load.
  none,

  /// The materials are joined into the cache's course files.
  loaded,
}

Map<String, Object?> _jsonObject(String raw, String where) {
  final doc = json.decode(raw);
  if (doc is! Map) {
    throw FormatException('$where: the top level is not an object');
  }
  return doc.cast<String, Object?>();
}

/// One account's sync: its cache, its manifest (null offline) and the hash each cached path
/// holds.
class _Synced {
  _Synced(this.cache, this.remote, this.have);

  final CourseCache cache;
  final CourseRemote remote;
  final Map<String, String> have;
  CourseManifest? manifest;

  /// The materials the course was joined from, or null for the account's own course.
  MaterialsRemote? materials;

  /// Each sample picture's path (`img/<file>`) to its sample and its hash in the sample's
  /// manifest. Such a picture downloads from the sample's folder.
  Map<String, ({String sampleId, String? hash})> samplePictures = const {};

  /// Saves the record of which hash each cached path holds.
  Future<void> saveIndex() => _saveIndex();

  /// Deletes the cached course files, the pictures the index names, and their index
  /// entries. The cached samples stay. A failed delete or index write is reported and
  /// skipped, so the learner still reads [CourseNoMaterial]. The index is written only when
  /// an entry left it, so an account with no course pays no index write per load.
  Future<void> dropCourse() async {
    final paths = {
      kCourseLessonsFile,
      kCourseGrammarFile,
      kCourseLeanFile,
      for (final k in have.keys)
        if (!k.startsWith('samples/')) k,
    };
    var indexChanged = false;
    for (final path in paths) {
      if (have.remove(path) != null) indexChanged = true;
      try {
        await cache.delete(path);
      } catch (e, s) {
        reportCaught(e, s, reason: 'deleted course file drop');
      }
    }
    if (!indexChanged) return;
    try {
      await _saveIndex();
    } catch (e, s) {
      reportCaught(e, s, reason: 'deleted course index drop');
    }
  }

  /// The sample [id]'s course files and its pictures' hashes. Each file is cached under
  /// `samples/<id>/` and downloaded again only when the sample's manifest names a new hash.
  /// Offline, or with no manifest, the cached copy stands in. A sample with no words file
  /// throws.
  Future<({SampleCourse course, Map<String, String> pictures})> sample(
      String id, MaterialsRemote from, Duration timeout) async {
    if (!isSampleId(id)) throw CourseUnavailable('not a sample id: $id');
    CourseManifest? m;
    try {
      final raw =
          await from.downloadSample(id, kSampleManifestFile).timeout(timeout);
      m = CourseManifest.fromJson(
          _jsonObject(utf8.decode(raw), kSampleManifestFile));
    } catch (_) {
      // Offline, or no manifest: the cached files stand in.
      m = null;
    }

    Future<Map<String, Object?>?> file(String name) async {
      final key = 'samples/$id/$name';
      final hash = m?.files[name];
      Uint8List? bytes;
      if (hash != null && have[key] == hash) bytes = await cache.read(key);
      if (bytes == null && hash != null) {
        try {
          bytes = await from.downloadSample(id, name);
          await cache.write(key, bytes);
          have[key] = hash;
          await _saveIndex();
        } catch (_) {
          bytes = null;
        }
      }
      bytes ??= await cache.read(key);
      return bytes == null ? null : _jsonObject(utf8.decode(bytes), key);
    }

    final lessons = await file(kCourseLessonsFile);
    if (lessons == null) {
      throw CourseUnavailable('sample $id has no $kCourseLessonsFile');
    }
    return (
      course: SampleCourse(
          id: id, lessons: lessons, grammar: await file(kCourseGrammarFile)),
      pictures: m?.pictures ?? const <String, String>{},
    );
  }

  /// True once a newer manifest replaced this sync. Its picture prefetch then stops, and a
  /// download still in flight writes neither the cache nor the index.
  bool superseded = false;

  /// True when the cache holds every course file of [m] at [m]'s hash, and holds the lean
  /// file only when [m] names one. A cached lean file that [m] drops fails the check, so the
  /// source loads the course again and that load removes the lean record.
  bool holdsFilesOf(CourseManifest m) =>
      have.containsKey(kCourseLeanFile) ==
          m.files.containsKey(kCourseLeanFile) &&
      m.files.entries.every((e) => have[e.key] == e.value);

  /// The tail of the index writes, so two writes never interleave.
  Future<void> _indexTail = Future.value();

  /// The download of each path now in flight.
  final Map<String, Future<Uint8List>> _inFlight = {};

  /// Downloads [path], caches it and records [hash] for it. One download runs per path at a
  /// time: a second caller (a shown picture while the prefetch fetches it) shares it, so two
  /// writers never meet on one `.part` file. A finished or failed download is dropped, so a
  /// later call downloads again.
  Future<Uint8List> fetch(String path, String? hash) {
    final running = _inFlight[path];
    if (running != null) return running;
    final run = _download(path, hash);
    _inFlight[path] = run;
    run.then((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_inFlight[path], run)) _inFlight.remove(path);
    });
    return run;
  }

  Future<Uint8List> _download(String path, String? hash) async {
    final fromSample = samplePictures[path];
    final bytes = fromSample != null && materials != null
        ? await materials!.downloadSample(fromSample.sampleId, path)
        : await remote.download(path);
    // A newer manifest replaced this sync while the download ran. Its index and its bytes
    // may be older than the new sync's, so it writes neither.
    if (superseded) return bytes;
    await cache.write(path, bytes);
    if (hash != null) {
      have[path] = hash;
      await _saveIndex();
    }
    return bytes;
  }

  Future<void> _saveIndex() {
    final run = _indexTail.then((_) => cache.write(
        _indexPath, Uint8List.fromList(utf8.encode(json.encode(have)))));
    _indexTail = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  /// Fetches every picture the manifest names and the cache lacks, a few at a time. A
  /// failure is reported and skipped: the picture is fetched again when it is shown. A
  /// superseded sync fetches nothing more.
  Future<void> prefetchPictures() async {
    final want = [
      for (final e in manifest!.pictures.entries)
        if (have['img/${e.key}'] != e.value) e,
    ];
    var next = 0;
    Future<void> worker() async {
      while (!superseded && next < want.length) {
        final e = want[next++];
        // A shown picture may have fetched it since the list was made.
        if (have['img/${e.key}'] == e.value) continue;
        try {
          await fetch('img/${e.key}', e.value);
        } catch (error, stack) {
          reportCaught(error, stack, reason: 'course picture prefetch');
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
  }
}

/// A course picture, read from the device cache ([AccountCourseSource.pictureBytes]). Two
/// pictures are equal when they name the same file of the same account and course upload.
@immutable
class CoursePicture extends ImageProvider<CoursePicture> {
  const CoursePicture(this.source, this.file, this.owner,
      {this.generation = 0});

  final AccountCourseSource source;
  final String file;

  /// The account the picture belongs to, so the image cache never shows another account's.
  final Object? owner;

  /// The source's course upload count when the picture was made, so the image cache never
  /// shows a picture from an older upload.
  final int generation;

  @override
  Future<CoursePicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<CoursePicture>(this);

  @override
  ImageStreamCompleter loadImage(
          CoursePicture key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: _decode(decode),
        scale: 1.0,
        debugLabel: file,
      );

  Future<ui.Codec> _decode(ImageDecoderCallback decode) async {
    final bytes = await source.pictureBytes(file);
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) =>
      other is CoursePicture &&
      identical(other.source, source) &&
      other.file == file &&
      other.owner == owner &&
      other.generation == generation;

  @override
  int get hashCode =>
      Object.hash(identityHashCode(source), file, owner, generation);

  @override
  String toString() => 'CoursePicture($file)';
}
