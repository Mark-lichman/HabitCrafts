// The subject request store (plan docs/plans/2026-12-26-two-trees-and-design-gaps.md, Task 2.3,
// D13, PIN-13).
//
// A sheet in an unvetted subject shows "Not yet available for this subject" and a Request
// button. A request saves one document under `users/{uid}/subject_requests/{subject}`:
//   {subject: <the subject>, requestedAt: <server time>}
// The subject part of the id is URI-encoded, so a subject holding `/` stays one document.
//
// A request is saved once. The store reads first and skips a subject that already has a
// record, so a second request for the same subject changes nothing. The rules in
// firebase/firestore.rules back this up: only the owner, through `jpOwner(uid)`, may create
// and read a request, and every update and delete is refused
// (firebase/rules-tests/subject_requests.test.js). Account delete removes the requests with
// the rest of `users/{uid}`.

import 'package:cloud_firestore/cloud_firestore.dart';

/// The collection under `users/{uid}` that holds the subject requests.
const String kSubjectRequestsCollection = 'subject_requests';

/// The field that holds the requested subject.
const String kSubjectRequestSubjectField = 'subject';

/// The field that holds the server time of the request.
const String kSubjectRequestTimeField = 'requestedAt';

/// Saves and reads the signed-in learner's requests for an unvetted subject.
class SubjectRequestStore {
  SubjectRequestStore({required this.firestore, required this.uid});

  final FirebaseFirestore firestore;

  /// The signed-in, non-anonymous user's id.
  final String uid;

  DocumentReference<Map<String, dynamic>> _doc(String subject) => firestore
      .collection('users')
      .doc(uid)
      .collection(kSubjectRequestsCollection)
      .doc(Uri.encodeComponent(subject));

  /// Whether the account has already requested [subject].
  Future<bool> isRequested(String subject) async =>
      (await _doc(subject).get()).exists;

  /// Requests [subject]: saves a record with the subject and the server time, unless one
  /// already exists. Returns true if this call saved the record, false if an earlier request
  /// had. A failed read or write throws.
  Future<bool> request(String subject) async {
    final ref = _doc(subject);
    if ((await ref.get()).exists) return false;
    await ref.set({
      kSubjectRequestSubjectField: subject,
      kSubjectRequestTimeField: FieldValue.serverTimestamp(),
    });
    return true;
  }
}
