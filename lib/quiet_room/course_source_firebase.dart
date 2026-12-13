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

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'course_cache_device.dart';
import 'course_source.dart';
import 'materials.dart';
import 'report_caught.dart';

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

/// One account's course in Firestore and Storage.
class FirebaseCourseRemote implements CourseRemote {
  FirebaseCourseRemote(this.uid);

  final String uid;

  @override
  Future<CourseManifest?> manifest() async {
    final snap = await FirebaseFirestore.instance
        .doc('users/$uid/jp_course/manifest')
        .get();
    final data = snap.data();
    return data == null ? null : CourseManifest.fromJson(data);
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
