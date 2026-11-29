import 'package:cloud_firestore/cloud_firestore.dart';

import '/backend/schema/group_member_state_record.dart';
import '/backend/schema/user_group_search_record.dart';
import 'delete_group_member_list_action.dart';
import 'delete_search_member_list_action.dart';

/// Deletes one group with its member states and search records.
///
/// The steps run in this order, each awaited: query the group's member states, delete them,
/// delete the group document, query the group's search records, delete them. Every error
/// reaches the caller (S4), so the REMOVE GROUP button can tell the user. A failed member
/// state delete stops the sequence before the group document is deleted. [db] defaults to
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
    memberStates.docs.map(GroupMemberStateRecord.fromSnapshot).toList(),
    db: firestore,
  );

  await groupRef.delete();

  final searchRecords = await firestore
      .collection('user_group_search')
      .where('group', isEqualTo: groupRef)
      .get();
  await deleteSearchMemberListAction(
    searchRecords.docs.map(UserGroupSearchRecord.fromSnapshot).toList(),
    db: firestore,
  );
}
