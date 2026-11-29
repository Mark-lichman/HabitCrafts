// The two seam batch deletes that the Delete Account button awaits (Task 11, S4, PIN-8).
// Each action runs against an in-memory Firestore. The suite checks that the listed documents
// are gone once the future completes, and that a failing commit is reported through
// reportCaught and then reaches the caller, so the account delete stops. The failure is
// planted with mock_exceptions on one document's `delete`, which the batch commit calls.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:habit_craft/custom_code/actions/batch_delete_group_member_states.dart';
import 'package:habit_craft/custom_code/actions/batch_delete_habits.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

class _Case {
  const _Case(this.name, this.collection, this.reason, this.run);

  final String name;
  final String collection;
  final String reason;
  final Future<dynamic> Function(
      List<DocumentReference> refs, FirebaseFirestore db) run;
}

Future<List<DocumentReference>> _seed(
  FirebaseFirestore db,
  String collection,
  int count,
) async {
  final refs = <DocumentReference>[];
  for (var i = 0; i < count; i++) {
    final ref = db.collection(collection).doc('doc$i');
    await ref.set({'n': i});
    refs.add(ref);
  }
  return refs;
}

void _suite(_Case c) {
  group(c.name, () {
    late List<String> reasons;

    setUp(() {
      reasons = [];
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required reason, required fatal}) async {
        reasons.add(reason);
      };
    });

    tearDown(() {
      debugCrashRecorderOverride = null;
      debugIsWebOverride = null;
    });

    test('deletes every listed document before the future completes', () async {
      final db = FakeFirebaseFirestore();
      final refs = await _seed(db, c.collection, 4);
      final keep = refs.removeLast();

      await c.run(refs, db);

      expect((await keep.get()).exists, isTrue);
      for (final ref in refs) {
        expect((await ref.get()).exists, isFalse, reason: ref.path);
      }
      expect(reasons, isEmpty);
    });

    test('a failing commit is reported, then throws to the caller', () async {
      final db = FakeFirebaseFirestore();
      final refs = await _seed(db, c.collection, 3);
      whenCalling(Invocation.method(#delete, null)).on(refs[1]).thenThrow(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));

      await expectLater(
        c.run(refs, db),
        throwsA(isA<FirebaseException>()),
      );
      expect(reasons, [c.reason]);
    });
  });
}

void main() {
  _suite(_Case(
    'batchDeleteHabits',
    'habits',
    'batchDeleteHabits commit',
    (refs, db) => batchDeleteHabits(refs, db: db),
  ));
  _suite(_Case(
    'batchDeleteGroupMemberStates',
    'group_member_state',
    'batchDeleteGroupMemberStates commit',
    (refs, db) => batchDeleteGroupMemberStates(refs, db: db),
  ));
}
