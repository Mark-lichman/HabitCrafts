// The two member-list delete actions (Task 3, S4, PIN-4, PIN-16). Each action runs against an
// in-memory Firestore. The suite checks that the listed documents are gone once the future
// completes, that a null list writes nothing, that 1,001 documents go in three commits of at
// most 500 deletes, and that a failing write reaches the caller. The failure is planted with
// mock_exceptions on one document's `delete`, which the batch commit calls.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:habit_craft/backend/schema/group_member_state_record.dart';
import 'package:habit_craft/backend/schema/user_group_search_record.dart';
import 'package:habit_craft/custom_code/actions/delete_group_member_list_action.dart';
import 'package:habit_craft/custom_code/actions/delete_search_member_list_action.dart';

/// A Firestore that hands out counting batches over the fake's own batches.
class _CountingFirestore extends Fake implements FirebaseFirestore {
  _CountingFirestore(this.inner);

  final FakeFirebaseFirestore inner;

  /// The number of deletes in each committed batch, in commit order.
  final List<int> commitSizes = [];

  @override
  WriteBatch batch() => _CountingBatch(inner.batch(), commitSizes);
}

class _CountingBatch extends Fake implements WriteBatch {
  _CountingBatch(this.inner, this.commitSizes);

  final WriteBatch inner;
  final List<int> commitSizes;
  int _deletes = 0;

  @override
  void delete(DocumentReference document) {
    _deletes++;
    inner.delete(document);
  }

  @override
  Future<void> commit() async {
    await inner.commit();
    commitSizes.add(_deletes);
  }
}

/// One action under test, with a way to seed its collection and wrap its records.
class _Case<T> {
  const _Case(this.name, this.collection, this.wrap, this.run);

  final String name;
  final String collection;
  final T Function(Map<String, dynamic> data, DocumentReference ref) wrap;
  final Future<dynamic> Function(List<T>? list, FirebaseFirestore db) run;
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

Future<int> _count(FirebaseFirestore db, String collection) async =>
    (await db.collection(collection).get()).docs.length;

void _suite<T>(_Case<T> c) {
  group(c.name, () {
    test('deletes every listed document before the future completes', () async {
      final db = FakeFirebaseFirestore();
      final refs = await _seed(db, c.collection, 4);
      final keep = refs.removeLast();

      await c.run(refs.map((r) => c.wrap({'n': 0}, r)).toList(), db);

      expect(await _count(db, c.collection), 1);
      expect((await keep.get()).exists, isTrue);
      for (final ref in refs) {
        expect((await ref.get()).exists, isFalse, reason: ref.path);
      }
    });

    test('a null list is a no-op', () async {
      final fake = FakeFirebaseFirestore();
      await _seed(fake, c.collection, 3);
      final db = _CountingFirestore(fake);

      await c.run(null, db);

      expect(db.commitSizes, isEmpty);
      expect(await _count(fake, c.collection), 3);
    });

    test('1,001 documents are deleted in three commits of at most 500',
        () async {
      final fake = FakeFirebaseFirestore();
      final refs = await _seed(fake, c.collection, 1001);
      final db = _CountingFirestore(fake);

      await c.run(refs.map((r) => c.wrap({'n': 0}, r)).toList(), db);

      expect(db.commitSizes, [500, 500, 1]);
      expect(await _count(fake, c.collection), 0);
    });

    test('a failing commit throws to the caller', () async {
      final db = FakeFirebaseFirestore();
      final refs = await _seed(db, c.collection, 3);
      whenCalling(Invocation.method(#delete, null)).on(refs[1]).thenThrow(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));

      await expectLater(
        c.run(refs.map((r) => c.wrap({'n': 0}, r)).toList(), db),
        throwsA(isA<FirebaseException>()),
      );
    });
  });
}

void main() {
  _suite<GroupMemberStateRecord>(_Case(
    'deleteGroupMemberListAction',
    'group_member_state',
    GroupMemberStateRecord.getDocumentFromData,
    (list, db) => deleteGroupMemberListAction(list, db: db),
  ));
  _suite<UserGroupSearchRecord>(_Case(
    'deleteSearchMemberListAction',
    'user_group_search',
    UserGroupSearchRecord.getDocumentFromData,
    (list, db) => deleteSearchMemberListAction(list, db: db),
  ));
}
