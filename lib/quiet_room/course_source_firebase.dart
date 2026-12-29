// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The app's course source: the signed-in account's course in Firebase (plan
// 2026-11-30-learning-mastery-build, Task 19). The manifest is the Firestore document
// `users/{uid}/jp_course/manifest`, and the files sit under `users/{uid}/course/` in Storage.
// Both are owner-only (firebase/firestore.rules, firebase/storage.rules). The same snapshot
// listener on the manifest runs on the phone and the web, so both pick up a new upload. An
// anonymous sign-in (the speaking drill's) counts as signed out, as the rules treat it.
//
// An account with no manifest studies its material (plan 2026-12-11-onboarding, Task 7): the
// documents under `users/{uid}/jp_materials/`, owner-only, and the samples in Storage under
// `samples/jp/{sampleId}/`, which any signed-in learner reads ([FirebaseMaterials]).
//
// A learner's own sheet joins the lessons only once the learner taps Looks right (plan
// 2026-12-16-sheet-upload-and-extraction, Task 4, D3, PIN-3). [ReadySheets] reads the lean
// records of each `sheet` material whose `status` is `ready`, from
// `users/{uid}/sheets/{id}/lean.json`, and skips every other status. Each comes as a
// `ReadySheet` with its material's skill map and subject (plan
// 2026-12-26-two-trees-and-design-gaps, Task 2.1, PIN-2). The lesson building
// adds them after the course's own sheets (`courseLessonSheets` in lesson_builder.dart).
// Nothing rewrites a ready sheet's lean file, so the first read is cached on the device. A
// cached ready sheet opens with no Storage read whenever Firestore lists it, from its own
// cache or the server. Each Firestore and Storage read stops at [ReadySheets.timeout], so a
// stalled read never holds the lesson load.

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'course_cache_device.dart';
import 'course_source.dart';
import 'lessons/lesson_model.dart' show LeanDoc, LeanSheet;
import 'lessons/skill_mapping.dart' show ReadySheet, uploadTitleOf;
import 'materials.dart';
import 'report_caught.dart';
import 'sheets/sheet_upload.dart' show sheetFolder;

/// The largest course file or picture the app downloads.
const int _maxDownloadBytes = 32 * 1024 * 1024;

/// The course of the account signed in to Firebase, cached on this device. With no course
/// of its own, the account's materials.
AccountCourseSource firebaseCourseSource() => AccountCourseSource(
      uid: _signedInUid,
      remote: FirebaseCourseRemote.new,
      cache: deviceCourseCache,
      materials: FirebaseMaterials.new,
    );

/// The uid of the account signed in to Firebase, or null when nobody is. An anonymous
/// sign-in counts as signed out.
String? signedInUid() => _signedInUid();

String? _signedInUid() {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return null;
    return user.uid;
  } catch (_) {
    // Firebase is not set up (a test with no source of its own): nobody is signed in.
    return null;
  }
}

/// The manifest in a manifest document read, or null when the server has none (plan
/// 2026-12-19-navigation-and-journeys, Task 19, #566). A read that [fromCache] marks as
/// Firestore's offline copy throws [CourseUnavailable]: the server was not asked, so the
/// course source keeps its cached copy, as [FirebaseCourseRemote.manifests] skips such a
/// snapshot.
CourseManifest? serverManifest(
    {required bool fromCache, required Map<String, dynamic>? data}) {
  if (fromCache) {
    throw const CourseUnavailable(
        'the course manifest came from the offline cache');
  }
  return data == null ? null : CourseManifest.fromJson(data);
}

/// One account's course in Firestore and Storage.
class FirebaseCourseRemote implements CourseRemote {
  FirebaseCourseRemote(this.uid);

  final String uid;

  /// A reply from Firestore's offline cache throws, as offline does, so a missing manifest
  /// there never reads as a course deleted on the server ([serverManifest]).
  @override
  Future<CourseManifest?> manifest() async {
    final snap = await FirebaseFirestore.instance
        .doc('users/$uid/jp_course/manifest')
        .get();
    return serverManifest(
        fromCache: snap.metadata.isFromCache, data: snap.data());
  }

  /// A snapshot listener on the manifest document (plan 2026-12-09-starter-tree, Task 1).
  /// A snapshot from the device's Firestore cache is skipped: it may hold an older manifest
  /// than the one just read from the server, and offline it brings nothing new.
  @override
  Stream<CourseManifest?> manifests() => FirebaseFirestore.instance
          .doc('users/$uid/jp_course/manifest')
          .snapshots()
          .where((snap) => !snap.metadata.isFromCache)
          .map((snap) {
        final data = snap.data();
        return data == null ? null : CourseManifest.fromJson(data);
      });

  @override
  Future<Uint8List> download(String path) async {
    final bytes = await FirebaseStorage.instance
        .ref('users/$uid/course/$path')
        .getData(_maxDownloadBytes);
    if (bytes == null) {
      throw CourseUnavailable('users/$uid/course/$path is empty');
    }
    return bytes;
  }
}

/// One account's materials in Firestore, and the shared samples in Storage.
class FirebaseMaterials implements MaterialsRemote {
  FirebaseMaterials(this.uid);

  final String uid;

  CollectionReference<Map<String, dynamic>> get _materials =>
      FirebaseFirestore.instance.collection('users/$uid/jp_materials');

  /// A document that does not read is reported and skipped, so one bad document never
  /// hides the rest.
  @override
  Future<List<CourseMaterial>> materials() async {
    final snap = await _materials.get();
    final out = <CourseMaterial>[];
    for (final doc in snap.docs) {
      try {
        out.add(CourseMaterial.fromMap(doc.id, {
          for (final e in doc.data().entries)
            e.key: e.value is Timestamp
                ? (e.value as Timestamp).toDate().toUtc()
                : e.value,
        }));
      } catch (e, s) {
        reportCaught(e, s, reason: 'course material read');
      }
    }
    return out;
  }

  @override
  Future<void> add(CourseMaterial material) =>
      _materials.doc(material.id).set(material.toMap());

  @override
  Future<Uint8List> downloadSample(String sampleId, String path) async {
    if (!isSampleId(sampleId)) {
      throw CourseUnavailable('not a sample id: $sampleId');
    }
    final at = '$kSamplesFolder/$sampleId/$path';
    final bytes =
        await FirebaseStorage.instance.ref(at).getData(_maxDownloadBytes);
    if (bytes == null) throw CourseUnavailable('$at is empty');
    return bytes;
  }
}

/// The name of a sheet's lean records in its Storage folder: `RESULT_FILE` in
/// firebase/sheet_functions/extract.js.
const String kSheetLeanFile = 'lean.json';

/// The Storage path of the sheet [sheetId]'s lean records, for the account [uid].
String sheetLeanPath(String uid, String sheetId) =>
    '${sheetFolder(uid, sheetId)}$kSheetLeanFile';

/// True when [id] can name a sheet folder: a Firestore document id of letters, digits, `-`
/// and `_`, up to 64 long. Anything else never becomes a path.
bool isSheetId(String id) => _sheetId.hasMatch(id);

final RegExp _sheetId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Reads the bytes at a Storage path, or null when the file is empty.
typedef ReadSheetFile = Future<Uint8List?> Function(String path);

/// A time field as Firestore or a test gives it, or null.
DateTime? materialTime(Object? value) => switch (value) {
      Timestamp t => t.toDate().toUtc(),
      DateTime d => d.toUtc(),
      _ => null,
    };

/// The `sheet` materials of [docs] whose status is [status], oldest added first, with ids
/// [isSheetId] accepts.
List<String> sheetIdsWithStatus(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs, String status) {
  final found = <({String id, DateTime? added})>[];
  for (final d in docs) {
    final data = d.data();
    if (MaterialKind.parse(data['kind']) != MaterialKind.sheet) continue;
    if (data['status'] != status || !isSheetId(d.id)) continue;
    found.add((id: d.id, added: materialTime(data['addedAt'])));
  }
  found.sort((a, b) {
    final x = a.added, y = b.added;
    if (x != null && y != null && x != y) return x.compareTo(y);
    if (x == null && y != null) return 1;
    if (x != null && y == null) return -1;
    return a.id.compareTo(b.id);
  });
  return [for (final f in found) f.id];
}

/// How long a sheet read on the lesson load may take: [ReadySheets.timeout] by default and
/// the waiting-sheets read of Library > Lessons (`SheetJobsPanel`). The course source's own
/// `manifestTimeout` matches it.
const Duration kSheetReadTimeout = Duration(seconds: 10);

/// The lean records of an account's ready sheets: each `sheet` material at [kSheetReady],
/// oldest added first. A sheet in `extracting`, `review` or `failed` is never read, so
/// nothing joins the lessons before Looks right (D3, PIN-3).
class ReadySheets {
  ReadySheets({
    required this.uid,
    required this.firestore,
    required this.read,
    this.cache,
    this.timeout = kSheetReadTimeout,
  });

  /// The signed-in account's ready sheets, on Firebase, cached on this device.
  factory ReadySheets.firebase(String uid) => ReadySheets(
        uid: uid,
        firestore: FirebaseFirestore.instance,
        read: (path) =>
            FirebaseStorage.instance.ref(path).getData(_maxDownloadBytes),
        cache: deviceCourseCache,
      );

  final String uid;
  final FirebaseFirestore firestore;
  final ReadSheetFile read;

  /// Where a ready sheet's lean file is kept after its first read. Null keeps none.
  final Future<CourseCache> Function(String uid)? cache;

  /// How long the materials read and each lean file read may take, as the course source's
  /// own `manifestTimeout`. A read past it throws a `TimeoutException`.
  final Duration timeout;

  /// The cache path of the sheet [sheetId]'s lean file.
  static String cachePath(String sheetId) => 'sheet-$sheetId-$kSheetLeanFile';

  /// The ready sheets' records. A sheet whose lean file does not read is reported and left
  /// out, so the rest still open. A failed or timed-out materials read throws.
  ///
  /// Each lean sheet comes as a [ReadySheet] with its material's `skillOf` map and subject,
  /// from the same materials read (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D2,
  /// PIN-2). A missing or bad `skillOf` field gives an empty map, and a missing subject reads
  /// as Japanese ([CourseMaterial.fromMap]). All the lean sheets of one material share its
  /// upload title ([uploadTitleOf]), so its pages share one sheet skill. It also carries the
  /// material's source file name ([kSheetSourceNameField]) and add time (`addedAt`, in UTC,
  /// [materialTime]), read from the document data, for Library > Lessons (Task 4.1, PIN-14).
  ///
  /// With [strict], a lean file that does not read throws too, so the caller never takes a
  /// part of the ready sheets for all of them ([readySheetsStrict]).
  Future<List<ReadySheet>> sheets({bool strict = false}) async {
    final snap = await firestore
        .collection('users/$uid/jp_materials')
        .get()
        .timeout(timeout);
    final ids = sheetIdsWithStatus(snap.docs, kSheetReady);
    if (ids.isEmpty) return const [];
    final materials = {
      for (final d in snap.docs)
        if (ids.contains(d.id)) d.id: CourseMaterial.fromMap(d.id, d.data()),
    };
    // The source file name and the add time, which Library > Lessons shows (Task 4.1,
    // PIN-14). A Firestore read gives the time as a Timestamp.
    final sources = {
      for (final d in snap.docs)
        if (ids.contains(d.id))
          d.id: (
            name: _sourceName(d.data()[kSheetSourceNameField]),
            at: materialTime(d.data()['addedAt']),
          ),
    };
    final store = await _cache();
    // The lean files read together, so stalled reads cost one bound, not one per sheet.
    // Future.wait keeps the order of ids, so the sheets stay oldest first.
    final read = await Future.wait([
      for (final id in ids)
        () async {
          try {
            return await _sheet(id, store);
          } catch (e, s) {
            if (strict) rethrow;
            reportCaught(e, s, reason: 'ready sheet read');
            return const <LeanSheet>[];
          }
        }(),
    ]);
    return [
      for (final (k, sheets) in read.indexed)
        for (final sheet in sheets)
          ReadySheet(
            sheet,
            materialId: ids[k],
            skillOf: materials[ids[k]]?.skillOf ?? const {},
            subject: materials[ids[k]]?.subject ?? kSubjectJapanese,
            uploadTitle: uploadTitleOf(sheets, ids[k]),
            sourceName: sources[ids[k]]?.name,
            addedAt: sources[ids[k]]?.at,
          ),
    ];
  }

  static String? _sourceName(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  Future<CourseCache?> _cache() async {
    final open = cache;
    if (open == null) return null;
    try {
      return await open(uid);
    } catch (e, s) {
      reportCaught(e, s, reason: 'ready sheet cache open');
      return null;
    }
  }

  Future<List<LeanSheet>> _sheet(String id, CourseCache? store) async {
    final at = cachePath(id);
    final cached = await store?.read(at);
    if (cached != null) {
      try {
        return _parse(cached);
      } catch (e, s) {
        // A damaged copy only costs a fresh download.
        reportCaught(e, s, reason: 'ready sheet cache read');
      }
    }
    final path = sheetLeanPath(uid, id);
    final bytes = await read(path).timeout(timeout);
    if (bytes == null) throw CourseUnavailable('$path is empty');
    final sheets = _parse(bytes);
    if (store != null) {
      try {
        await store.write(at, bytes);
      } catch (e, s) {
        reportCaught(e, s, reason: 'ready sheet cache write');
      }
    }
    return sheets;
  }

  static List<LeanSheet> _parse(Uint8List bytes) {
    final doc = json.decode(utf8.decode(bytes));
    if (doc is! Map<String, Object?>) {
      throw const FormatException(
          '$kSheetLeanFile: the top level is not an object');
    }
    return LeanDoc.fromJson(doc).sheets;
  }
}

/// Replaces the Firebase read of [readySheets] and [readySheetsStrict], and so of their
/// shims [readySheetLean] and [readySheetLeanStrict], in tests, so a test drives the app's
/// own ready-sheet seams (`courseLessonSheets`, which the Little tree loads, `replayLookup`)
/// with no Firebase app.
@visibleForTesting
Future<List<ReadySheet>> Function()? debugReadySheetLeanOverride;

/// The signed-in account's ready sheets, all of them or a throw ([ReadySheets.sheets] with
/// `strict`). For a reader that erases what it does not find, such as the study record's
/// replay (`replayLookup` in lesson_builder.dart): a failed or timed-out read of the
/// materials or of one lean file throws, and never reads as a sheet that is gone. Signed
/// out, none: nobody owns a sheet, and the course load has already refused.
Future<List<ReadySheet>> readySheetsStrict() => _readySheets(strict: true);

/// [readySheetsStrict] with only the lean records of each sheet.
Future<List<LeanSheet>> readySheetLeanStrict() async =>
    [for (final r in await readySheetsStrict()) r.sheet];

/// The read behind [readySheets] and [readySheetsStrict]: the test override, or the
/// signed-in account's [ReadySheets]. Throws what the read throws.
Future<List<ReadySheet>> _readySheets({required bool strict}) async {
  final override = debugReadySheetLeanOverride;
  if (override != null) return override();
  final uid = _signedInUid();
  if (uid == null) return const [];
  return ReadySheets.firebase(uid).sheets(strict: strict);
}

/// The signed-in account's ready sheets ([ReadySheets]). Signed out, or when the read
/// fails, none: the failure is reported, and the course's own lessons still open. So a
/// reader that erases what it does not find must read [readySheetsStrict].
Future<List<ReadySheet>> readySheets() async {
  try {
    return await _readySheets(strict: false);
  } catch (e, s) {
    reportCaught(e, s, reason: 'ready sheets read');
    return const [];
  }
}

/// [readySheets] with only the lean records of each sheet.
Future<List<LeanSheet>> readySheetLean() async =>
    [for (final r in await readySheets()) r.sheet];
