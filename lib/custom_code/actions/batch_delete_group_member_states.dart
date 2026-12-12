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

import 'package:cloud_firestore/cloud_firestore.dart';

import '/quiet_room/report_caught.dart';

/// Deletes every listed group member state document in one batch.
///
/// A failed commit is reported through [reportCaught] and then rethrown, so a
/// caller such as `deleteAccountData` stops before its next step (S4). [db]
/// defaults to [FirebaseFirestore.instance], and a test passes an in-memory one.
Future batchDeleteGroupMemberStates(List<DocumentReference> docsToDelete,
    {FirebaseFirestore? db}) async {
  try {
    final batch = (db ?? FirebaseFirestore.instance).batch();
    for (final docRef in docsToDelete) {
      batch.delete(docRef);
    }
    await batch.commit();
  } catch (e, stack) {
    reportCaught(e, stack, reason: 'batchDeleteGroupMemberStates commit');
    rethrow;
  }
}
