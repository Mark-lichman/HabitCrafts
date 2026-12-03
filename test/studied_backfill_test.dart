// The studied backfill (plan 2026-11-30, Task 5, D10): a store seeded by a build before the
// studied fact records, on its first launch on this build, the lessons its items belong to.
// The seed writes no seed row for an item that already holds an SRS state, so the backfill
// reads the SRS keys as well as the seed rows. A lesson whose items all held a state still
// lands in the studied set (operator ruling, Phase 1 Checkpoint, 2026-12-01).

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show kSeedFlag;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';

final DateTime t0 = DateTime.utc(2026, 12, 1, 9);

const SrsState known = SrsState(
    stability: 4, difficulty: 5, lastReviewDay: 10, dueDay: 14, interval: 4);

/// A small made-up course: word lessons 1, 2 and 3, and grammar lessons 1 and 2.
ItemCatalog _catalog() => ItemCatalog.fromDocs({
      'conjugation': {
        'forms': ['te'],
        'verbs': [
          {'dictionary': 'かく', 'group': 1, 'te': 'かいて'},
        ],
      },
      'grammar': [
        for (final l in [1, 2])
          {
            'lesson': l,
            'points': [
              {
                'id': 'made.L$l.1',
                'pattern': '〜んです',
                'practice': [
                  {'kind': 'fill', 'prompt': 'あした＿', 'answer': 'なんです'},
                ],
                'examples': [
                  {'jp': 'あしたなんです'},
                ],
              },
            ],
          },
      ],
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
            {'id': 'w2b', 'kana': 'さかな', 'gloss': 'fish'},
          ],
        },
        {
          'lesson': 3,
          'items': [
            {'id': 'w3a', 'kana': 'うま', 'gloss': 'horse'},
          ],
        },
      ],
    });

Future<JpStore> _seededStore() async {
  final store = JpStoreMemory();
  await store.putMeta(kSeedFlag, t0.toIso8601String());
  return store;
}

void main() {
  final catalog = _catalog();

  test('fixture: the catalog holds the made-up items', () {
    for (final id in [
      'w1a',
      'w1b',
      'w2a',
      'w2b',
      'w3a',
      'made.L1.1',
      'made.L2.1'
    ]) {
      expect(catalog.byId(id), isNotNull, reason: id);
    }
  });

  group('backfillStudied', () {
    test(
        'a lesson whose items all hold an SRS state and no seed row is studied',
        () async {
      final store = await _seededStore();
      // Word lesson 1 and grammar lesson 2 were known before the seed: SRS states only.
      await store.putSrs('w1a', known);
      await store.putSrs('w1b', known);
      await store.putSrs('made.L2.1', known);
      // Word lesson 2 was seeded.
      await store.appendSeed('w2a', 1, atUtc: t0);
      await store.appendSeed('w2b', 1, atUtc: t0);

      expect(await backfillStudied(store, catalog, nowUtc: t0), isTrue);

      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {1, 2});
      expect(studied.grammarLessons, {2});
      expect(await store.meta(kStudiedFlag), isNotNull);
    });

    test('a store with only SRS states and no seed rows backfills its lessons',
        () async {
      final store = await _seededStore();
      await store.putSrs('w3a', known);

      expect(await backfillStudied(store, catalog, nowUtc: t0), isTrue);

      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {3});
      expect(studied.grammarLessons, isEmpty);
    });

    test('a lesson with no seed row and no SRS state stays unstudied',
        () async {
      final store = await _seededStore();
      await store.appendSeed('w2a', 1, atUtc: t0);

      await backfillStudied(store, catalog, nowUtc: t0);

      final studied = await studiedLessons(store);
      expect(studied.wordLessons, {2});
      expect(studied.grammarLessons, isEmpty);
    });

    test('runs once: a second call writes nothing', () async {
      final store = await _seededStore();
      await store.putSrs('w1a', known);

      expect(await backfillStudied(store, catalog, nowUtc: t0), isTrue);
      await store.putSrs('w3a', known);
      expect(await backfillStudied(store, catalog, nowUtc: t0), isFalse);

      expect((await studiedLessons(store)).wordLessons, {1});
    });

    test(
        'a never-switched store with no seed row and no SRS state writes the '
        'flag once', () async {
      final store = await _seededStore();
      expect(await store.meta(kStudiedFlag), isNull);

      expect(await backfillStudied(store, catalog, nowUtc: t0), isFalse);
      expect(await store.meta(kStudiedFlag), t0.toIso8601String());

      // A later SRS state does not reopen the backfill.
      await store.putSrs('w1a', known);
      expect(await backfillStudied(store, catalog, nowUtc: t0), isFalse);
      expect((await studiedLessons(store)).wordLessons, isEmpty);
    });

    test(
        'a switched store (empty flag) with no seed row and no SRS state keeps '
        'the flag empty', () async {
      final store = await _seededStore();
      await store.putMeta(kStudiedFlag, '');

      expect(await backfillStudied(store, catalog, nowUtc: t0), isFalse);
      expect(await store.meta(kStudiedFlag), '');
    });

    test('an unseeded store takes no backfill', () async {
      final store = JpStoreMemory();
      await store.putSrs('w1a', known);

      expect(await backfillStudied(store, catalog, nowUtc: t0), isFalse);
      expect((await studiedLessons(store)).wordLessons, isEmpty);
    });
  });
}
