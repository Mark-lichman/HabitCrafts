// The time the studied backfill stamps on its events (studied.dart, `backfillStudied`), by the
// state of the studied flag.
//
// An account switch clears the studied flag to an empty value and keeps the seed flag
// (jp_sync_host_service.dart). The seed flag then holds the previous account's seed time on
// this device, so the new account's own seed rows give the stamp. A store that never switched
// has no studied flag at all, and its seed flag gives the stamp.
//
// After a switch, the studied events this device wrote at or after the switch time do not
// block the rebuild, and the later toggle still wins.
//
// The expected times are fixed literals below: no test derives one from the code under test.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';

/// The new account's seed rows: the earlier one and a later one.
final DateTime rowEarly = DateTime.utc(2026, 11, 3, 9);
final DateTime rowLate = DateTime.utc(2026, 11, 5, 9);

/// The seed flag on this device: the previous account seeded after the new account did.
final DateTime oldFlag = DateTime.utc(2026, 11, 20, 9);

/// This launch.
final DateTime launch = DateTime.utc(2026, 12, 3, 9);

const SrsState known = SrsState(
    stability: 4, difficulty: 5, lastReviewDay: 10, dueDay: 14, interval: 4);

/// A small made-up course: word lessons 1 and 2.
ItemCatalog _catalog() => ItemCatalog.fromDocs({
      'conjugation': {
        'forms': ['te'],
        'verbs': [
          {'dictionary': 'かく', 'group': 1, 'te': 'かいて'},
        ],
      },
      'grammar': <Map<String, dynamic>>[],
    }, {
      'lessons': [
        {
          'lesson': 1,
          'items': [
            {'id': 'w1a', 'kana': 'いぬ', 'gloss': 'dog'},
            {'id': 'w1b', 'kana': 'ねこ', 'gloss': 'cat'},
          ],
        },
        {
          'lesson': 2,
          'items': [
            {'id': 'w2a', 'kana': 'とり', 'gloss': 'bird'},
          ],
        },
      ],
    });

/// A store whose seed flag is [seedFlag] and whose studied flag is [studiedFlag] (null leaves
/// it unset).
Future<JpStore> _store({required String seedFlag, String? studiedFlag}) async {
  final store = JpStoreMemory();
  await store.putMeta(kSeedFlag, seedFlag);
  if (studiedFlag != null) await store.putMeta(kStudiedFlag, studiedFlag);
  return store;
}

/// The seed rows of the new account: lesson 1 at [rowLate] then [rowEarly], so row order is
/// not time order.
Future<void> _seedRows(JpStore store) async {
  await store.appendSeed('w1a', 1, atUtc: rowLate);
  await store.appendSeed('w1b', 1, atUtc: rowEarly);
}

Future<List<DateTime>> _stamps(JpStore store) async =>
    [for (final e in await store.eventsOfKind(JpEventKind.studied)) e.atUtc];

void main() {
  final catalog = _catalog();

  test('fixture: the catalog holds the made-up words', () {
    for (final id in ['w1a', 'w1b', 'w2a']) {
      expect(catalog.byId(id), isNotNull, reason: id);
    }
  });

  group('backfillStudied stamp after an account switch (studied flag empty)',
      () {
    test(
        'a seed flag later than the seed rows: the backfill stamps the earliest '
        'seed row time', () async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await _seedRows(store);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      final stamps = await _stamps(store);
      expect(stamps, hasLength(1));
      expect(stamps.single.isAtSameMomentAs(rowEarly), isTrue,
          reason: '${stamps.single}');
      expect((await studiedLessons(store)).wordLessons, {1});
    });

    test(
        'a studied change on the new account between its seed and the old seed '
        'flag wins after the backfill syncs', () async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await _seedRows(store);
      await backfillStudied(store, catalog, nowUtc: launch);

      // The new account unticked lesson 1 after its own seed and before the old flag time.
      await store.appendRemoteEvents([
        JpEvent(
            eventId: 'remote-off',
            deviceId: 'web',
            atUtc: DateTime.utc(2026, 11, 10, 9),
            kind: JpEventKind.studied,
            body: studiedBody(StudiedKind.words, 1, false)),
      ]);
      expect((await studiedLessons(store)).wordLessons, isEmpty);
    });

    test('no seed row: the backfill falls back to the seed flag time',
        () async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await store.putSrs('w2a', known);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      final stamps = await _stamps(store);
      expect(stamps, hasLength(1));
      expect(stamps.single.isAtSameMomentAs(oldFlag), isTrue,
          reason: '${stamps.single}');
    });

    test(
        'no seed row and a seed flag that is no time: the backfill falls back '
        'to the launch time', () async {
      final store = await _store(seedFlag: '1', studiedFlag: '');
      await store.putSrs('w2a', known);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      final stamps = await _stamps(store);
      expect(stamps, hasLength(1));
      expect(stamps.single.isAtSameMomentAs(launch), isTrue,
          reason: '${stamps.single}');
    });

    test('the studied flag records the launch time, not the stamp', () async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await _seedRows(store);

      await backfillStudied(store, catalog, nowUtc: launch);

      expect(await store.meta(kStudiedFlag), '2026-12-03T09:00:00.000Z');
    });
  });

  // Operator ruling 2026-12-04: a Sheets toggle made on this device while the new account's
  // first pull was pending must not block the rebuild. The later toggle still wins by event
  // time. Another device's event, or this device's event from before the switch, still counts
  // as the account's own studied record.
  group('backfillStudied after an account switch: this device\'s own toggles',
      () {
    /// The switch on this device: after the seed flag, before this launch.
    final switchedAt = DateTime.utc(2026, 12, 1, 9);

    /// A Sheets toggle made while the first pull was pending.
    final toggleAt = DateTime.utc(2026, 12, 2, 9);

    Future<JpStore> switchedStore() async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await store.putMeta(kSyncSwitchedAtMetaKey, switchedAt.toIso8601String());
      await _seedRows(store);
      return store;
    }

    test(
        'a toggle on after the switch does not block the rebuild, and both '
        'lessons read studied', () async {
      final store = await switchedStore();
      await setStudied(store, StudiedKind.words, 2, true, atUtc: toggleAt);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      expect((await studiedLessons(store)).wordLessons, {1, 2});
      final ons = [
        for (final e in await store.eventsOfKind(JpEventKind.studied))
          if (e.body['lesson'] == 1) e.atUtc
      ];
      expect(ons, hasLength(1));
      expect(ons.single.isAtSameMomentAs(rowEarly), isTrue,
          reason: '${ons.single}');
    });

    test('a toggle off after the switch still wins over the rebuild', () async {
      final store = await switchedStore();
      await setStudied(store, StudiedKind.words, 1, false, atUtc: toggleAt);

      await backfillStudied(store, catalog, nowUtc: launch);

      expect((await studiedLessons(store)).wordLessons, isEmpty);
      expect(await store.meta(kStudiedFlag), '2026-12-03T09:00:00.000Z');
    });

    test(
        'the toggle still wins when the rebuild stamp falls back to the launch '
        'time', () async {
      final store = await _store(seedFlag: '1', studiedFlag: '');
      await store.putMeta(kSyncSwitchedAtMetaKey, switchedAt.toIso8601String());
      await store.putSrs('w1a', known);
      await setStudied(store, StudiedKind.words, 1, false, atUtc: toggleAt);

      await backfillStudied(store, catalog, nowUtc: launch);

      expect((await studiedLessons(store)).wordLessons, isEmpty);
    });

    test('another device\'s studied event after the switch blocks the rebuild',
        () async {
      final store = await switchedStore();
      await store.appendRemoteEvents([
        JpEvent(
            eventId: 'remote-on',
            deviceId: 'web',
            atUtc: toggleAt,
            kind: JpEventKind.studied,
            body: studiedBody(StudiedKind.words, 2, true)),
      ]);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isFalse);

      expect((await studiedLessons(store)).wordLessons, {2});
    });

    test(
        'this device\'s studied event from before the switch blocks the '
        'rebuild', () async {
      final store = await switchedStore();
      await store.appendRemoteEvents([
        JpEvent(
            eventId: 'own-before',
            deviceId: await store.deviceId(),
            atUtc: DateTime.utc(2026, 11, 25, 9),
            kind: JpEventKind.studied,
            body: studiedBody(StudiedKind.words, 2, true)),
      ]);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isFalse);

      expect((await studiedLessons(store)).wordLessons, {2});
    });

    test('no switch time kept: this device\'s toggle blocks the rebuild',
        () async {
      final store =
          await _store(seedFlag: oldFlag.toIso8601String(), studiedFlag: '');
      await _seedRows(store);
      await setStudied(store, StudiedKind.words, 2, true, atUtc: toggleAt);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isFalse);

      expect((await studiedLessons(store)).wordLessons, {2});
    });
  });

  group('backfillStudied stamp with no account switch (studied flag unset)',
      () {
    test(
        'a seed flag later than the seed rows: the backfill stamps the seed '
        'flag time', () async {
      final store = await _store(seedFlag: oldFlag.toIso8601String());
      await _seedRows(store);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      final stamps = await _stamps(store);
      expect(stamps, hasLength(1));
      expect(stamps.single.isAtSameMomentAs(oldFlag), isTrue,
          reason: '${stamps.single}');
    });

    test(
        'a seed flag that is no time: the backfill stamps the earliest seed '
        'row time', () async {
      final store = await _store(seedFlag: '1');
      await _seedRows(store);

      expect(await backfillStudied(store, catalog, nowUtc: launch), isTrue);

      final stamps = await _stamps(store);
      expect(stamps, hasLength(1));
      expect(stamps.single.isAtSameMomentAs(rowEarly), isTrue,
          reason: '${stamps.single}');
    });
  });
}
