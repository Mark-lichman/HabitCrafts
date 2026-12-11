// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Where the course material comes from (plan 2026-11-30-learning-mastery-build, Task 19,
// D4, End state 12). The course lives under the signed-in account, never in the repo:
//
// - Storage holds the files: `users/{uid}/course/jp_lessons.json`,
//   `users/{uid}/course/jp_grammar.json` and each picture at `users/{uid}/course/img/<file>`.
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

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'report_caught.dart';

/// The two course files the app reads.
const String kCourseLessonsFile = 'jp_lessons.json';
const String kCourseGrammarFile = 'jp_grammar.json';

/// Where the app reads the course material from. The app uses [AccountCourseSource]. Tests
/// pass their own.
abstract class CourseSource {
  /// Whose course this is right now: the signed-in uid for the account source. The catalog
  /// drops its parsed files when it changes, so a second account never sees the first one's.
  Object? get owner;

  /// The text of the course file [name] ([kCourseLessonsFile] or [kCourseGrammarFile]).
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

/// The manifest publish.py writes: a content hash per course file and per picture.
class CourseManifest {
  const CourseManifest({required this.files, required this.pictures});

  /// Reads the Firestore document's fields. Unknown keys are ignored. A missing or malformed
  /// map reads as empty. Each key becomes a path in the device cache, so a file key is kept
  /// only when it is [kCourseLessonsFile] or [kCourseGrammarFile], and a picture key only
  /// when it is a plain `.webp` name ([isPlainPictureName]).
  factory CourseManifest.fromJson(Map<String, Object?> json) => CourseManifest(
        files: _hashes(json['files'],
            (k) => k == kCourseLessonsFile || k == kCourseGrammarFile),
        pictures: _hashes(json['pictures'], isPlainPictureName),
      );

  /// Course file name to its hash.
  final Map<String, String> files;

  /// Picture file name (`L30_02.webp`) to its hash.
  final Map<String, String> pictures;

  /// True when [other] names the same files and pictures with the same hashes.
  bool sameHashes(CourseManifest other) =>
      mapEquals(files, other.files) && mapEquals(pictures, other.pictures);

  /// True when [name] is a plain picture file name such as `L30_02.webp`: it ends in
  /// `.webp`, has a name before it, and holds no `/`, no `\` and no `..`.
  static bool isPlainPictureName(String name) =>
      name.length > '.webp'.length &&
      name.endsWith('.webp') &&
      !name.contains('/') &&
      !name.contains(r'\') &&
      !name.contains('..');

  static Map<String, String> _hashes(
          Object? v, bool Function(String key) keep) =>
      v is Map
          ? {
              for (final e in v.entries)
                if (e.key is String &&
                    e.value is String &&
                    keep(e.key as String))
                  e.key as String: e.value as String,
            }
          : const {};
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
    this.manifestTimeout = const Duration(seconds: 10),
  })  : _uid = uid,
        _remote = remote,
        _cache = cache;

  final String? Function() _uid;
  final CourseRemote Function(String uid) _remote;
  final Future<CourseCache> Function(String uid) _cache;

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

  @override
  Future<String> readFile(String name) async {
    final synced = await _sync();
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

  /// The bytes of the picture [file]: the cached copy while it matches the manifest, else
  /// downloaded and cached. Offline, any cached copy.
  Future<Uint8List> pictureBytes(String file) async {
    final synced = await _sync();
    final path = 'img/$file';
    final want = synced.manifest?.pictures[file];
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

    try {
      synced.manifest = await remote.manifest().timeout(manifestTimeout);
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
        } catch (_) {
          // A copy from an earlier load still opens the course.
          if (await cache.read(e.key) == null) rethrow;
        }
      }
    }

    for (final name in const [kCourseLessonsFile, kCourseGrammarFile]) {
      if (await cache.read(name) == null) {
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

/// One account's sync: its cache, its manifest (null offline) and the hash each cached path
/// holds.
class _Synced {
  _Synced(this.cache, this.remote, this.have);

  final CourseCache cache;
  final CourseRemote remote;
  final Map<String, String> have;
  CourseManifest? manifest;

  /// True once a newer manifest replaced this sync. Its picture prefetch then stops, and a
  /// download still in flight writes neither the cache nor the index.
  bool superseded = false;

  /// True when the cache holds every course file of [m] at [m]'s hash.
  bool holdsFilesOf(CourseManifest m) =>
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
    final bytes = await remote.download(path);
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
