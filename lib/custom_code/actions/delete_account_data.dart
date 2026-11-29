import 'package:cloud_firestore/cloud_firestore.dart';

import 'batch_delete_group_member_states.dart';
import 'batch_delete_habits.dart';

/// Deletes one user's Firestore data: habits, group member states, then the user document.
///
/// The steps run in this order, each awaited: query the user's habits, delete them, query
/// the user's member states, delete them, delete the user document. Every error reaches
/// the caller (S4), so the Delete Account button can tell the user and stop before the auth
/// delete. A failed habit or member state delete stops the sequence before the user
/// document is deleted. The steps are not atomic. Only document references are read, so a
/// doc with a malformed field is deleted like any other. [db] defaults to
/// [FirebaseFirestore.instance], and a test passes an in-memory one.
Future<void> deleteAccountData(
  DocumentReference userRef, {
  FirebaseFirestore? db,
}) async {
  final firestore = db ?? FirebaseFirestore.instance;

  final habits = await firestore
      .collection('habits')
      .where('user', isEqualTo: userRef)
      .get();
  await batchDeleteHabits(
    habits.docs.map((doc) => doc.reference).toList(),
    db: firestore,
  );

  final memberStates = await firestore
      .collection('group_member_state')
      .where('member', isEqualTo: userRef)
      .get();
  await batchDeleteGroupMemberStates(
    memberStates.docs.map((doc) => doc.reference).toList(),
    db: firestore,
  );

  await userRef.delete();
}
