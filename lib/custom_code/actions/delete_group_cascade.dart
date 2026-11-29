import 'package:cloud_firestore/cloud_firestore.dart';

import '/backend/schema/group_member_state_record.dart';
import '/backend/schema/user_group_search_record.dart';
import '/quiet_room/report_caught.dart';
import 'delete_group_member_list_action.dart';
import 'delete_search_member_list_action.dart';

/// Deletes one group with its member states and search records.
///
/// The steps run in this order, each awaited: query the group's member states, delete them,
/// delete the group document, query the group's search records, delete them. Every delete
/// error reaches the caller (S4), so the REMOVE GROUP button can tell the user. A failed
/// member state delete stops the sequence before the group document is deleted. A doc that
/// fails to parse is reported and skipped, as queryCollectionOnce in backend.dart skips it,
/// so one malformed doc never blocks the delete. [db] defaults to
/// [FirebaseFirestore.instance], and a test passes an in-memory one.
Future<void> deleteGroupCascade(
  DocumentReference groupRef, {
  FirebaseFirestore? db,
}) async {
  final firestore = db ?? FirebaseFirestore.instance;

  final memberStates = await firestore
      .collection('group_member_state')
      .where('group', isEqualTo: groupRef)
      .get();
  await deleteGroupMemberListAction(
    _parsed(memberStates, GroupMemberStateRecord.fromSnapshot),
    db: firestore,
  );

  await groupRef.delete();

  final searchRecords = await firestore
      .collection('user_group_search')
      .where('group', isEqualTo: groupRef)
      .get();
  await deleteSearchMemberListAction(
    _parsed(searchRecords, UserGroupSearchRecord.fromSnapshot),
    db: firestore,
  );
}

/// Parses each doc of [snapshot] with [fromSnapshot], and skips a doc that fails to parse.
List<T> _parsed<T>(
  QuerySnapshot snapshot,
  T Function(DocumentSnapshot) fromSnapshot,
) {
  final records = <T>[];
  for (final doc in snapshot.docs) {
    try {
      records.add(fromSnapshot(doc));
    } catch (error, stack) {
      reportCaught(error, stack,
          reason: 'parsing ${doc.reference.path} in a group delete');
    }
  }
  return records;
}
