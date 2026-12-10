// Live study record sync (plan 2026-12-09, Task 3, End state 3, PIN-3).
//
// One account open on the phone and the web: an answer given on one device reaches the other
// with no restart and no resume. The sync host listens to the account's record
// (`JpRemote.changes`) and to this device's writes (`JpStore.localWrites`). Each change
// restarts one wait, and the wait's end runs one sync through the host's step queue, so a
// burst of answers runs one sync. The listener never runs for an anonymous user, and it stops
// at sign-out, account delete and account switch before any wipe. Every earlier host ruling
// still holds: the live sync is the resume's sync, owner guard included.
//
// The host tests run under fake time, so the wait is exact. The remote is `JpRemoteMemory`. The
// Firestore listener runs over `fake_cloud_firestore`.

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_async/fake_async.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_remote.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_remote_firestore.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_web.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_sync_host_service.dart';

class _User extends BaseAuthUser {
  _User(this.id, {this.loggedIn = true});

  final String id;
  @override
  final bool loggedIn;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: id);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String newPassword) => null;
  @override
  Future? sendEmailVerification() => null;
}

final ItemDef grammarItem = ItemDef(
  id: 'mari.L26.1',
  kind: ItemKind.grammar,
  title: '〜んです',
  prereqLevel: 2,
  lesson: 26,
  probes: const [
    ProbeDef(
        id: 'p0', template: 'choose', text: 'あした テストが ＿＿んです。', answer: 'ある'),
  ],
);

ItemDef? lookup(String itemId) => itemId == grammarItem.id ? grammarItem : null;

const scheduler = FsrsScheduler();
final DateTime t0 = DateTime.utc(2026, 12, 9, 9);
const Duration wait = kJpLiveSyncDebounce;

Attempt answer(int minute) {
  final p = grammarItem.scoredProbes.first;
  return Attempt(
    itemId: grammarItem.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: t0.add(Duration(minutes: minute)),
    localDay: 0,
    grade: Grade.clear,
    rating: fsrsRatingFor(Grade.clear),
    wasDue: true,
    source: Source.review,
    sessionId: 's0',
  );
}

Future<void> record(JpStore store, Attempt a) =>
    store.recordAnswer(a, item: lookup(a.itemId), scheduler: scheduler);

/// The shared server: it counts each device's syncs by their device-row writes.
class _Remote extends JpRemoteMemory {
  final Map<String, int> syncsBy = {};

  @override
  Future<void> putDevice(String deviceId,
      {required String name, required DateTime lastSyncUtc}) {
    syncsBy[deviceId] = (syncsBy[deviceId] ?? 0) + 1;
    return super.putDevice(deviceId, name: name, lastSyncUtc: lastSyncUtc);
  }
}

/// A server whose change listener fails at once while [broken] holds.
class _BrokenRemote extends _Remote {
  bool broken = true;

  @override
  Stream<void> changes({DateTime? after, String? ignoreDevice}) => broken
      ? Stream<void>.error(StateError('listener failed'))
      : super.changes(after: after, ignoreDevice: ignoreDevice);
}

/// One open app: its store and its host, over the [server] every device shares.
class _Device {
  _Device(this.store, this.server,
      {required this.isWeb,
      Duration? live = wait,
      JpOwnerChoice? Function(String previous)? ask}) {
    host = JpSyncHost(
      openStore: () async => store,
      remoteFor: (uid) => server.putIfAbsent(uid, _Remote.new),
      loadLookup: () async => lookup,
      isWeb: isWeb,
      deviceName: isWeb ? 'Web browser' : 'Android phone',
      clock: () => t0.add(const Duration(hours: 1)),
      onError: (e, _) => errors.add(e),
      clearPrefs: () async {
        listenersAtWipe.add(
            {for (final e in server.entries) e.key: e.value.changeListeners});
      },
      askOwner: ask == null ? null : (previous) async => ask(previous),
      liveDebounce: live,
    );
  }

  final JpStore store;
  final Map<String, _Remote> server;
  final bool isWeb;
  late final JpSyncHost host;
  final List<Object> errors = [];

  /// At each web wipe, each account's open listener count.
  final List<Map<String, int>> listenersAtWipe = [];

  _Remote remote(String uid) => server.putIfAbsent(uid, _Remote.new);
}

/// Runs [body] under fake time, then settles every microtask it left.
void live(void Function(FakeAsync async) body) => fakeAsync((async) {
      body(async);
      async.flushMicrotasks();
    });

/// The value of [future] once the microtasks settle. Fails when it has not completed.
T settle<T>(FakeAsync async, Future<T> future) {
  late T value;
  Object? error;
  var done = false;
  future.then((v) {
    value = v;
    done = true;
  }, onError: (Object e) {
    error = e;
    done = true;
  });
  async.flushMicrotasks();
  if (error != null) throw error!;
  expect(done, isTrue, reason: 'the future settles without time passing');
  return value;
}

JpStoreWeb webStore(FakeAsync async) => settle(
    async, JpStoreWeb.open(storage: MemoryJpWebStorage(), clock: () => t0));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('one account open on the phone and the web', () {
    test('an answer on the phone reaches the open web app with no resume', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        final phone =
            _Device(JpStoreMemory(clock: () => t0), server, isWeb: false);
        settle(async, web.host.userChanged(_User('mark')));
        settle(async, phone.host.userChanged(_User('mark')));
        expect(web.host.liveUid, 'mark');
        expect(phone.host.liveUid, 'mark');

        settle(async, record(phone.store, answer(0)));
        // The phone waits for the burst to end before it pushes.
        async.elapse(wait - const Duration(milliseconds: 1));
        expect(web.remote('mark').events, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(web.remote('mark').events, hasLength(1));
        expect(settle(async, phone.store.unpushedEvents()), isEmpty);

        // The web hears the push and pulls after its own wait.
        expect(settle(async, web.store.allEvents()), isEmpty);
        async.elapse(wait);
        expect(settle(async, web.store.allEvents()), hasLength(1));
        expect(settle(async, web.store.allSrs()),
            settle(async, phone.store.allSrs()));
        expect(settle(async, web.store.allMastery()),
            settle(async, phone.store.allMastery()));

        // And the other way round: an answer on the web reaches the phone.
        settle(async, record(web.store, answer(5)));
        async.elapse(wait);
        async.elapse(wait);
        expect(settle(async, phone.store.allEvents()), hasLength(2));
        expect(web.errors, isEmpty);
        expect(phone.errors, isEmpty);
        settle(async, web.host.userChanged(null));
        settle(async, phone.host.userChanged(null));
      });
    });

    test('a burst of answers on the other device runs one sync here', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        final phone = _Device(JpStoreMemory(clock: () => t0), server,
            isWeb: false, live: const Duration(milliseconds: 1));
        settle(async, web.host.userChanged(_User('mark')));
        settle(async, phone.host.userChanged(_User('mark')));
        final webId = settle(async, web.store.deviceId());
        expect(web.remote('mark').syncsBy[webId], 1);

        // Five answers, each pushed at once, one second apart.
        for (var i = 0; i < 5; i++) {
          settle(async, record(phone.store, answer(i)));
          async.elapse(const Duration(seconds: 1));
        }
        expect(web.remote('mark').events, hasLength(5));
        expect(web.remote('mark').syncsBy[webId], 1,
            reason: 'the web is still inside its wait');

        async.elapse(wait);
        expect(web.remote('mark').syncsBy[webId], 2, reason: 'one sync');
        expect(settle(async, web.store.allEvents()), hasLength(5));
        settle(async, web.host.userChanged(null));
        settle(async, phone.host.userChanged(null));
      });
    });

    test('a burst of answers here pushes once, and its own push is no change',
        () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));
        final webId = settle(async, web.store.deviceId());

        for (var i = 0; i < 3; i++) {
          settle(async, record(web.store, answer(i)));
          async.elapse(const Duration(seconds: 1));
        }
        expect(web.remote('mark').events, isEmpty);
        async.elapse(wait);
        expect(web.remote('mark').events, hasLength(3));
        expect(web.remote('mark').syncsBy[webId], 2);

        // The push reaches the listener as this device's own event: no second sync.
        async.elapse(wait * 3);
        expect(web.remote('mark').syncsBy[webId], 2);
        settle(async, web.host.userChanged(null));
      });
    });

    test('an event the sign-in sync already pulled runs no live sync', () {
      live((async) {
        final server = <String, _Remote>{};
        final phone =
            _Device(JpStoreMemory(clock: () => t0), server, isWeb: false);
        settle(async, phone.host.userChanged(_User('mark')));
        settle(async, record(phone.store, answer(0)));
        async.elapse(wait);
        settle(async, phone.host.userChanged(null));

        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));
        final webId = settle(async, web.store.deviceId());
        expect(settle(async, web.store.allEvents()), hasLength(1));
        async.elapse(wait * 3);
        expect(web.remote('mark').syncsBy[webId], 1);
        settle(async, web.host.userChanged(null));
      });
    });
  });

  group('when the listener runs', () {
    test('an anonymous user gets no listener, and an answer pushes nothing',
        () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('anon', loggedIn: false)));
        settle(async, record(web.store, answer(0)));
        async.elapse(wait * 3);
        settle(async, web.host.resume());
        async.elapse(wait * 3);

        expect(web.host.liveUid, isNull);
        expect(server, isEmpty, reason: 'no remote was opened');
        expect(settle(async, web.store.unpushedEvents()), hasLength(1));
      });
    });

    test('a host with no live wait never listens, as before', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true, live: null);
        settle(async, web.host.userChanged(_User('mark')));
        settle(async, record(web.store, answer(0)));
        async.elapse(wait * 3);

        expect(web.host.liveUid, isNull);
        expect(web.remote('mark').changeListeners, 0);
        expect(settle(async, web.store.unpushedEvents()), hasLength(1));
      });
    });

    test('web sign-out stops the listener before the wipe', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        final phone =
            _Device(JpStoreMemory(clock: () => t0), server, isWeb: false);
        settle(async, web.host.userChanged(_User('mark')));
        settle(async, phone.host.userChanged(_User('mark')));
        expect(web.remote('mark').changeListeners, 2);

        expect(settle(async, web.host.signOut()), isTrue);
        expect(
            web.listenersAtWipe,
            [
              {'mark': 1}
            ],
            reason: 'only the phone still listens when the web wipes');
        settle(async, web.host.userChanged(null));

        // The phone answers: the signed-out web pulls nothing.
        settle(async, record(phone.store, answer(0)));
        async.elapse(wait * 3);
        expect(web.remote('mark').events, hasLength(1));
        expect(settle(async, web.store.allEvents()), isEmpty);
        expect(web.host.liveUid, isNull);
        settle(async, phone.host.userChanged(null));
      });
    });

    test('a sign-out the user stops starts the listener again', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));
        web.remote('mark').online = false;
        settle(async, record(web.store, answer(0)));

        final ok =
            settle(async, web.host.signOut(signOutAnyway: () async => false));
        expect(ok, isFalse);
        settle(async, web.host.idle);
        expect(web.host.liveUid, 'mark');
        expect(web.remote('mark').changeListeners, 1);

        // Back online, the next answer pushes both.
        web.remote('mark').online = true;
        settle(async, record(web.store, answer(1)));
        async.elapse(wait);
        expect(web.remote('mark').events, hasLength(2));
        settle(async, web.host.userChanged(null));
      });
    });

    test('a sign-out before the sign-in step runs leaves no listener', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        // No settle: the sign-in sync and the start are still queued.
        web.host.userChanged(_User('mark'));
        expect(settle(async, web.host.signOut()), isTrue);
        settle(async, web.host.idle);

        expect(web.listenersAtWipe, [
          {'mark': 0}
        ]);
        expect(web.host.liveUid, isNull);
        expect(web.remote('mark').changeListeners, 0);
        expect(web.errors, isEmpty);
      });
    });

    test('a sign-out before the resume step runs leaves no listener', () {
      live((async) {
        final server = <String, _Remote>{};
        final broken = _BrokenRemote();
        server['mark'] = broken;
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));
        expect(web.host.liveUid, isNull, reason: 'the listener failed');
        broken.broken = false;

        // No settle: the resume's sync and start are still queued.
        web.host.resume();
        expect(settle(async, web.host.signOut()), isTrue);
        settle(async, web.host.idle);

        expect(web.listenersAtWipe, [
          {'mark': 0}
        ]);
        expect(web.host.liveUid, isNull);
        expect(broken.changeListeners, 0);
      });
    });

    test(
        'a listener error is reported and stops the listener, and a resume '
        'starts it again', () {
      live((async) {
        final server = <String, _Remote>{};
        final broken = _BrokenRemote();
        server['mark'] = broken;
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));

        expect(web.errors, hasLength(1));
        expect(web.errors.single, isA<StateError>());
        expect(web.host.liveUid, isNull);
        expect(broken.changeListeners, 0);

        broken.broken = false;
        settle(async, web.host.resume());
        expect(web.host.liveUid, 'mark');
        expect(broken.changeListeners, 1);
        expect(web.errors, hasLength(1));
        settle(async, web.host.userChanged(null));
      });
    });

    test('a store that will not open is reported once per sign-in and resume',
        () {
      live((async) {
        final errors = <Object>[];
        final host = JpSyncHost(
          openStore: () async => throw StateError('no store'),
          remoteFor: (_) => _Remote(),
          loadLookup: () async => lookup,
          isWeb: true,
          deviceName: 'Web browser',
          clock: () => t0,
          onError: (e, _) => errors.add(e),
          clearPrefs: () async {},
          liveDebounce: wait,
        );
        settle(async, host.userChanged(_User('mark')));
        expect(errors, hasLength(1));
        expect(host.liveUid, isNull);

        settle(async, host.resume());
        expect(errors, hasLength(2));
        expect(host.liveUid, isNull);
      });
    });

    test('account delete stops the listener before the wipe, for good', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));

        settle(async, web.host.forget());
        expect(web.listenersAtWipe, [
          {'mark': 0}
        ]);
        settle(async, web.host.resume());
        expect(web.host.liveUid, isNull);
        expect(web.remote('mark').changeListeners, 0);
      });
    });

    test('account delete on the phone stops the listener too', () {
      live((async) {
        final server = <String, _Remote>{};
        final phone =
            _Device(JpStoreMemory(clock: () => t0), server, isWeb: false);
        settle(async, phone.host.userChanged(_User('mark')));
        expect(phone.remote('mark').changeListeners, 1);

        settle(async, phone.host.forget());
        expect(phone.remote('mark').changeListeners, 0);
        settle(async, record(phone.store, answer(0)));
        async.elapse(wait * 3);
        expect(phone.remote('mark').events, isEmpty);
      });
    });

    test(
        'an account switch stops the old listener before the wipe and listens '
        'for the new account', () {
      live((async) {
        final server = <String, _Remote>{};
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, web.host.userChanged(_User('mark')));

        settle(async, web.host.userChanged(_User('ann')));
        expect(web.listenersAtWipe, [
          {'mark': 0}
        ]);
        expect(web.host.liveUid, 'ann');
        expect(web.remote('mark').changeListeners, 0);
        expect(web.remote('ann').changeListeners, 1);

        settle(async, record(web.store, answer(0)));
        async.elapse(wait);
        expect(web.remote('ann').events, hasLength(1));
        expect(web.remote('mark').events, isEmpty);
        settle(async, web.host.userChanged(null));
      });
    });

    test(
        'on a phone whose record another account owns and no pick was made, a '
        'live change syncs nothing', () {
      live((async) {
        final server = <String, _Remote>{};
        final store = JpStoreMemory(clock: () => t0);
        settle(async, store.putMeta(kSyncOwnerMetaKey, 'old'));
        settle(async, record(store, answer(0)));
        final phone = _Device(store, server, isWeb: false, ask: (_) => null);
        final web = _Device(webStore(async), server, isWeb: true);
        settle(async, phone.host.userChanged(_User('mark')));
        settle(async, web.host.userChanged(_User('mark')));

        settle(async, record(web.store, answer(5)));
        settle(async, record(phone.store, answer(6)));
        async.elapse(wait * 3);

        expect(web.remote('mark').events, hasLength(1),
            reason: 'only the web\'s answer reaches the account');
        expect(settle(async, phone.store.unpushedEvents()), hasLength(2));
        expect(settle(async, phone.store.meta(kSyncOwnerMetaKey)), 'old');
        settle(async, web.host.userChanged(null));
        settle(async, phone.host.userChanged(null));
      });
    });
  });

  group('the Firestore listener', () {
    Map<String, dynamic> eventDoc(String id, String device, DateTime at) => {
          'v': 1,
          'eventId': id,
          'deviceId': device,
          'atUtc': at.toIso8601String(),
          'kind': 'note',
          'body': {'itemId': 'x', 'note': 'n'},
          'serverAt': Timestamp.fromDate(at),
        };

    test(
        'emits for a newer event from another device, never for its own or an '
        'older one', () async {
      final db = FakeFirebaseFirestore();
      final events = db.collection('users').doc('mark').collection('jp_events');
      final after = DateTime.utc(2026, 12, 9, 10);
      await events.doc('e0').set(eventDoc('e0', 'phone', after));

      var count = 0;
      final sub = JpRemoteFirestore(firestore: db, uid: 'mark')
          .changes(after: after, ignoreDevice: 'web')
          .listen((_) => count++);
      await pumpEventQueue();
      expect(count, 0, reason: 'the newest event is the cursor\'s');

      await events
          .doc('e1')
          .set(eventDoc('e1', 'phone', after.add(const Duration(seconds: 1))));
      await pumpEventQueue();
      expect(count, 1);

      await events
          .doc('e2')
          .set(eventDoc('e2', 'web', after.add(const Duration(seconds: 2))));
      await pumpEventQueue();
      expect(count, 1, reason: 'this device\'s own push');

      await events.doc('e3').set(
          eventDoc('e3', 'phone', after.subtract(const Duration(seconds: 5))));
      await pumpEventQueue();
      expect(count, 1, reason: 'not the newest event');

      await sub.cancel();
      await events
          .doc('e4')
          .set(eventDoc('e4', 'phone', after.add(const Duration(seconds: 9))));
      await pumpEventQueue();
      expect(count, 1, reason: 'a cancelled listener hears nothing');
    });

    test('emits on listen for an event newer than the cursor', () async {
      final db = FakeFirebaseFirestore();
      final events = db.collection('users').doc('mark').collection('jp_events');
      final after = DateTime.utc(2026, 12, 9, 10);
      await events
          .doc('e1')
          .set(eventDoc('e1', 'phone', after.add(const Duration(minutes: 1))));

      var count = 0;
      final sub = JpRemoteFirestore(firestore: db, uid: 'mark')
          .changes(after: after, ignoreDevice: 'web')
          .listen((_) => count++);
      await pumpEventQueue();
      expect(count, 1);
      await sub.cancel();
    });

    test('emits when the latest day plan is created or moves, not on listen',
        () async {
      final db = FakeFirebaseFirestore();
      final days = db.collection('users').doc('mark').collection('jp_days');
      await days
          .doc('100')
          .set({'day': 100, 'plan': 'a', 'position': 0, 'completed': false});

      var count = 0;
      final sub = JpRemoteFirestore(firestore: db, uid: 'mark')
          .changes(ignoreDevice: 'web')
          .listen((_) => count++);
      await pumpEventQueue();
      expect(count, 0);

      await days.doc('100').update({'position': 2});
      await pumpEventQueue();
      expect(count, 1);

      await days
          .doc('101')
          .set({'day': 101, 'plan': 'b', 'position': 0, 'completed': false});
      await pumpEventQueue();
      expect(count, 2);
      await sub.cancel();
    });
  });
}
