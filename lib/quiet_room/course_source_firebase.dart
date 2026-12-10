// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The app's course source: the signed-in account's course in Firebase (plan
// 2026-11-30-learning-mastery-build, Task 19). The manifest is the Firestore document
// `users/{uid}/jp_course/manifest`, and the files sit under `users/{uid}/course/` in Storage.
// Both are owner-only (firebase/firestore.rules, firebase/storage.rules). The same snapshot
// listener on the manifest runs on the phone and the web, so both pick up a new upload. An anonymous
// sign-in (the speaking drill's) counts as signed out, as the rules treat it.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'course_cache_device.dart';
import 'course_source.dart';

/// The largest course file or picture the app downloads.
const int _maxDownloadBytes = 32 * 1024 * 1024;

/// The course of the account signed in to Firebase, cached on this device.
AccountCourseSource firebaseCourseSource() => AccountCourseSource(
      uid: _signedInUid,
      remote: FirebaseCourseRemote.new,
      cache: deviceCourseCache,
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
