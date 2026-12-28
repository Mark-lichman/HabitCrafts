// Tests for the subject request store (plan 2026-12-26-two-trees-and-design-gaps, Task 2.3,
// D13, PIN-13): a request saves users/{uid}/subject_requests/{subject} with the subject and
// the time, and a second request for the same subject changes nothing. Runs on a fake
// Firestore. The owner-only rules are tested on the emulator in
// firebase/rules-tests/subject_requests.test.js.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/goals/subject_request_store.dart';

const _uid = 'learner-1';

void main() {
  late FakeFirebaseFirestore db;
  late SubjectRequestStore store;

  setUp(() {
    db = FakeFirebaseFirestore();
    store = SubjectRequestStore(firestore: db, uid: _uid);
  });

  test('a request saves the subject and the time under the account', () async {
    expect(await store.isRequested('spanish'), isFalse);
    expect(await store.request('spanish'), isTrue);

    final snap = await db.doc('users/$_uid/subject_requests/spanish').get();
    expect(snap.exists, isTrue);
    final data = snap.data()!;
    expect(data.keys.toSet(), {'subject', 'requestedAt'});
    expect(data['subject'], 'spanish');
    expect(data['requestedAt'], isA<Timestamp>());
    expect(await store.isRequested('spanish'), isTrue);
  });

  test('a second request for the same subject changes nothing', () async {
    final ref = db.doc('users/$_uid/subject_requests/spanish');
    final first = Timestamp.fromMillisecondsSinceEpoch(1766000000000);
    await ref.set({'subject': 'spanish', 'requestedAt': first});

    expect(await store.request('spanish'), isFalse);

    final data = (await ref.get()).data()!;
    expect(data, {'subject': 'spanish', 'requestedAt': first});
    final all = await db.collection('users/$_uid/subject_requests').get();
    expect(all.docs.length, 1);
  });

  test('a request saves under the signed-in account only', () async {
    await store.request('spanish');
    final other =
        await db.collection('users/someone-else/subject_requests').get();
    expect(other.docs, isEmpty);
  });

  test('each subject gets its own record, and a slash stays in one document',
      () async {
    expect(await store.request('spanish'), isTrue);
    expect(await store.request('music/piano'), isTrue);

    final all = await db.collection('users/$_uid/subject_requests').get();
    expect(all.docs.map((d) => d.id).toSet(), {'spanish', 'music%2Fpiano'});
    expect(all.docs.map((d) => d.data()['subject']).toSet(),
        {'spanish', 'music/piano'});
    expect(await store.isRequested('music/piano'), isTrue);
  });
}
