// deleteAccountData: the Firestore steps the Delete Account button ran until #385 (Task 15,
// S4, PIN-8). The button now deletes the Auth user only (test/delete_account_test.dart),
// and the server trigger deletes the data. The action stays in the index. It runs against
// an in-memory Firestore. The suite checks that success removes the user's habits, the
// user's member states and the user document, and leaves another user's records alone. It
// also checks that a failing member-state commit throws to the caller before the user
// document is touched. The failure is planted with mock_exceptions on one member state's
// `delete`, which the batch commit calls.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:habit_craft/custom_code/actions/delete_account_data.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

class _Seeded {
  _Seeded(this.user, this.otherUser, this.habits, this.memberStates,
      this.otherHabit, this.otherMemberState);

  final DocumentReference user;
  final DocumentReference otherUser;
  final List<DocumentReference> habits;
  final List<DocumentReference> memberStates;
  final DocumentReference otherHabit;
  final DocumentReference otherMemberState;
}

Future<_Seeded> _seed(FirebaseFirestore db) async {
  final user = db.collection('users').doc('u1');
  final otherUser = db.collection('users').doc('u2');
  await user.set({'display_name': 'one'});
  await otherUser.set({'display_name': 'two'});

  final habits = <DocumentReference>[];
  for (var i = 0; i < 3; i++) {
    final ref = db.collection('habits').doc('h$i');
    await ref.set({'user': user});
    habits.add(ref);
  }
  final memberStates = <DocumentReference>[];
  for (var i = 0; i < 2; i++) {
    final ref = db.collection('group_member_state').doc('m$i');
    await ref.set({'member': user});
    memberStates.add(ref);
  }
  final otherHabit = db.collection('habits').doc('hx');
  await otherHabit.set({'user': otherUser});
  final otherMemberState = db.collection('group_member_state').doc('mx');
  await otherMemberState.set({'member': otherUser});

  return _Seeded(
      user, otherUser, habits, memberStates, otherHabit, otherMemberState);
}

Future<bool> _exists(DocumentReference ref) async => (await ref.get()).exists;

void main() {
  // The batch actions report a failed commit before they rethrow. The recorder
  // override keeps that report inside the test.
  final reasons = <String>[];
  setUp(() {
    reasons.clear();
    debugIsWebOverride = false;
    debugCrashRecorderOverride =
        (error, stack, {required String reason, required bool fatal}) async {
      reasons.add(reason);
    };
  });
  tearDown(() {
    debugIsWebOverride = null;
    debugCrashRecorderOverride = null;
  });

  test('success removes the habits, the member states and the user document',
      () async {
    final db = FakeFirebaseFirestore();
    final s = await _seed(db);

    await deleteAccountData(s.user, db: db);

    expect(await _exists(s.user), isFalse);
    for (final ref in [...s.habits, ...s.memberStates]) {
      expect(await _exists(ref), isFalse, reason: ref.path);
    }
    expect(await _exists(s.otherUser), isTrue);
    expect(await _exists(s.otherHabit), isTrue);
    expect(await _exists(s.otherMemberState), isTrue);
    expect(reasons, isEmpty);
  });

  test('a failing member-state commit throws and leaves the user document',
      () async {
    final db = FakeFirebaseFirestore();
    final s = await _seed(db);
    whenCalling(Invocation.method(#delete, null))
        .on(s.memberStates[1])
        .thenThrow(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));

    await expectLater(
      deleteAccountData(s.user, db: db),
      throwsA(isA<FirebaseException>()),
    );

    expect(await _exists(s.user), isTrue);
    expect(reasons, ['batchDeleteGroupMemberStates commit']);
  });
}
