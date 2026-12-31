// Studied lessons as a stored fact (plan 2026-11-30, Task 5, D10). A `studied` event marks one
// lesson (words or grammar, its number) on or off. The studied set is the last write per lesson
// on every device. "Met" is an item on a studied lesson, or a word with the same hiragana and
// meaning as a word on one; a homograph (は "tooth", は "leaf") needs both to match. The stores
// keep the events, sync and export write them back, and an unreadable body never throws.
//
// The widget part (Task 13, End state 14): each word list and grammar lesson has a Studied
// toggle, on the Sheets list and the grammar screen (the numbered lesson page and its toggles
// are gone: plan 2026-12-19-navigation-and-journeys, Task 6). A toggle writes one
// `studied` event and says what it moved ("3 goal words move from new to practice"): the
// untouched items whose "met" changed, never an item already in Learning. Grammar headings
// show plain English names for terms such as ふつうForm.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState, MasteryStatus;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied_toggle.dart';
import 'package:habit_craft/quiet_room/report_caught.dart'
    show debugCrashRecorderOverride;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'jp_screen_harness.dart' show holdHttpRequests, pumpStudyScreen;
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

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// The test course grammar file and catalog, read from disk.
final Map<String, dynamic> courseGrammar =
    _read('test/fixtures/course/jp_grammar.json');
final ItemCatalog course = ItemCatalog.fromDocs(
    courseGrammar, _read('test/fixtures/course/jp_lessons.json'));

/// A goal source holding one open small goal over [itemIds].
class OneGoal extends GoalSource {
  const OneGoal(this.itemIds);
  final List<String> itemIds;

  @override
  Future<GoalSnapshot> load() async => GoalSnapshot(bigGoals: [
        const BigGoal(
          id: 'coffee',
          why: 'To talk with a friend.',
          endState: 'A coffee with little English.',
          startDay: 100,
          dueDay: 900,
          checkInWeekday: DateTime.sunday,
          ifThen: IfThen(cue: 'I feel tired', action: 'do the lesson first'),
        ),
      ], smallGoals: [
        SmallGoal(
          id: 'small',
          bigGoalId: 'coffee',
          canDo: 'I can say a few things.',
          itemIds: itemIds,
          startDay: 100,
          endDay: 400,
          milestoneDay: 398,
          keyPhrase: 'こんにちは',
          successQuestions: const ['One?', 'Two?', 'Three?'],
        ),
      ]);
}

/// A goal source whose load fails.
class BrokenGoals extends GoalSource {
  const BrokenGoals();
  @override
  Future<GoalSnapshot> load() async => throw StateError('no goals');
}

/// A goal source whose load waits on [held], so a test holds a studied save in flight.
class HeldGoals extends GoalSource {
  HeldGoals(this.held);
  final Completer<GoalSnapshot> held;
  @override
  Future<GoalSnapshot> load() => held.future;
}

/// A store whose mastery read fails, so a studied change fails after its write.
class MasteryReadFails extends JpStoreMemory {
  @override
  Future<Map<String, MasteryState>> allMastery() async =>
      throw StateError('no mastery');
}

/// A store whose studied reads fail once [writes] studied events are stored, so the read after
/// a change's write fails and the read before it does not.
class StudiedReadFailsAfterWrite extends JpStoreMemory {
  StudiedReadFailsAfterWrite(this.writes);
  final int writes;
  @override
  Future<List<JpEvent>> eventsOfKind(JpEventKind kind) async {
    final events = await super.eventsOfKind(kind);
    if (kind == JpEventKind.studied && events.length >= writes) {
      throw StateError('no studied read');
    }
    return events;
  }
}

/// A store whose event write fails, so a studied change stores nothing.
class StudiedWriteFails extends JpStoreMemory {
  @override
  Future<JpEvent> appendLocalEvent(JpEventKind kind, Map<String, dynamic> body,
          {DateTime? atUtc}) async =>
      throw StateError('no write');
}

/// Lets the store and asset futures land, pumping between real event-loop turns.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Pumps until [done] holds, or until [maxTurns] real 10 ms waits pass. A toggle with no
/// catalog of its own loads the item catalog from assets before it saves. That asset read is
/// real I/O, and a slow CI runner can need more than [settle]'s zero-length turns. The caller
/// still asserts after this returns, so a save that never ends still fails the test.
Future<void> settleUntil(WidgetTester tester, bool Function() done,
    {int maxTurns = 300}) async {
  for (var i = 0; i < maxTurns && !done(); i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

List<ItemDef> courseWords(int lesson) => [
      for (final i in course.items)
        if (i.kind == ItemKind.word && i.lesson == lesson) i
    ];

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

  group('what a toggle moved (pure)', () {
    const words3 = SeedLessons(wordLessons: {3}, grammarLessons: <int>{});
    final lesson7 = [
      for (final n in ['a', 'b', 'c', 'd', 'e'])
        word('L07_$n', 7, 'かな$n', 'gloss $n'),
    ];
    final all = [...items, ...lesson7];
    const words37 = SeedLessons(wordLessons: {3, 7}, grammarLessons: <int>{});
    const goal = {'L07_a', 'L07_b', 'L07_c'};
    const learningD = {'L07_d': MasteryStatus.learning};

    test(
        'marking a lesson moves its untouched goal words, then the others, from '
        'new to practice; an item in Learning moves nowhere', () {
      final m = studiedMove(
          items: all,
          before: words3,
          after: words37,
          statuses: learningD,
          goalIds: goal);
      expect(m.toPractice, isTrue);
      expect([for (final i in m.goalItems) i.id], ['L07_a', 'L07_b', 'L07_c']);
      expect([for (final i in m.otherItems) i.id], ['L07_e']);
      expect(studiedMoveNotice(m),
          '3 goal words and 1 other word move from new to practice.');
    });

    test('unmarking it moves the same items back from practice to new', () {
      final m = studiedMove(
          items: all,
          before: words37,
          after: words3,
          statuses: learningD,
          goalIds: goal);
      expect(m.toPractice, isFalse);
      expect(studiedMoveNotice(m),
          '3 goal words and 1 other word move from practice to new.');
    });

    test('with no goals, the notice counts plain words', () {
      final m = studiedMove(
          items: all, before: words3, after: words37, statuses: const {});
      expect(studiedMoveNotice(m), '5 words move from new to practice.');
      final goalOnly = studiedMove(
          items: all,
          before: words3,
          after: words37,
          statuses: const {
            'L07_d': MasteryStatus.waiting,
            'L07_e': MasteryStatus.mastered,
          },
          goalIds: goal);
      expect(studiedMoveNotice(goalOnly),
          '3 goal words move from new to practice.');
    });

    test(
        'a word another studied lesson already meets (same hiragana and meaning) '
        'does not move', () {
      final m = studiedMove(
          items: all,
          before: words3,
          after:
              const SeedLessons(wordLessons: {3, 8}, grammarLessons: <int>{}),
          statuses: const {});
      expect(m.isEmpty, isTrue);
      expect(studiedMoveNotice(m), 'Nothing moves from new to practice.');
    });

    test('a grammar lesson moves its grammar points', () {
      final m = studiedMove(
          items: all,
          before: words3,
          after: const SeedLessons(wordLessons: {3}, grammarLessons: {26}),
          statuses: const {});
      expect(
          studiedMoveNotice(m), '1 grammar point moves from new to practice.');
    });

    test(
        'the first studied lesson also moves the foundation items, so the notice '
        'counts items', () {
      final m = studiedMove(
          items: all,
          before:
              const SeedLessons(wordLessons: <int>{}, grammarLessons: <int>{}),
          after: words3,
          statuses: const {});
      expect([for (final i in m.otherItems) i.id],
          containsAll(['L03_01', 'L08_01', 'conj.te.g1']));
      expect(studiedMoveNotice(m), '3 items move from new to practice.');
    });

    test(
        'a merged-away word moves nowhere, and its partner takes its goal place, '
        'each way', () {
      final pair = [
        ...items,
        word('expensive', 7, 'たかい', 'expensive'),
        word('tall', 7, 'たかい', 'tall'),
      ];
      for (final on in [true, false]) {
        final m = studiedMove(
            items: pair,
            before: on ? words3 : words37,
            after: on ? words37 : words3,
            statuses: const {},
            goalIds: const {'tall'},
            mergedWords: const {'tall': 'expensive'});
        expect([for (final i in m.goalItems) i.id], ['expensive']);
        expect(m.otherItems, isEmpty);
        expect(
            studiedMoveNotice(m),
            '1 goal word moves '
            '${on ? 'from new to practice' : 'from practice to new'}.');
      }
    });

    test('a merged-away goal word whose partner is Mastered names no move', () {
      final m = studiedMove(
          items: [
            ...items,
            word('expensive', 7, 'たかい', 'expensive'),
            word('tall', 7, 'たかい', 'tall'),
          ],
          before: words3,
          after: words37,
          statuses: const {'expensive': MasteryStatus.mastered},
          goalIds: const {'tall'},
          mergedWords: const {'tall': 'expensive'});
      expect(m.isEmpty, isTrue);
    });
  });

  // The change and the sheet preview both read the pairs, through the loader they are given.
  group('a goal that lists only a merged-away word names one goal word', () {
    final partner = courseWords(2)[0].id, merged = courseWords(2)[1].id;
    final goals = OneGoal([merged]);
    Future<Map<String, String>> pairs() async => {merged: partner};

    void expectPartnerOnly(StudiedMove m) {
      expect([for (final i in m.goalItems) i.id], [partner]);
      expect([for (final i in m.otherItems) i.id], isNot(contains(merged)));
      expect(studiedMoveNotice(m), startsWith('1 goal word and '));
    }

    test('after a lesson change', () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
      expectPartnerOnly(await changeStudied(
          store, course, StudiedKind.words, 2, true,
          goals: goals, loadMerged: pairs));
    });

    test('in a sheet preview and after the sheet change', () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
      expectPartnerOnly(await previewSheetStudied(store, course, 2, true,
          goals: goals, loadMerged: pairs));
      expectPartnerOnly(await changeSheetStudied(store, course, 2, true,
          goals: goals, loadMerged: pairs));
    });
  });

  group('changeStudied', () {
    test(
        'writes one studied event that the next read meets; the same state again '
        'writes nothing', () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
      final m = await changeStudied(store, course, StudiedKind.words, 2, true);
      expect(m.toPractice, isTrue);
      expect(m.otherItems, isNotEmpty);
      expect((await studiedLessons(store)).wordLessons, {2, 3});
      expect(await store.eventsOfKind(JpEventKind.studied), hasLength(2));

      final again =
          await changeStudied(store, course, StudiedKind.words, 2, true);
      expect(again.isEmpty, isTrue);
      expect(again.known, isTrue);
      expect(await store.eventsOfKind(JpEventKind.studied), hasLength(2));
    });

    test('a goal source that fails still saves, and names no goal item',
        () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
      final m = await changeStudied(store, course, StudiedKind.words, 2, true,
          goals: const BrokenGoals());
      expect(m.goalItems, isEmpty);
      expect((await studiedLessons(store)).wordLessons, {2, 3});
    });

    // Grammar lesson 999 holds no item, so a change to it moves nothing and leaves the met set
    // the same size. The empty notice must follow the switch, not the set sizes.
    test('an empty move reads the way the switch went, each way', () async {
      final store = JpStoreMemory();
      await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
      final on =
          await changeStudied(store, course, StudiedKind.grammar, 999, true);
      expect(on.isEmpty, isTrue);
      expect(on.known, isTrue);
      expect(studiedMoveNotice(on), 'Nothing moves from new to practice.');
      final off =
          await changeStudied(store, course, StudiedKind.grammar, 999, false);
      expect(off.isEmpty, isTrue);
      expect(off.known, isTrue);
      expect(studiedMoveNotice(off), 'Nothing moves from practice to new.');
      expect((await studiedLessons(store)).grammarLessons, isEmpty);
    });

    group('a read after the write that fails', () {
      final reasons = <String>[];
      setUp(() {
        reasons.clear();
        debugCrashRecorderOverride =
            (error, stack, {required reason, required fatal}) async {
          reasons.add(reason);
        };
      });
      tearDown(() => debugCrashRecorderOverride = null);
      const reason = 'while reading what a saved studied change moved';

      const unknownNotice = 'Saved. Open the lesson to see what moved.';

      test('mastery: reports it and reads as saved, with an unknown move',
          () async {
        final store = MasteryReadFails();
        await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
        final m =
            await changeStudied(store, course, StudiedKind.words, 2, true);
        expect(m.isEmpty, isTrue);
        expect(m.known, isFalse);
        expect(m.toPractice, isTrue);
        expect(studiedMoveNotice(m), unknownNotice);
        expect(reasons, [reason]);
        expect(await store.eventsOfKind(JpEventKind.studied), hasLength(2));
      });

      test('the studied set, each way: the direction follows the switch',
          () async {
        final on = StudiedReadFailsAfterWrite(2);
        await setStudied(on, StudiedKind.words, 3, true, atUtc: t0);
        final m = await changeStudied(on, course, StudiedKind.words, 2, true);
        expect(m.isEmpty, isTrue);
        expect(m.known, isFalse);
        expect(m.toPractice, isTrue);
        expect(studiedMoveNotice(m), unknownNotice);

        final off = StudiedReadFailsAfterWrite(3);
        await setStudied(off, StudiedKind.words, 2, true, atUtc: t0);
        await setStudied(off, StudiedKind.words, 3, true, atUtc: t0);
        final n = await changeStudied(off, course, StudiedKind.words, 2, false);
        expect(n.isEmpty, isTrue);
        expect(n.known, isFalse);
        expect(n.toPractice, isFalse);
        expect(studiedMoveNotice(n), unknownNotice);
        expect(reasons, [reason, reason]);
      });

      test('a write that fails still throws, so the switch reads not saved',
          () async {
        final store = StudiedWriteFails();
        await expectLater(
            changeStudied(store, course, StudiedKind.words, 2, true),
            throwsStateError);
        expect(reasons, isEmpty);
      });
    });
  });

  group('the Studied toggle (widget)', () {
    setUpAll(holdHttpRequests);

    // Lesson 3 studied first, so the foundation items are already met and only words move:
    // lesson 2's words, and a later lesson's word with the same hiragana and meaning.
    final metBefore = metItems(course.items,
        const SeedLessons(wordLessons: {3}, grammarLessons: <int>{}));
    final metAfter = metItems(course.items,
        const SeedLessons(wordLessons: {2, 3}, grammarLessons: <int>{}));
    final moving = [
      for (final i in course.items)
        if (metAfter.contains(i.id) && !metBefore.contains(i.id)) i
    ];

    Future<JpStore> pumpToggle(WidgetTester tester,
        {GoalSource goals = const EmptyGoalSource()}) async {
      final store = JpStoreMemory();
      await tester.runAsync(
          () => setStudied(store, StudiedKind.words, 3, true, atUtc: t0));
      await pumpStudyScreen(
          tester,
          Scaffold(
            body: StudiedLessonToggle(
                kind: StudiedKind.words,
                lesson: 2,
                store: store,
                catalog: course,
                goals: goals),
          ));
      await settle(tester);
      return store;
    }

    testWidgets('says what it moved each way, and stores each change',
        (tester) async {
      expect(moving.length, greaterThan(4));
      expect(moving.every((i) => i.kind == ItemKind.word), isTrue);
      expect(
          moving.where((i) => i.lesson == 2), hasLength(courseWords(2).length));
      final store = await pumpToggle(tester);
      final key = studiedSwitchKey(StudiedKind.words, 2);
      expect(find.text(kStudiedLabel), findsOneWidget);
      expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);

      await tester.tap(find.byKey(key));
      await settle(tester);
      expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
      expect(find.text('${moving.length} words move from new to practice.'),
          findsOneWidget);
      final on = await tester.runAsync(() => studiedLessons(store));
      expect(on!.wordLessons, {2, 3});

      await tester.tap(find.byKey(key));
      await settle(tester);
      expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);
      expect(find.text('${moving.length} words move from practice to new.'),
          findsOneWidget);
      final off = await tester.runAsync(() => studiedLessons(store));
      expect(off!.wordLessons, {3});
      final events =
          await tester.runAsync(() => store.eventsOfKind(JpEventKind.studied));
      expect(events, hasLength(3));
    });

    testWidgets('names the goal words first: "3 goal words move ..."',
        (tester) async {
      await pumpToggle(tester,
          goals: OneGoal([for (final w in moving.take(3)) w.id]));
      await tester.tap(find.byKey(studiedSwitchKey(StudiedKind.words, 2)));
      await settle(tester);
      expect(
          find.text('3 goal words and ${moving.length - 3} other words move '
              'from new to practice.'),
          findsOneWidget);
    });

    testWidgets(
        'with no goal source passed, it names the goal words of the shared source '
        '(Task 26)', (tester) async {
      debugSetSharedGoalSource(OneGoal([for (final w in moving.take(3)) w.id]));
      addTearDown(() => debugSetSharedGoalSource(null));
      final store = JpStoreMemory();
      await tester.runAsync(
          () => setStudied(store, StudiedKind.words, 3, true, atUtc: t0));
      await pumpStudyScreen(
          tester,
          Scaffold(
            body: StudiedLessonToggle(
                kind: StudiedKind.words,
                lesson: 2,
                store: store,
                catalog: course),
          ));
      await settle(tester);
      await tester.tap(find.byKey(studiedSwitchKey(StudiedKind.words, 2)));
      await settle(tester);
      expect(
          find.text('3 goal words and ${moving.length - 3} other words move '
              'from new to practice.'),
          findsOneWidget);
    });

    testWidgets(
        'a stored change whose later read fails reads as saved and calls '
        'onChanged', (tester) async {
      debugCrashRecorderOverride =
          (error, stack, {required reason, required fatal}) async {};
      addTearDown(() => debugCrashRecorderOverride = null);
      final store = MasteryReadFails();
      final changed = <bool>[];
      await tester.runAsync(
          () => setStudied(store, StudiedKind.words, 3, true, atUtc: t0));
      await pumpStudyScreen(
          tester,
          Scaffold(
            body: StudiedLessonToggle(
                kind: StudiedKind.words,
                lesson: 2,
                store: store,
                catalog: course,
                onChanged: changed.add),
          ));
      await settle(tester);
      final key = studiedSwitchKey(StudiedKind.words, 2);
      await tester.tap(find.byKey(key));
      await settle(tester);
      expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
      expect(find.text(kStudiedNotSaved), findsNothing);
      // The move is unknown, so the notice claims no count, not "Nothing moves".
      expect(find.text('Saved. Open the lesson to see what moved.'),
          findsOneWidget);
      expect(find.textContaining('Nothing moves'), findsNothing);
      expect(changed, [true]);
    });

    testWidgets(
        'the Sheets list shows a toggle on every word list and grammar lesson, '
        'each in its stored state', (tester) async {
      final store = JpStoreMemory();
      await tester.runAsync(() async {
        await setStudied(store, StudiedKind.words, 3, true, atUtc: t0);
        await setStudied(store, StudiedKind.grammar, 26, true, atUtc: t0);
      });
      await pumpStudyScreen(tester,
          Scaffold(body: StudiedSheetsList(store: store, catalog: course)));
      await settle(tester);

      final sheets = studiedSheetsOf(course);
      expect(
          sheets.where((s) => s.kind == StudiedKind.words).map((s) => s.lesson),
          [
            for (final l in {
              for (final i in course.items)
                if (i.kind == ItemKind.word) i.lesson!
            }.toList()
              ..sort())
              l
          ]);
      expect(sheets.where((s) => s.kind == StudiedKind.grammar), isNotEmpty);
      expect(find.byType(Switch), findsNWidgets(sheets.length));
      for (final s in sheets) {
        final on = (s.kind == StudiedKind.words && s.lesson == 3) ||
            (s.kind == StudiedKind.grammar && s.lesson == 26);
        expect(
            tester
                .widget<Switch>(find.byKey(studiedSwitchKey(s.kind, s.lesson)))
                .value,
            on,
            reason: studiedSheetTitle(s));
      }
      expect(find.text('第2課 words'), findsOneWidget);
      expect(find.text('${courseWords(2).length} words'), findsWidgets);

      await tester.tap(find.byKey(studiedSwitchKey(StudiedKind.words, 2)));
      await settle(tester);
      expect(find.text('${moving.length} words move from new to practice.'),
          findsOneWidget);
      final set = await tester.runAsync(() => studiedLessons(store));
      expect(set!.wordLessons, {2, 3});
    });

    testWidgets(
        'a sheet that a search hides and shows again keeps its saved state, '
        'each way', (tester) async {
      final store = JpStoreMemory();
      await tester.runAsync(
          () => setStudied(store, StudiedKind.words, 3, true, atUtc: t0));
      var query = '';
      late StateSetter setQuery;
      await pumpStudyScreen(tester,
          Scaffold(body: StatefulBuilder(builder: (context, set) {
        setQuery = set;
        return StudiedSheetsList(store: store, catalog: course, query: query);
      })));
      await settle(tester);
      final key = studiedSwitchKey(StudiedKind.words, 2);
      bool value() => tester.widget<Switch>(find.byKey(key)).value;
      Future<void> hideAndShow() async {
        setQuery(() => query = 'grammar');
        await settle(tester);
        expect(find.byKey(key), findsNothing);
        setQuery(() => query = '');
        await settle(tester);
      }

      await tester.tap(find.byKey(key));
      await settle(tester);
      expect(value(), isTrue);
      await hideAndShow();
      expect(value(), isTrue);

      await tester.tap(find.byKey(key));
      await settle(tester);
      expect(value(), isFalse);
      expect(find.text('${moving.length} words move from practice to new.'),
          findsOneWidget);
      await hideAndShow();
      expect(value(), isFalse);
      final set = await tester.runAsync(() => studiedLessons(store));
      expect(set!.wordLessons, {3});
    });

    testWidgets(
        'an unkeyed toggle whose lesson changes during a save shows the new '
        "lesson's state, not the old save", (tester) async {
      final store = JpStoreMemory();
      await tester.runAsync(
          () => setStudied(store, StudiedKind.words, 3, true, atUtc: t0));
      final held = Completer<GoalSnapshot>();
      final goals = HeldGoals(held);
      var lesson = 2;
      late StateSetter setLesson;
      await pumpStudyScreen(tester,
          Scaffold(body: StatefulBuilder(builder: (context, set) {
        setLesson = set;
        return StudiedLessonToggle(
            kind: StudiedKind.words,
            lesson: lesson,
            store: store,
            catalog: course,
            goals: goals);
      })));
      await settle(tester);
      await tester.tap(find.byKey(studiedSwitchKey(StudiedKind.words, 2)));
      await settle(tester);

      setLesson(() => lesson = 5);
      await settle(tester);
      held.complete(GoalSnapshot.empty);
      await settle(tester);

      final key5 = studiedSwitchKey(StudiedKind.words, 5);
      final sw = tester.widget<Switch>(find.byKey(key5));
      expect(sw.value, isFalse);
      expect(sw.onChanged, isNotNull, reason: 'the save ended, so not busy');
      expect(
          find.byKey(const ValueKey('studied-notice-words-5')), findsNothing);
      final set = await tester.runAsync(() => studiedLessons(store));
      expect(set!.wordLessons, {2, 3});
    });

    testWidgets(
        'the grammar screen has a Studied toggle on the lesson shown, and plain '
        'English headings', (tester) async {
      await pumpStudyScreen(tester, const QuietRoomGrammarWidget());
      await settle(tester);
      expect(find.text('plain form (ふつう)＋んです（explanation）'), findsOneWidget);
      expect(find.text('ふつうForm＋んです（explanation）'), findsNothing);
      final key = studiedSwitchKey(StudiedKind.grammar, 26);
      expect(find.byKey(key), findsOneWidget);
      expect(tester.widget<Switch>(find.byKey(key)).value, isFalse);

      await tester.tap(find.byKey(key));
      // This screen loads the item catalog from assets before it saves, so wait until the
      // switch reads on.
      await settleUntil(
          tester, () => tester.widget<Switch>(find.byKey(key)).value);
      await settle(tester);
      expect(tester.widget<Switch>(find.byKey(key)).value, isTrue);
      expect(find.textContaining('from new to practice.'), findsOneWidget);
    });

    // Plan 2026-12-16-lessons-and-learning-tree, Task 12: the Sheets tab is gone. Since plan
    // 2026-12-26, Task 3.1, each course sheet's Studied switch sits under its lessons on the
    // Library's Lessons chip (test/library_tree_test.dart).
    test('the Library shows the Studied switch in place of the Sheets list',
        () {
      final library = File(
              'lib/components/pages/quiet_room_library/quiet_room_library_widget.dart')
          .readAsStringSync();
      expect(library, isNot(contains("'Sheets'")));
      expect(library, isNot(contains('StudiedSheetsList(')));
      expect(library, contains('SheetStudiedSwitch('));
    });
  });

  group('plain English names in grammar headings', () {
    test('a form term gets its English name, with the Japanese term kept', () {
      expect(plainGrammarHeading('ふつうForm＋んです（explanation）'),
          'plain form (ふつう)＋んです（explanation）');
      expect(plainGrammarHeading('ふつうFrom＋ので、〜（Reason・Polite）'),
          'plain form (ふつう)＋ので、〜（Reason・Polite）');
      expect(plainGrammarHeading('じしょForm・ないForm＋つもりです'),
          'dictionary form (じしょ)・negative form (ない)＋つもりです');
      expect(plainGrammarHeading('てForm＋みます（Attempt）'),
          'te form (て)＋みます（Attempt）');
      expect(plainGrammarHeading('たForm＋ばかりです'), 'past form (た)＋ばかりです');
      expect(plainGrammarHeading('ますForm＋ながら、〜（simultaneous）'),
          'masu stem (ます)＋ながら、〜（simultaneous）');
      expect(plainGrammarHeading('お＋ますけい＋ください'), 'お＋masu stem (ますけい)＋ください');
    });

    test(
        'a けい term gets its English name only where the heading does not '
        'already give one', () {
      expect(plainGrammarHeading('いこうけい＋とおもっています（intention）'),
          'volitional form (いこうけい)＋とおもっています（intention）');
      expect(plainGrammarHeading('いこうけい (Volitional form)'),
          'いこうけい (Volitional form)');
      expect(plainGrammarHeading('じょうけんけい（Conditional Form）'),
          'じょうけんけい（Conditional Form）');
      expect(plainGrammarHeading('ぎもんし＋じょうけんけい＋いいですか'),
          'ぎもんし＋conditional form (じょうけんけい)＋いいですか');
    });

    test('every test course heading with a ふつうForm shows plain form instead',
        () {
      for (final l in (courseGrammar['grammar'] as List).cast<Map>()) {
        for (final p in (l['points'] as List).cast<Map>()) {
          final shown = plainGrammarHeading(p['pattern'] as String);
          expect(shown, isNot(contains('ふつうForm')));
          expect(shown, isNot(contains('ふつうFrom')));
          expect(RegExp(r'[ぁ-ん]Form').hasMatch(shown), isFalse, reason: shown);
        }
      }
    });

    test(
        'an item heading renames the terms of a grammar point only: every '
        'other kind keeps its own title', () {
      ItemDef titled(ItemKind kind) => ItemDef(
          id: 'x.${kind.name}',
          kind: kind,
          title: 'てForm＋います',
          prereqLevel: 0,
          probes: const []);
      for (final kind in ItemKind.values) {
        expect(itemHeading(titled(kind)),
            kind == ItemKind.grammar ? 'te form (て)＋います' : 'てForm＋います',
            reason: kind.name);
      }
    });
  });
}
