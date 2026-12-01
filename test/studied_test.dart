// Studied lessons as a stored fact (plan 2026-11-30, Task 5, D10). A `studied` event marks one
// lesson (words or grammar, its number) on or off. The studied set is the last write per lesson
// on every device. "Met" is an item on a studied lesson, or a word with the same hiragana and
// meaning as a word on one; a homograph (は "tooth", は "leaf") needs both to match. The stores
// keep the events, sync and export write them back, and an unreadable body never throws.

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_web.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final DateTime t0 = DateTime.utc(2026, 12, 1, 9);

JpEvent studiedEvent(String id, StudiedKind kind, int lesson, bool on,
        {DateTime? at, String deviceId = 'dev-a'}) =>
    JpEvent(
      eventId: id,
      deviceId: deviceId,
      atUtc: at ?? t0,
      kind: JpEventKind.studied,
      body: studiedBody(kind, lesson, on),
    );

/// A word item as the catalog builds one: the hiragana is its title, the meaning its card.
ItemDef word(String id, int lesson, String kana, String gloss) => ItemDef(
      id: id,
      kind: ItemKind.word,
      title: kana,
      lesson: lesson,
      prereqLevel: 1,
      probes: [
        ProbeDef(id: 'card', template: 'card', text: gloss, answer: kana),
      ],
    );

ItemDef grammar(String id, int lesson) => ItemDef(
      id: id,
      kind: ItemKind.grammar,
      title: id,
      lesson: lesson,
      prereqLevel: 2,
      probes: const [],
    );

ItemDef foundation(String id) => ItemDef(
      id: id,
      kind: ItemKind.conjugation,
      title: id,
      prereqLevel: 0,
      probes: const [],
    );

final List<ItemDef> items = [
  word('L02_01', 2, 'は', 'tooth'),
  word('L05_01', 5, 'は', 'leaf'),
  word('L03_01', 3, 'くるま', 'car'),
  word('L08_01', 8, 'くるま', 'car'),
  word('L09_01', 9, 'きます', 'put on [a shirt]'),
  word('L04_01', 4, 'きます', 'come'),
  grammar('g26a', 26),
  grammar('g27a', 27),
  foundation('conj.te.g1'),
];

typedef Opener = Future<JpStore> Function();

final Map<String, Opener> implementations = {
  'memory': () async => JpStoreMemory(),
  'web': () => JpStoreWeb.open(storage: MemoryJpWebStorage()),
  'sqlite': () => JpStoreSqlite.open(
      factory: databaseFactoryFfi, path: inMemoryDatabasePath),
};

void main() {
  sqfliteFfiInit();

  group('the studied event', () {
    test('is a known kind named studied, and names its lesson as its subject',
        () {
      expect(JpEventKind.fromWire('studied'), JpEventKind.studied);
      expect(JpEventKind.known, contains(JpEventKind.studied));
      final e = studiedEvent('e1', StudiedKind.words, 12, true);
      expect(e.wire, 'studied');
      expect(e.subject, 'words:12');
      expect(e.body, {'lessonKind': 'words', 'lesson': 12, 'on': true});
      expect(studiedEvent('e2', StudiedKind.grammar, 12, false).subject,
          'grammar:12');
      final back = JpEvent.fromFirestore(e.toFirestore());
      expect(back.sameContent(e), isTrue);
      expect(back.kind, JpEventKind.studied);
    });

    test(
        'a body with a lesson kind this build does not know, or no whole lesson, '
        'names no subject, is kept, and moves nothing', () {
      final odd = [
        JpEvent(
            eventId: 'x1',
            atUtc: t0,
            kind: JpEventKind.studied,
            body: const {'lessonKind': 'kanji', 'lesson': 3, 'on': true}),
        JpEvent(
            eventId: 'x2',
            atUtc: t0,
            kind: JpEventKind.studied,
            body: const {'lessonKind': 'words', 'lesson': '3', 'on': true}),
        JpEvent(
            eventId: 'x3',
            atUtc: t0,
            kind: JpEventKind.studied,
            body: const {'lessonKind': 'words', 'lesson': 4, 'on': 'yes'}),
      ];
      expect(odd[0].subject, isNull);
      expect(odd[1].subject, isNull);
      final studied = resolveStudied(odd);
      expect(studied.wordLessons, isEmpty);
      expect(studied.grammarLessons, isEmpty);
    });
  });

  group('the studied set (replay, last write wins)', () {
    test('an on event adds its lesson; a later off removes it', () {
      final set = resolveStudied([
        studiedEvent('a', StudiedKind.words, 2, true),
        studiedEvent('b', StudiedKind.words, 3, true),
        studiedEvent('c', StudiedKind.grammar, 26, true),
        studiedEvent('d', StudiedKind.words, 3, false,
            at: t0.add(const Duration(minutes: 1))),
      ]);
      expect(set.wordLessons, {2});
      expect(set.grammarLessons, {26});
    });

    test('word lesson 26 and grammar lesson 26 are separate facts', () {
      final set = resolveStudied([
        studiedEvent('a', StudiedKind.words, 26, true),
        studiedEvent('b', StudiedKind.grammar, 26, false,
            at: t0.add(const Duration(minutes: 1))),
      ]);
      expect(set.wordLessons, {26});
      expect(set.grammarLessons, isEmpty);
    });

    test(
        'the order the events arrive in does not matter: two devices land on the '
        'same set, a time tie broken by the larger event id', () {
      final events = [
        studiedEvent('a', StudiedKind.words, 7, true, deviceId: 'phone'),
        studiedEvent('b', StudiedKind.words, 7, false,
            at: t0.add(const Duration(hours: 1)), deviceId: 'web'),
        studiedEvent('c', StudiedKind.words, 8, false, deviceId: 'phone'),
        studiedEvent('d', StudiedKind.words, 8, true, deviceId: 'web'),
      ];
      final one = resolveStudied(events);
      final two = resolveStudied(events.reversed);
      expect(one.wordLessons, two.wordLessons);
      expect(one.wordLessons, {8});
    });

    test('other kinds of event never touch the set', () {
      final set = resolveStudied([
        studiedEvent('a', StudiedKind.words, 2, true),
        JpEvent(
            eventId: 'n',
            atUtc: t0.add(const Duration(hours: 1)),
            kind: JpEventKind.note,
            body: const {'itemId': 'words:2', 'note': 'x'}),
      ]);
      expect(set.wordLessons, {2});
    });
  });

  group('met: on a studied lesson, matched by hiragana and meaning', () {
    test('a word on a studied lesson is met; one on no studied lesson is not',
        () {
      final met = metItems(
          items, const SeedLessons(wordLessons: {3}, grammarLessons: <int>{}));
      expect(met, contains('L03_01'));
      expect(met, isNot(contains('L04_01')));
    });

    test(
        'the same word on a later lesson is met through its hiragana and meaning',
        () {
      final met = metItems(
          items, const SeedLessons(wordLessons: {3}, grammarLessons: <int>{}));
      expect(met, contains('L08_01'));
    });

    test('a homograph needs both: は "tooth" studied does not meet は "leaf"',
        () {
      final met = metItems(
          items, const SeedLessons(wordLessons: {2}, grammarLessons: <int>{}));
      expect(met, contains('L02_01'));
      expect(met, isNot(contains('L05_01')));
      final other = metItems(
          items, const SeedLessons(wordLessons: {4}, grammarLessons: <int>{}));
      expect(other, contains('L04_01'));
      expect(other, isNot(contains('L09_01')));
    });

    test(
        'a grammar point is met on its studied grammar lesson, never through a '
        'word lesson of the same number', () {
      final met = metItems(
          items, const SeedLessons(wordLessons: {27}, grammarLessons: {26}));
      expect(met, contains('g26a'));
      expect(met, isNot(contains('g27a')));
    });

    test(
        'a foundation item is met once any lesson is studied, as the seed covers '
        'it, and not with none', () {
      expect(
          metItems(items,
              const SeedLessons(wordLessons: {2}, grammarLessons: <int>{})),
          contains('conj.te.g1'));
      expect(
          metItems(items,
              const SeedLessons(wordLessons: <int>{}, grammarLessons: <int>{})),
          isEmpty);
    });
  });

  for (final entry in implementations.entries) {
    group('the store (${entry.key})', () {
      late JpStore store;
      setUp(() async => store = await entry.value());
      tearDown(() => store.close());

      test(
          'a change is stored and read back, and changes what counts as met on the '
          'next read', () async {
        await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
        expect((await studiedLessons(store)).wordLessons, {3});
        expect(
            metItems(items, await studiedLessons(store)), contains('L08_01'));

        // Off at the same instant still wins here: the store bumps it past the on.
        await setStudied(store, StudiedKind.words, 3, false, atUtc: t0);
        expect((await studiedLessons(store)).wordLessons, isEmpty);
        expect(metItems(items, await studiedLessons(store)),
            isNot(contains('L08_01')));
        expect(await store.eventsOfKind(JpEventKind.studied), hasLength(2));
      });

      test('the events are unpushed until pushed, and a remote one is applied',
          () async {
        await setStudied(store, StudiedKind.grammar, 26, true, atUtc: t0);
        final unpushed = await store.unpushedEvents();
        expect(unpushed.map((e) => e.kind), [JpEventKind.studied]);
        await store.appendRemoteEvents([
          studiedEvent('remote-1', StudiedKind.grammar, 26, false,
              at: t0.add(const Duration(hours: 1)), deviceId: 'web'),
          studiedEvent('remote-2', StudiedKind.words, 9, true,
              at: t0.add(const Duration(hours: 1)), deviceId: 'web'),
        ]);
        final set = await studiedLessons(store);
        expect(set.grammarLessons, isEmpty);
        expect(set.wordLessons, {9});
      });

      test('export and import keep every studied event unchanged', () async {
        await setStudied(store, StudiedKind.words, 5, true, atUtc: t0);
        await setStudied(store, StudiedKind.grammar, 27, true,
            atUtc: t0.add(const Duration(minutes: 1)));
        final text = await exportStudy(store, exportedAt: t0);
        final log = decodeStudyExport(text);
        final held = await store.eventsOfKind(JpEventKind.studied);
        final read = [
          for (final e in log.events)
            if (e.kind == JpEventKind.studied) e
        ];
        expect(read, hasLength(2));
        for (final e in held) {
          expect(read.singleWhere((r) => r == e).sameContent(e), isTrue);
        }
        expect(resolveStudied(log.events).grammarLessons, {27});
      });
    });
  }
}
