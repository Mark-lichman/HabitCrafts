// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';
import '/backend/schema/enums/enums.dart';
import '/actions/actions.dart' as action_blocks;
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'index.dart'; // Imports other custom actions
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart';
// Begin custom action code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

/// Deletes every listed user group search document. A null list writes nothing.
///
/// Firestore caps a batch at 500 writes, so the deletes go in batches of at most 500, and
/// each commit is awaited before the next batch starts. A failed commit throws to the caller
/// (S4). Batches that committed before the failure stay deleted. [db] defaults to
/// [FirebaseFirestore.instance], and a test passes an in-memory one.
Future deleteSearchMemberListAction(
    List<UserGroupSearchRecord>? searchMemberList,
    {FirebaseFirestore? db}) async {
  if (searchMemberList == null) return;
  final firestore = db ?? FirebaseFirestore.instance;
  const maxWritesPerBatch = 500;
  for (var start = 0;
      start < searchMemberList.length;
      start += maxWritesPerBatch) {
    final writeBatch = firestore.batch();
    for (final doc in searchMemberList.skip(start).take(maxWritesPerBatch)) {
      writeBatch.delete(doc.reference);
    }
    await writeBatch.commit();
  }
}
