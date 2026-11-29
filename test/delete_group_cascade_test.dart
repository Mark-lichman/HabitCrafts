// deleteGroupCascade: the REMOVE GROUP button's delete sequence (Task 14, S4, PIN-8).
// It runs against an in-memory Firestore. The suite checks that success removes the
// group's member states, the group document and its search records, and leaves another
// group's records alone. It also checks that a failing member-state commit throws to the
// caller before the group document is touched. The failure is planted with
// mock_exceptions on one member state's `delete`, which the batch commit calls.
// A member state or search record with a wrong-typed field is reported through
// reportCaught and skipped, so the rest of the delete still runs.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:habit_craft/custom_code/actions/delete_group_cascade.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

class _Seeded {
  _Seeded(this.group, this.otherGroup, this.memberStates, this.searchRecords,
      this.otherMemberState, this.otherSearchRecord);

  final DocumentReference group;
  final DocumentReference otherGroup;
  final List<DocumentReference> memberStates;
  final List<DocumentReference> searchRecords;
  final DocumentReference otherMemberState;
  final DocumentReference otherSearchRecord;
}

Future<_Seeded> _seed(FirebaseFirestore db) async {
  final group = db.collection('groups').doc('g1');
  final otherGroup = db.collection('groups').doc('g2');
  await group.set({'name': 'one'});
  await otherGroup.set({'name': 'two'});

  final memberStates = <DocumentReference>[];
  for (var i = 0; i < 3; i++) {
    final ref = db.collection('group_member_state').doc('m$i');
    await ref.set({'group': group});
    memberStates.add(ref);
  }
  final searchRecords = <DocumentReference>[];
  for (var i = 0; i < 2; i++) {
    final ref = db.collection('user_group_search').doc('s$i');
    await ref.set({'group': group});
    searchRecords.add(ref);
  }
  final otherMemberState = db.collection('group_member_state').doc('mx');
  await otherMemberState.set({'group': otherGroup});
  final otherSearchRecord = db.collection('user_group_search').doc('sx');
  await otherSearchRecord.set({'group': otherGroup});

  return _Seeded(group, otherGroup, memberStates, searchRecords,
      otherMemberState, otherSearchRecord);
}

Future<bool> _exists(DocumentReference ref) async => (await ref.get()).exists;

void main() {
  test('success removes the member states, the group and the search records',
      () async {
    final db = FakeFirebaseFirestore();
    final s = await _seed(db);

    await deleteGroupCascade(s.group, db: db);

    expect(await _exists(s.group), isFalse);
    for (final ref in [...s.memberStates, ...s.searchRecords]) {
      expect(await _exists(ref), isFalse, reason: ref.path);
    }
    expect(await _exists(s.otherGroup), isTrue);
    expect(await _exists(s.otherMemberState), isTrue);
    expect(await _exists(s.otherSearchRecord), isTrue);
  });

  group('a doc that fails to parse', () {
    final reasons = <String>[];
    setUp(() {
      reasons.clear();
      debugIsWebOverride = false;
      debugCrashRecorderOverride = (error, stack,
          {required String reason, required bool fatal}) async {
        reasons.add(reason);
      };
    });
    tearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });

    test('a malformed member state is reported and the delete goes on',
        () async {
      final db = FakeFirebaseFirestore();
      final s = await _seed(db);
      final bad = db.collection('group_member_state').doc('mbad');
      await bad.set({'group': s.group, 'checkin_day': 5});

      await deleteGroupCascade(s.group, db: db);

      expect(await _exists(s.group), isFalse);
      for (final ref in [...s.memberStates, ...s.searchRecords]) {
        expect(await _exists(ref), isFalse, reason: ref.path);
      }
      expect(reasons, ['parsing ${bad.path} in a group delete']);
    });

    test('a malformed search record is reported and the delete goes on',
        () async {
      final db = FakeFirebaseFirestore();
      final s = await _seed(db);
      final bad = db.collection('user_group_search').doc('sbad');
      await bad.set({'group': s.group, 'search_term': 5});

      await deleteGroupCascade(s.group, db: db);

      expect(await _exists(s.group), isFalse);
      for (final ref in [...s.memberStates, ...s.searchRecords]) {
        expect(await _exists(ref), isFalse, reason: ref.path);
      }
      expect(reasons, ['parsing ${bad.path} in a group delete']);
    });
  });

  test('a failing member-state commit throws and leaves the group in place',
      () async {
    final db = FakeFirebaseFirestore();
    final s = await _seed(db);
    whenCalling(Invocation.method(#delete, null))
        .on(s.memberStates[1])
        .thenThrow(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));

    await expectLater(
      deleteGroupCascade(s.group, db: db),
      throwsA(isA<FirebaseException>()),
    );

    expect(await _exists(s.group), isTrue);
    for (final ref in s.searchRecords) {
      expect(await _exists(ref), isTrue, reason: ref.path);
    }
  });
}
