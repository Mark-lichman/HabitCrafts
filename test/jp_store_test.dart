// The study store (Task 8, D14, D26, A4, A5). One suite runs against all three implementations:
// `JpStoreMemory`, `JpStoreWeb` (the web store, over a `MemoryJpWebStorage`; its reload is in
// test/open_jp_store_test.dart) and `JpStoreSqlite` through the ffi factory. The SQLite-only
// group covers the schema version, the indexes, a reopen of the file, the upgrade steps (the
// version 1 file gaining the Discuss table among them) and the rollback of an answer that fails
// inside its transaction. The gated memory store holds a rebuild or an import open so an answer
// can try to land inside it.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart';
import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_web.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/speech_service.dart'
    show Judgement;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'jp_store_old_rows.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final grammarDoc = _read('test/fixtures/course/jp_grammar.json');
final catalog = ItemCatalog.fromDocs(
    grammarDoc, _read('test/fixtures/course/jp_lessons.json'));
const scheduler = FsrsScheduler();

final t0 = DateTime.utc(2026, 3, 2, 12);
DateTime at(int day, [int minute = 0]) =>
    t0.add(Duration(days: day, minutes: minute));

ItemDef firstOf(ItemKind kind) => catalog.ofKind(kind).first;

/// An attempt on [item]'s first scored probe, graded [grade], on local day [day].
Attempt answer(ItemDef item, int day, Grade grade,
    {Source source = Source.review,
    bool wasDue = true,
    int probe = 0,
    int minute = 0}) {
  // Any scored card, say cards included, so a history can tick every format (plan
  // 2026-11-30, Task 3).
  final p = item.scoredProbes.elementAt(probe % item.scoredProbes.length);
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: at(day, minute),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    wasDue: wasDue,
    source: source,
    sessionId: 's$day',
  );
}

/// [attempt] with a rating no [SrsRating] has: the replay throws on it.
Attempt withBadRating(Attempt attempt) =>
    Attempt.fromJson({...attempt.toJson(), 'rating': 9});

/// The error [withBadRating] trips in the replay (`SrsRating.fromValue`), pinned by message.
final Matcher throwsBadRating = throwsA(isA<ArgumentError>()
    .having((e) => e.message, 'message', 'Invalid rating value: 9'));

/// The scheduler without its load term: the nominal due day, whatever the load. The replay
/// through it must differ from the live states, or load spreading moved no due day and the
/// rebuild test proves nothing about the load term.
class _NoSpread extends FsrsScheduler {
  const _NoSpread();

  @override
  int nextDue(SrsState state, Map<int, int> loadByDay) =>
      state.lastReviewDay + state.interval;
}

/// A mastery state that cannot be serialised: the SQLite write throws inside its transaction.
class _Unwritable extends MasteryState {
  const _Unwritable(String id)
      : super(itemId: id, status: MasteryStatus.learning);

  @override
  Map<String, dynamic> toJson() => throw StateError('unwritable');
}

/// The error [_Unwritable] throws, pinned by message: a [StateError] raised before the mastery
/// write (by the store, or by sqflite) would pass a type check with no rollback to prove.
final Matcher throwsUnwritable = throwsA(
    isA<StateError>().having((e) => e.message, 'message', 'unwritable'));

/// A memory store whose read of every side event throws: the reads of one kind (#204) must
/// never reach it.
class _NoFullScan extends JpStoreMemory {
  @override
  Future<List<JpEvent>> sideEvents() =>
      throw StateError('read every side event');
}

/// A memory store whose log read (in a rebuild) and whole-record write (in an import) wait on
/// [gate], so a test can start an answer while either is open.
class _Gated extends JpStoreMemory {
  Completer<void>? gate;

  Future<void> _wait() => gate?.future ?? Future.value();

  @override
  Future<List<SeedEvent>> seeds() async {
    await _wait();
    return super.seeds();
  }

  @override
  Future<void> replaceAll(StudyLog log, ReplayResult result) async {
    await _wait();
    return super.replaceAll(log, result);
  }
}

/// The grammar point [id] as the asset defines it.
Map<String, dynamic> pointDef(String id) {
  for (final lesson in (grammarDoc['grammar'] as List)) {
    for (final p in ((lesson as Map)['points'] as List)) {
      if ((p as Map)['id'] == id) return Map<String, dynamic>.from(p);
    }
  }
  throw StateError('no grammar point $id');
}

/// The first example in the asset that joins forms with ／: its point id, its index among the
/// point's examples and its second form. Read from the asset, not from `sayItSentences`.
({String itemId, int index, String form}) firstSlashExample() {
  for (final lesson in (grammarDoc['grammar'] as List)) {
    for (final p in ((lesson as Map)['points'] as List)) {
      final examples = ((p as Map)['examples'] as List? ?? const []);
      for (var i = 0; i < examples.length; i++) {
        final jp = (examples[i] as Map)['jp'] as String;
        if (jp.contains('／')) {
          return (itemId: p['id'] as String, index: i, form: jp.split('／')[1]);
        }
      }
    }
  }
  throw StateError('the asset has no ／ example');
}

/// Appends [a] to the SharedPreferences score log the way a build before plan 2026-11-19
/// Task 13 wrote it (`jp.speak.scores`), for the v2 migration to read.
Future<void> addOldSpeakScore(SpeakAttempt a) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(SpeakScoreLog.prefsKey);
  final list = raw == null ? <Object?>[] : jsonDecode(raw) as List;
  await prefs.setString(
      SpeakScoreLog.prefsKey,
      // An old build wrote local time with no offset; toJson now writes UTC.
      jsonEncode([
        ...list,
        {...a.toJson(), 'at': a.at.toIso8601String()}
      ]));
}

/// An event of a kind a later build writes, named [wire], from another device (D3).
JpEvent unknownEvent(String wire, DateTime atUtc, Map<String, dynamic> body) =>
    JpEvent.fromFirestore({
      'eventId': newEventId(),
      'deviceId': 'phone-next',
      'atUtc': atUtc.toIso8601String(),
      'kind': wire,
      'body': body,
    });

typedef Opener = Future<JpStore> Function();

final Map<String, Opener> implementations = {
  'memory': () async => JpStoreMemory(),
  'web': () => JpStoreWeb.open(storage: MemoryJpWebStorage()),
  'sqlite': () => JpStoreSqlite.open(
      factory: databaseFactoryFfi, path: inMemoryDatabasePath),
};

void main() {
  sqfliteFfiInit();

  for (final entry in implementations.entries) {
    group('JpStore (${entry.key})', () {
      late JpStore store;
      setUp(() async => store = await entry.value());
      tearDown(() => store.close());

      test('appends attempts in order with row ids and filters by item',
          () async {
        final g = firstOf(ItemKind.grammar), w = firstOf(ItemKind.word);
        final a1 = await store.appendAttempt(answer(g, 1, Grade.clear));
        final a2 =
            await store.appendAttempt(answer(w, 1, Grade.hinted, minute: 1));
        final a3 = await store.appendAttempt(answer(g, 2, Grade.wrong));
        expect([a1.id, a2.id, a3.id], [1, 2, 3]);
        expect(await store.attempts(), [a1, a2, a3]);
        expect(await store.attempts(itemId: g.id), [a1, a3]);
        expect((await store.attempts()).first.hintLevel, 0);
      });

      test('eventsOfKind reads one kind of side event, oldest first (#204)',
          () async {
        expect(await store.eventsOfKind(JpEventKind.speakScore), isEmpty);
        final s2 = await store.recordSpeakScore({'n': 2}, atUtc: at(2));
        final s1 = await store.recordSpeakScore({'n': 1}, atUtc: at(1));
        final l1 = await store.setLastLesson('L1', atUtc: at(1));
        await store.setNote('n1', 'a note');
        await store.setDiscuss('n1', note: 'ask', atUtc: at(3));
        final l2 = await store.setLastLesson('L2', atUtc: at(4));
        List<String> ids(List<JpEvent> es) => [for (final e in es) e.eventId];
        expect(ids(await store.eventsOfKind(JpEventKind.speakScore)),
            [s1.eventId, s2.eventId]);
        expect(ids(await store.eventsOfKind(JpEventKind.lastLesson)),
            [l1.eventId, l2.eventId]);
        expect(await store.eventsOfKind(JpEventKind.note), hasLength(1));
        expect(await store.eventsOfKind(JpEventKind.discuss), hasLength(1));
        expect(await store.eventsOfKind(JpEventKind.attempt), isEmpty,
            reason: 'attempts and seeds are not side events');
        expect(await store.lastLesson(), 'L2');
        expect(ids(await store.speakScores()), [s1.eventId, s2.eventId]);
      });

      test('one answer writes its attempt, schedule and mastery together',
          () async {
        final g = firstOf(ItemKind.grammar);
        final out = await store.recordAnswer(answer(g, 5, Grade.clear),
            item: g, scheduler: scheduler);
        expect(await store.attempts(), [out.attempt]);
        expect(out.srs, isNotNull);
        expect(await store.srs(g.id), out.srs);
        expect(out.mastery!.status, MasteryStatus.learning);
        expect(out.mastery!.credits.length, 1);
        expect(await store.mastery(g.id), out.mastery);
      });

      test('overlapping answers on one item run in order and match a rebuild',
          () async {
        final g = firstOf(ItemKind.grammar);
        // Neither call is awaited before the next starts.
        final first = store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        final second = store.recordAnswer(answer(g, 2, Grade.clear),
            item: g, scheduler: scheduler);
        final outs = await Future.wait([first, second]);
        expect(outs[1].srs!.reps, 2,
            reason: 'the second answer reviews the first one\'s schedule');
        expect(outs[1].mastery!.credits.length, 2);
        final srs = await store.allSrs();
        final mastery = await store.allMastery();
        final result = await store.rebuild(catalog.byId, scheduler);
        expect(srs, result.srs);
        expect(mastery, result.mastery);
        // A failed answer does not break the chain for the next one.
        final bad = store.recordAnswer(withBadRating(answer(g, 3, Grade.clear)),
            item: g, scheduler: scheduler);
        final third = store.recordAnswer(answer(g, 3, Grade.clear, minute: 1),
            item: g, scheduler: scheduler);
        await expectLater(bad, throwsBadRating);
        expect((await third).srs!.reps, 3);
        expect((await store.attempts()).length, 3);
      });

      test('a mastery state for another item writes nothing', () async {
        final g = firstOf(ItemKind.grammar), w = firstOf(ItemKind.word);
        await expectLater(
            store.appendAttempt(answer(g, 1, Grade.clear),
                srs: scheduler.first(SrsRating.good, 1),
                mastery: MasteryState.initial(w.id)),
            throwsA(isA<ArgumentError>().having((e) => e.message, 'message',
                contains('written with an attempt on'))));
        expect(await store.attempts(), isEmpty);
        expect(await store.srs(g.id), isNull);
        expect(await store.mastery(w.id), isNull);
      });

      test('reads and writes SrsState and MasteryState', () async {
        final s = scheduler.first(SrsRating.hard, 3);
        await store.putSrs('x', s);
        expect(await store.srs('x'), s);
        expect(await store.allSrs(), {'x': s});
        const m = MasteryState(
            itemId: 'x',
            status: MasteryStatus.learning,
            credits: [
              ClearRef(
                  day: 3, template: 'fill', production: true, probeId: 'p0')
            ],
            lastScoredDay: 3);
        await store.putMastery(m);
        expect(await store.mastery('x'), m);
        expect(await store.allMastery(), {'x': m});
        expect(await store.srs('missing'), isNull);
        expect(await store.mastery('missing'), isNull);
      });

      test(
          'a seed writes a due day, no attempt, no schedule and no mastery (D26, PIN-7)',
          () async {
        final g = firstOf(ItemKind.grammar);
        await store.appendSeed(g.id, 7, atUtc: at(0));
        expect(await store.attempts(), isEmpty);
        expect(await store.srs(g.id), isNull);
        expect(await store.mastery(g.id), isNull);
        expect((await store.item(g.id))!.seedDueDay, 7);
        expect(await store.seeds(),
            [SeedEvent(id: 1, itemId: g.id, dueDay: 7, atUtc: at(0))]);
        // The earliest seeded due day wins.
        await store.appendSeed(g.id, 9, atUtc: at(0, 1));
        await store.appendSeed(g.id, 4, atUtc: at(0, 2));
        expect((await store.item(g.id))!.seedDueDay, 4);
        expect((await store.seeds()).length, 3);
        // A first real clear on a seeded item is its first credit.
        final out = await store.recordAnswer(answer(g, 4, Grade.clear),
            item: g, scheduler: scheduler);
        expect(out.mastery!.credits.length, 1);
        expect(out.mastery!.status, MasteryStatus.learning);
      });

      test(
          'due items on or before a day: stateful by FSRS, seeded by seed, sorted',
          () async {
        await store.appendSeeds([
          SeedEvent(itemId: 'b', dueDay: 2, atUtc: at(0)),
          SeedEvent(itemId: 'a', dueDay: 2, atUtc: at(0)),
          SeedEvent(itemId: 'c', dueDay: 9, atUtc: at(0)),
          SeedEvent(itemId: 'd', dueDay: 1, atUtc: at(0)),
        ]);
        await store.putSrs(
            's', scheduler.first(SrsRating.good, 0).copyWith(dueDay: 2));
        await store.putSrs(
            't', scheduler.first(SrsRating.good, 0).copyWith(dueDay: 30));
        // `d` has a schedule now: its FSRS due day replaces the seed's.
        await store.putSrs(
            'd', scheduler.first(SrsRating.good, 0).copyWith(dueDay: 12));
        expect(await store.dueOnOrBefore(2), const [
          DueItem(itemId: 's', dueDay: 2, seeded: false),
          DueItem(itemId: 'a', dueDay: 2, seeded: true),
          DueItem(itemId: 'b', dueDay: 2, seeded: true),
        ]);
        expect(await store.dueOnOrBefore(1), isEmpty);
        expect(await store.loadByDay(), {2: 3, 9: 1, 12: 1, 30: 1});
      });

      test(
          'a DayRecord per local day holds the plan, its position and completion',
          () async {
        expect(await store.lastDay(), isNull);
        expect(await store.day(40), isNull);
        final plan = jsonEncode({
          'entries': ['a', 'b', 'c'],
          'stretchOffer': false
        });
        await store.putDay(DayRecord(day: 40, plan: plan));
        await store
            .putDay(const DayRecord(day: 38, plan: '{}', completed: true));
        expect(await store.day(40), DayRecord(day: 40, plan: plan));
        await store.putDay(DayRecord(day: 40, plan: plan, position: 2));
        await store.putDay(
            (await store.day(40))!.copyWith(position: 3, completed: true));
        expect(await store.day(40),
            DayRecord(day: 40, plan: plan, position: 3, completed: true));
        expect(await store.lastDay(), 40);
      });

      test('clearDays removes every day plan and keeps the log and the flags',
          () async {
        final g = firstOf(ItemKind.grammar);
        await store.appendAttempt(answer(g, 1, Grade.clear));
        await store.putMeta('k', 'v');
        await store.putDay(const DayRecord(day: 38, plan: '{}'));
        await store.putDay(const DayRecord(day: 40, plan: '{}', position: 1));

        await store.clearDays();

        expect(await store.lastDay(), isNull);
        expect(await store.day(38), isNull);
        expect(await store.day(40), isNull);
        expect(await store.attempts(), hasLength(1));
        expect(await store.meta('k'), 'v');
      });

      test('notes and flags', () async {
        await store.setNote('n', kNoteCanUseIt);
        expect((await store.item('n'))!.note, kNoteCanUseIt);
        expect(await store.notes(), {'n': kNoteCanUseIt});
        await store.setNote('n', null);
        expect(await store.notes(), isEmpty);
        expect(await store.item('n'), isNull);
        expect(await store.meta('k'), isNull);
        await store.putMeta('k', 'v');
        expect(await store.meta('k'), 'v');
      });

      test(
          'removeMeta removes one flag, keeps the others, and allows a missing key',
          () async {
        await store.putMeta('k', 'v');
        await store.putMeta('other', 'w');

        await store.removeMeta('k');
        await store.removeMeta('never-set');

        expect(await store.meta('k'), isNull);
        expect(await store.meta('never-set'), isNull);
        expect(await store.meta('other'), 'w');
      });

      test(
          'early practice: a clear, a hinted or a self answer leaves the schedule alone, a wrong counts and is due tomorrow (PIN-14)',
          () async {
        final g = firstOf(ItemKind.grammar), w = firstOf(ItemKind.word);
        final first = await store.recordAnswer(answer(g, 10, Grade.clear),
            item: g, scheduler: scheduler);
        final early = await store.recordAnswer(
            answer(g, 11, Grade.clear, source: Source.early, wasDue: false),
            item: g,
            scheduler: scheduler);
        expect(early.srs, first.srs);
        expect(early.mastery, first.mastery);
        expect(await store.srs(g.id), first.srs);
        // A hinted and a self answer leave the schedule and the mastery alone too (PIN-14, ASK-2).
        for (final (grade, minute) in [(Grade.hinted, 1), (Grade.self, 2)]) {
          final out = await store.recordAnswer(
              answer(g, 11, grade,
                  source: Source.early, wasDue: false, minute: minute),
              item: g,
              scheduler: scheduler);
          expect(out.srs, first.srs, reason: '$grade');
          expect(out.mastery, first.mastery, reason: '$grade');
          expect(await store.srs(g.id), first.srs, reason: '$grade');
          expect(await store.mastery(g.id), first.mastery, reason: '$grade');
        }
        final wrong = await store.recordAnswer(
            answer(g, 11, Grade.wrong,
                source: Source.early, wasDue: false, minute: 5),
            item: g,
            scheduler: scheduler);
        expect(wrong.srs!.dueDay, 12);
        expect(wrong.srs!.lapses, 1);
        // A miss in Learning keeps the ticks (plan 2026-11-30, Task 3).
        expect(wrong.mastery!.ticksByFormat, first.mastery!.ticksByFormat);
        // An early wrong on an item with no schedule yet: due tomorrow all the same.
        expect(await store.srs(w.id), isNull);
        final fresh = await store.recordAnswer(
            answer(w, 11, Grade.wrong,
                source: Source.early, wasDue: false, minute: 6),
            item: w,
            scheduler: scheduler);
        expect(fresh.srs!.dueDay, 12);
        expect(fresh.srs,
            scheduler.first(SrsRating.again, 11).copyWith(dueDay: 12),
            reason: 'a first review rated Again, not a clear');
        expect(await store.srs(w.id), fresh.srs);
        expect((await store.attempts()).length, 6);
      });

      test('unscored and Say-it answers move neither schedule nor mastery',
          () async {
        final g = firstOf(ItemKind.grammar);
        final before = await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        final unscored = await store.recordAnswer(answer(g, 2, Grade.unscored),
            item: g, scheduler: scheduler);
        final sayIt = await store.recordAnswer(
            answer(g, 2, Grade.clear, source: Source.sayIt, minute: 1),
            item: g,
            scheduler: scheduler);
        expect(unscored.srs, before.srs);
        expect(sayIt.srs, before.srs);
        expect(sayIt.mastery, before.mastery);
      });

      test(
          'the first open under a new mastery rule rebuilds the cached states once '
          '(plan 2026-11-30, Task 3)', () async {
        final w = firstOf(ItemKind.word);
        for (final day in [0, 1]) {
          await store.recordAnswer(answer(w, day, Grade.clear),
              item: w, scheduler: scheduler);
        }
        final live = await store.mastery(w.id);
        final liveSrs = await store.srs(w.id);
        // A cached state the old rule wrote, Mastered with its old fields.
        await store.putMastery(MasteryState.fromJson({
          'itemId': w.id,
          'status': 'mastered',
          'clears': const [],
          'hintStreak': 0,
          'masteredOn': 1,
        }));
        expect((await store.mastery(w.id))!.status, MasteryStatus.mastered);
        expect(await store.meta(kMasteryRuleMetaKey), isNull);
        var lookups = 0;
        Future<ItemLookup> lookup() async {
          lookups++;
          return catalog.byId;
        }

        expect(await store.rebuildForMasteryRule(lookup, scheduler), isTrue);
        expect(await store.mastery(w.id), live);
        expect(await store.srs(w.id), liveSrs);
        expect(await store.meta(kMasteryRuleMetaKey), kMasteryRuleVersion);
        expect(lookups, 1);
        // Once the flag names this rule, the next open leaves the cache alone.
        await store.putMastery(MasteryState.initial(w.id));
        expect(await store.rebuildForMasteryRule(lookup, scheduler), isFalse);
        expect(await store.mastery(w.id), MasteryState.initial(w.id));
        expect(lookups, 1);
      });

      test(
          'a store flagged learning-mastery-1 rebuilds a word cached as Waiting without '
          'its hear credits (plan 2026-11-30, Task 7)', () async {
        // The flag the build before the word hear card wrote, as a literal: the test must
        // not read it from the constant it checks.
        const before = 'learning-mastery-1';
        final w = firstOf(ItemKind.word);
        expect(w.formats, contains(AttemptFormat.hear));
        // A right answer in every format but hear, on separate days: all the credits the
        // word needed before it had a hear card.
        final others = [
          for (var i = 0; i < w.scoredProbes.length; i++)
            if (w.scoredProbes.elementAt(i).format != AttemptFormat.hear) i
        ];
        expect(others, isNotEmpty);
        var day = 0;
        for (var round = 0; round < 3; round++) {
          for (final probe in others) {
            await store.recordAnswer(
                answer(w, day++, Grade.clear, probe: probe),
                item: w,
                scheduler: scheduler);
          }
        }
        final live = await store.mastery(w.id);
        expect(live!.status, MasteryStatus.learning,
            reason: 'the word still needs its hear credits');
        // The cached state that build left: Waiting, with one check counted.
        final stale = MasteryState(
            itemId: w.id,
            status: MasteryStatus.waiting,
            leftLearningOn: day - 1,
            checks: 1,
            checkFrom: day - 1);
        await store.putMastery(stale);
        await store.putMeta(kMasteryRuleMetaKey, before);

        expect(
            await store.rebuildForMasteryRule(
                () async => catalog.byId, scheduler),
            isTrue);
        expect(await store.mastery(w.id), live);
        expect(await store.meta(kMasteryRuleMetaKey), isNot(before));
        // The mirror: the flag this build writes leaves the same cached state alone.
        await store.putMastery(stale);
        expect(
            await store.rebuildForMasteryRule(
                () async => catalog.byId, scheduler),
            isFalse);
        expect(await store.mastery(w.id), stale);
      });

      test(
          'a store with no attempt takes the mastery rule flag without loading the '
          'catalog', () async {
        expect(
            await store.rebuildForMasteryRule(
                () async => throw StateError('the catalog was loaded'),
                scheduler),
            isFalse);
        expect(await store.meta(kMasteryRuleMetaKey), kMasteryRuleVersion);
      });

      test(
          'a failed mastery rule rebuild is reported, opens the store, and runs again '
          'on the next open', () async {
        final w = firstOf(ItemKind.word);
        await store.recordAnswer(answer(w, 0, Grade.clear),
            item: w, scheduler: scheduler);
        await upgradeMasteryRule(store,
            lookup: () async => throw StateError('no catalog'));
        expect(await store.meta(kMasteryRuleMetaKey), isNull,
            reason: 'the flag waits for a rebuild that finished');
        await upgradeMasteryRule(store, lookup: () async => catalog.byId);
        expect(await store.meta(kMasteryRuleMetaKey), kMasteryRuleVersion);
      });

      test(
          'a rebuild from the log and the seed events lands on the live states',
          () async {
        // A 120-day learner over a slice of the catalog, answering whatever is due, with load
        // spreading over a crowded seed, early practice, Say-it and late seeds in the mix.
        final rng = Random(8);
        final items = [
          ...catalog.ofKind(ItemKind.grammar).take(12),
          ...catalog.ofKind(ItemKind.word).take(20),
          ...catalog.ofKind(ItemKind.particle).take(6),
          ...catalog.ofKind(ItemKind.conjugation).take(6),
        ];
        // One word answered right on every card on days 0 to 2 ends Learning on day 2. A
        // right answer on days 4, 9 and 21, one in each check window, masters it (plan
        // 2026-11-30, Task 3), so the rebuild has every state to land on.
        // A second word answered the same on days 0 to 2 only waits for its first check.
        final steady = catalog.ofKind(ItemKind.word).elementAt(25);
        final waiter = catalog.ofKind(ItemKind.word).elementAt(26);
        const steadyDays = {
          0: true,
          1: true,
          2: true,
          4: false,
          9: false,
          21: false
        };
        await store.appendSeeds([
          for (var i = 0; i < items.length; i++)
            SeedEvent(itemId: items[i].id, dueDay: i % 10, atUtc: at(-1)),
          // A crowded far day pushes spread due days around.
          for (var i = 0; i < 40; i++)
            SeedEvent(itemId: 'crowd.$i', dueDay: 30 + i % 3, atUtc: at(-1)),
        ]);
        for (var day = 0; day < 120; day++) {
          final due = await store.dueOnOrBefore(day);
          var minute = 0;
          final everyCard = steadyDays[day];
          if (everyCard != null) {
            for (final item in [steady, if (everyCard) waiter]) {
              final cards = everyCard ? item.scoredProbes.length : 1;
              for (var i = 0; i < cards; i++) {
                await store.recordAnswer(
                    answer(item, day, Grade.clear, probe: i, minute: minute++),
                    item: item,
                    scheduler: scheduler);
              }
            }
          }
          for (final d in due) {
            final item = catalog.byId(d.itemId);
            if (item == null) continue;
            final roll = rng.nextDouble();
            final grade = roll < 0.80
                ? Grade.clear
                : roll < 0.90
                    ? Grade.hinted
                    : roll < 0.97
                        ? Grade.wrong
                        : Grade.unscored;
            await store.recordAnswer(
                answer(item, day, grade,
                    probe: rng.nextInt(5), minute: minute++),
                item: item,
                scheduler: scheduler);
          }
          if (day % 9 == 0) {
            final item = items[rng.nextInt(items.length)];
            await store.recordAnswer(
                answer(item, day, rng.nextBool() ? Grade.clear : Grade.wrong,
                    source: Source.early, wasDue: false, minute: minute++),
                item: item,
                scheduler: scheduler);
            await store.recordAnswer(
                answer(item, day, Grade.clear,
                    source: Source.sayIt, minute: minute++),
                item: item,
                scheduler: scheduler);
          }
        }
        // Late seeds, after every attempt is logged (more lessons ticked after the first
        // launch), all on a day an attempt's spread chose from a window wider than one day.
        // A replay that applied every seed first would show that attempt the late seeds on its
        // day, a load the live writer never saw, and spread it onto another day of its window.
        // The seeds follow the last attempt, so no later review (which reads `lastReviewDay`,
        // not the due day) hides the moved day from the equality below.
        final spread = (await store.allSrs()).values.firstWhere(
            (s) =>
                s.dueDay > 119 &&
                (s.interval * loadSpreadFraction).round() >= 1,
            orElse: () => throw StateError('no spread due day past day 119'));
        await store.appendSeeds([
          for (var i = 0; i < 10; i++)
            SeedEvent(itemId: 'late.$i', dueDay: spread.dueDay, atUtc: at(120)),
        ]);
        final srs = await store.allSrs();
        final mastery = await store.allMastery();
        final load = await store.loadByDay();
        // The load term moved at least one due day: without it the replay lands elsewhere.
        expect(
            replayLog(await store.exportLog(), catalog.byId, const _NoSpread())
                .srs,
            isNot(srs),
            reason:
                'the history reaches states where load spreading moves due days');
        // The history holds Learning, Waiting and Mastered states (plan 2026-11-30, Task 3).
        final statuses = {for (final m in mastery.values) m.status};
        expect(
            statuses,
            containsAll([
              MasteryStatus.learning,
              MasteryStatus.waiting,
              MasteryStatus.mastered
            ]));
        expect(mastery[steady.id]!.masteredOn, 21);
        expect(mastery[waiter.id]!.status, MasteryStatus.waiting);

        // Wreck the caches, then rebuild from the log.
        for (final id in srs.keys) {
          await store.putSrs(id, scheduler.first(SrsRating.again, 0));
        }
        for (final id in mastery.keys) {
          await store.putMastery(MasteryState.initial(id));
        }
        final result = await store.rebuild(catalog.byId, scheduler);
        expect(result.srs, srs);
        expect(await store.allSrs(), srs);
        expect(await store.allMastery(), mastery);
        expect(await store.loadByDay(), load);
        expect((await store.item('crowd.1'))!.seedDueDay, 31);
      });

      test('a rebuild restores seeded due days (D26)', () async {
        final w = firstOf(ItemKind.word);
        await store.appendSeeds([
          SeedEvent(itemId: w.id, dueDay: 3, atUtc: at(0)),
          SeedEvent(itemId: 'other', dueDay: 6, atUtc: at(0)),
        ]);
        await store.replaceDerived(
            const ReplayResult(srs: {}, mastery: {}, seedDue: {}));
        expect(await store.dueOnOrBefore(10), isEmpty);
        await store.rebuild(catalog.byId, scheduler);
        expect(await store.dueOnOrBefore(10), [
          DueItem(itemId: w.id, dueDay: 3, seeded: true),
          const DueItem(itemId: 'other', dueDay: 6, seeded: true),
        ]);
        expect(await store.attempts(), isEmpty);
      });

      test(
          'export writes JSON Lines with a header and reads back through the replay',
          () async {
        final g = firstOf(ItemKind.grammar), p = firstOf(ItemKind.particle);
        await store.appendSeed(p.id, 2, atUtc: at(0));
        // Two notes, written in the reverse of their id order: the export sorts them.
        final noted = {g.id: kNoteCanUseIt, p.id: 'other'};
        for (final id in noted.keys.toList()..sort((a, b) => b.compareTo(a))) {
          await store.setNote(id, noted[id]);
        }
        for (final (day, grade) in [
          (1, Grade.clear),
          (4, Grade.hinted),
          (9, Grade.clear)
        ]) {
          await store.recordAnswer(answer(g, day, grade),
              item: g, scheduler: scheduler);
        }
        await store.recordAnswer(answer(p, 2, Grade.wrong),
            item: p, scheduler: scheduler);
        final text = await exportStudy(store, exportedAt: at(10));
        final lines = const LineSplitter().convert(text);
        final header = jsonDecode(lines.first) as Map<String, dynamic>;
        expect(header['format'], kStudyExportFormat);
        expect(header['version'], kStudyExportVersion);
        expect(
            [header['attempts'], header['seeds'], header['notes']], [4, 1, 2]);
        expect(lines.length, 8);
        for (final l in lines.skip(1)) {
          expect(jsonDecode(l), isA<Map<String, dynamic>>());
        }
        final noteIds = [
          for (final l in lines.skip(1))
            if (l.contains('"type":"note"'))
              (jsonDecode(l) as Map<String, dynamic>)['itemId'] as String
        ];
        expect(noteIds, noted.keys.toList()..sort());

        // Into a fresh store of each kind: the same states and the same export.
        for (final open in implementations.values) {
          final other = await open();
          try {
            await other.putDay(const DayRecord(day: 1, plan: '{}'));
            await other.putMeta('k', 'v');
            await other.appendSeed('stale', 1, atUtc: at(0));
            // A logged attempt too: the import restarts both row id sequences, or the
            // re-export's ids drift from the file's.
            await other.recordAnswer(answer(g, 20, Grade.wrong),
                item: g, scheduler: scheduler);
            await importStudy(other, text,
                lookup: catalog.byId, scheduler: scheduler);
            expect(await other.allSrs(), await store.allSrs());
            expect(await other.allMastery(), await store.allMastery());
            expect(await other.notes(), noted);
            expect(await other.dueOnOrBefore(1000),
                await store.dueOnOrBefore(1000));
            expect(await other.day(1), isNotNull, reason: 'days stay');
            expect(await other.meta('k'), 'v', reason: 'flags stay');
            expect(await exportStudy(other, exportedAt: at(10)), text);
          } finally {
            await other.close();
          }
        }
      });

      test(
          'a bad export is refused, by the guard it trips, and changes nothing',
          () async {
        final g = firstOf(ItemKind.grammar);
        await store.appendSeed('keep', 1, atUtc: at(0));
        await store.setNote('keep', 'note');
        await store.setDiscuss('keep', note: 'mark', atUtc: at(0));
        final kept = await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        final good = encodeStudyExport(const StudyLog(), exportedAt: at(0));
        final oneAttempt = encodeStudyExport(
            StudyLog(attempts: [withBadRating(answer(g, 2, Grade.clear))]),
            exportedAt: at(0));
        final bad = <String, String>{
          '': 'empty',
          '{"format":"other","version":1}': 'line 1 is not the header',
          good.replaceFirst('"version":$kStudyExportVersion',
                  '"version":${kStudyExportVersion + 1}'):
              'version ${kStudyExportVersion + 1} is not readable',
          '$good{"type":"seed","itemId":"x","dueDay":1,"atUtc":"2026-01-01T00:00:00.000Z"}\n':
              'line counts disagree',
          '${good}not json\n': 'line 2 is not a JSON object',
          oneAttempt: 'line 2: FormatException: rating 9 is outside 1 to 4',
          // A blank line is skipped and still counted: the named line is the file's own.
          '$good\n\nnot json\n': 'line 4 is not a JSON object',
          '\n{"format":"other","version":1}\n': 'line 2 is not the header',
        };
        for (final e in bad.entries) {
          await expectLater(
              importStudy(store, e.key,
                  lookup: catalog.byId, scheduler: scheduler),
              throwsA(isA<FormatException>()
                  .having((x) => x.message, 'message', contains(e.value))),
              reason: e.key);
        }
        expect((await store.seeds()).single.itemId, 'keep');
        expect(await store.attempts(), [kept.attempt]);
        expect(await store.notes(), {'keep': 'note'});
        expect(await store.discussMarks(),
            {'keep': DiscussMark(itemId: 'keep', note: 'mark', atUtc: at(0))});
        expect(await store.srs(g.id), kept.srs);
        expect(await store.mastery(g.id), kept.mastery);
      });

      test('an unknown event kind is kept as an opaque side event (D3)',
          () async {
        final g = firstOf(ItemKind.grammar);
        await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        await store.setNote(g.id, 'mine');
        await store.markPushed(
            [for (final e in await store.unpushedEvents()) e.eventId]);
        final before = await store.rebuild(catalog.byId, scheduler);
        final unknown = unknownEvent('futureKind', at(2), {
          'itemId': g.id,
          'note': 'not a note',
          'deep': {
            'n': [1, 2]
          }
        });
        // Its body names an item, as a note does: it must still move no note.
        expect(await store.appendRemoteEvents([unknown, unknown]), [unknown]);
        expect(await store.appendRemoteEvents([unknown]), isEmpty,
            reason: 'appended once, by id');
        expect(await store.unpushedEvents(), isEmpty,
            reason: 'a remote event is already on the server');
        expect(await store.notes(), {g.id: 'mine'});
        final held = (await store.sideEvents())
            .singleWhere((e) => e.eventId == unknown.eventId);
        expect(held.kind, JpEventKind.unknown);
        expect(held.wire, 'futureKind');
        expect(held.toFirestore(), unknown.toFirestore(),
            reason: 'kept unchanged');
        expect([
          for (final e in await store.eventsOfKind(JpEventKind.unknown))
            e.eventId
        ], [
          unknown.eventId
        ]);
        expect(await store.eventsOfKind(JpEventKind.note), hasLength(1));
        expect((await store.allEvents()).map((e) => e.wire),
            containsAll(['attempt', 'note', 'futureKind']));
        // The replay skips it.
        final after = await store.rebuild(catalog.byId, scheduler);
        expect(after.srs, before.srs);
        expect(after.mastery, before.mastery);
        // The export writes it back under its raw name; an import into any store keeps it.
        final text = await exportStudy(store, exportedAt: at(10));
        final line = const LineSplitter()
            .convert(text)
            .map((l) => jsonDecode(l) as Map<String, dynamic>)
            .singleWhere((j) => j['type'] == 'futureKind');
        expect(line['eventId'], unknown.eventId);
        expect(line['body'], unknown.body);
        for (final open in implementations.values) {
          final other = await open();
          try {
            await importStudy(other, text,
                lookup: catalog.byId, scheduler: scheduler);
            final back = (await other.sideEvents())
                .singleWhere((e) => e.eventId == unknown.eventId);
            expect(back.toFirestore(), unknown.toFirestore());
            expect(await exportStudy(other, exportedAt: at(10)), text);
            // Imported from a file, it uploads under its raw name.
            final up = (await other.unpushedEvents())
                .singleWhere((e) => e.eventId == unknown.eventId);
            expect(up.toFirestore()['kind'], 'futureKind');
          } finally {
            await other.close();
          }
        }
      });

      test(
          'an attempt with an unknown grade, source or template is kept and moves nothing (D3)',
          () async {
        final g = firstOf(ItemKind.grammar);
        await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        final before = await store.rebuild(catalog.byId, scheduler);
        JpEvent remote(String key, String value, int day) =>
            attemptEvent(Attempt.fromJson({
              ...answer(g, day, Grade.wrong).toJson(),
              key: value,
            }).withEvent(eventId: newEventId(), deviceId: 'phone-next'));
        final sent = [
          remote('grade', 'futureGrade', 3),
          remote('source', 'futureSource', 4),
          remote('template', 'futureTemplate', 5),
        ];
        expect(await store.appendRemoteEvents(sent), sent);
        final after = await store.rebuild(catalog.byId, scheduler);
        expect(after.srs, before.srs, reason: 'no schedule move');
        expect(after.mastery, before.mastery, reason: 'no mastery move');
        final kept = await store.attempts();
        expect(kept, hasLength(4));
        expect([for (final a in kept.skip(1)) a.hasUnknownValue],
            [true, true, true]);
        // Each comes back out with its raw value, as it went in.
        final out = {
          for (final e in await store.allEvents())
            if (e.kind == JpEventKind.attempt) e.eventId: e.toFirestore()
        };
        for (final e in sent) {
          expect(out[e.eventId], e.toFirestore());
        }
        final text = await exportStudy(store, exportedAt: at(10));
        for (final raw in [
          '"futureGrade"',
          '"futureSource"',
          '"futureTemplate"'
        ]) {
          expect(text, contains(raw));
        }
        // An answer recorded live on top of them still lands as before.
        final live = await store.recordAnswer(answer(g, 6, Grade.wrong),
            item: g, scheduler: scheduler);
        expect(live.srs, isNotNull);
      });

      test(
          'a known attempt keeps a body field it does not know through the store, sync and export (#261)',
          () async {
        final g = firstOf(ItemKind.grammar);
        final sent = attemptEvent(Attempt.fromJson({
          ...answer(g, 3, Grade.clear).toJson(),
          'futureField': 'kept',
          'futureNested': {
            'n': [1, 2]
          },
        }).withEvent(eventId: newEventId(), deviceId: 'phone-next'));
        expect(sent.body['futureField'], 'kept');
        expect(await store.appendRemoteEvents([sent]), [sent]);
        final held = (await store.attempts()).single;
        expect(held.hasUnknownValue, isFalse);
        expect(held.extra, {
          'futureField': 'kept',
          'futureNested': {
            'n': [1, 2]
          },
        });
        // Sync write-back: the event comes back out byte for byte.
        final out = (await store.allEvents())
            .singleWhere((e) => e.eventId == sent.eventId);
        expect(jsonEncode(out.toFirestore()), jsonEncode(sent.toFirestore()));
        // The fold still credits the answer as a known one.
        final rebuilt = await store.rebuild(catalog.byId, scheduler);
        expect(rebuilt.mastery[g.id]!.credits, hasLength(1));
        // Export, then import into every store: the field rides along.
        final text = await exportStudy(store, exportedAt: at(10));
        expect(text, contains('"futureField":"kept"'));
        for (final open in implementations.values) {
          final other = await open();
          try {
            await importStudy(other, text,
                lookup: catalog.byId, scheduler: scheduler);
            expect((await other.attempts()).single.extra, held.extra);
            expect(await exportStudy(other, exportedAt: at(10)), text);
            final back = (await other.allEvents())
                .singleWhere((e) => e.eventId == sent.eventId);
            expect(back.body, sent.body);
          } finally {
            await other.close();
          }
        }
      });

      // The oracle is the held row itself, read back from the store: the import must name its
      // event once, with no legacy event beside it, whichever time the held row kept.
      Future<void> expectImportMapsOntoHeld(
          {required DateTime heldAt, required DateTime fileAt}) async {
        final g = firstOf(ItemKind.grammar);
        Attempt timed(DateTime t) => Attempt.fromJson({
              ...answer(g, 1, Grade.clear).toJson(),
              'atUtc': t.toIso8601String()
            });
        final held = (await store.recordAnswer(timed(heldAt),
                item: g, scheduler: scheduler))
            .attempt;
        expect(held.atUtc, heldAt, reason: 'the store kept the held time');
        final bare = Attempt.fromJson(timed(fileAt).toJson()
          ..remove('id')
          ..remove('eventId')
          ..remove('deviceId'));
        await store.importLog(
            StudyLog(attempts: [bare]), catalog.byId, scheduler);
        final events = await store.allEvents();
        expect([for (final e in events) e.eventId], [held.eventId],
            reason: 'the held event once, and no legacy event beside it');
        final kept = (await store.attempts()).single;
        expect(kept.eventId, held.eventId);
        expect(kept.deviceId, held.deviceId);
        expect(kept.deviceId, isNotNull);
        expect(kept.atUtc, legacyTime(fileAt),
            reason: 'the imported row takes the time cut to the millisecond');
      }

      // The seed arm of the same match, by the same oracle.
      Future<void> expectSeedImportMapsOntoHeld(
          {required DateTime heldAt, required DateTime fileAt}) async {
        await store.appendSeed('seeded', 3, atUtc: heldAt);
        final held = (await store.seeds()).single;
        expect(held.atUtc, heldAt, reason: 'the store kept the held time');
        await store.importLog(
            StudyLog(
                seeds: [SeedEvent(itemId: 'seeded', dueDay: 3, atUtc: fileAt)]),
            catalog.byId,
            scheduler);
        final events = await store.allEvents();
        expect([for (final e in events) e.eventId], [held.eventId],
            reason: 'the held event once, and no legacy event beside it');
        final kept = (await store.seeds()).single;
        expect(kept.eventId, held.eventId);
        expect(kept.deviceId, held.deviceId);
        expect(kept.deviceId, isNotNull);
        expect(kept.atUtc, legacyTime(fileAt),
            reason: 'the imported row takes the time cut to the millisecond');
      }

      final fine = at(1).add(const Duration(microseconds: 321));
      test(
          'an id-less import maps onto a held attempt kept with microseconds, by its own time',
          () => expectImportMapsOntoHeld(heldAt: fine, fileAt: fine));

      test(
          'an id-less import with microseconds maps onto a held attempt cut to the millisecond',
          () =>
              expectImportMapsOntoHeld(heldAt: legacyTime(fine), fileAt: fine));

      test(
          'an id-less seed import maps onto a held seed kept with microseconds, by its own time',
          () => expectSeedImportMapsOntoHeld(heldAt: fine, fileAt: fine));

      test(
          'an id-less seed import with microseconds maps onto a held seed cut to the millisecond',
          () => expectSeedImportMapsOntoHeld(
              heldAt: legacyTime(fine), fileAt: fine));

      test('a log the replay rejects is not imported', () async {
        final g = firstOf(ItemKind.grammar);
        await store.appendSeed('keep', 1, atUtc: at(0));
        await store.setDiscuss('keep', note: 'mark', atUtc: at(0));
        final kept = await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        final log = StudyLog(
            attempts: [withBadRating(answer(g, 2, Grade.clear))],
            seeds: [SeedEvent(itemId: 'x', dueDay: 1, atUtc: at(0))]);
        await expectLater(
            store.importLog(log, catalog.byId, scheduler), throwsBadRating);
        expect((await store.seeds()).single.itemId, 'keep');
        expect(await store.attempts(), [kept.attempt]);
        expect(await store.discussMarks(),
            {'keep': DiscussMark(itemId: 'keep', note: 'mark', atUtc: at(0))});
        expect(await store.srs(g.id), kept.srs);
        expect(await store.mastery(g.id), kept.mastery);
        expect((await store.item('keep'))!.seedDueDay, 1);
      });

      group('Discuss marks (PIN-6)', () {
        test('a mark is set with an optional short note, replaced and cleared',
            () async {
          final g = firstOf(ItemKind.grammar), p = firstOf(ItemKind.particle);
          expect(await store.discussMarks(), isEmpty);
          expect(await store.discuss(g.id), isNull);

          await store.setDiscuss(g.id, atUtc: at(1));
          await store.setDiscuss(p.id,
              note: '  ask about に vs で ', atUtc: at(2));
          expect(await store.discuss(g.id),
              DiscussMark(itemId: g.id, atUtc: at(1)));
          expect((await store.discuss(p.id))!.note, 'ask about に vs で',
              reason: 'the note is trimmed');
          expect((await store.discussMarks()).keys.toSet(), {g.id, p.id});

          // Setting again replaces the mark; a blank note is no note.
          await store.setDiscuss(p.id, note: '   ', atUtc: at(3));
          expect(await store.discuss(p.id),
              DiscussMark(itemId: p.id, atUtc: at(3)));
          await store.setDiscuss(g.id, note: 'politeness', atUtc: at(4));
          expect(await store.discuss(g.id),
              DiscussMark(itemId: g.id, note: 'politeness', atUtc: at(4)));

          await store.clearDiscuss(g.id);
          expect(await store.discuss(g.id), isNull);
          expect((await store.discussMarks()).keys, [p.id]);
          // Clearing an unmarked item is a no-op.
          await store.clearDiscuss('never-marked');
          expect((await store.discussMarks()).keys, [p.id]);
        });

        test('a mark is kept apart from the learner note and the seed',
            () async {
          final g = firstOf(ItemKind.grammar);
          await store.appendSeed(g.id, 4, atUtc: at(0));
          await store.setNote(g.id, kNoteCanUseIt);
          await store.setDiscuss(g.id, note: 'x', atUtc: at(1));
          expect(await store.notes(), {g.id: kNoteCanUseIt});
          expect((await store.item(g.id))!.seedDueDay, 4);
          await store.clearDiscuss(g.id);
          expect(await store.notes(), {g.id: kNoteCanUseIt});
          expect((await store.item(g.id))!.seedDueDay, 4);
          await store.setNote(g.id, null);
          await store.setDiscuss(g.id, atUtc: at(2));
          await store.setNote(g.id, kNoteCanUseIt);
          await store.setNote(g.id, null);
          expect(await store.discuss(g.id), isNotNull,
              reason: 'clearing the note leaves the mark');
        });

        test(
            'setting and clearing marks changes no attempt, schedule or mastery',
            () async {
          final g = firstOf(ItemKind.grammar), p = firstOf(ItemKind.particle);
          await store.appendSeed(p.id, 6, atUtc: at(0));
          for (final (day, grade) in [(1, Grade.clear), (5, Grade.wrong)]) {
            await store.recordAnswer(answer(g, day, grade),
                item: g, scheduler: scheduler);
          }
          Future<List<Object?>> snapshot() async => [
                await store.attempts(),
                await store.seeds(),
                await store.allSrs(),
                await store.allMastery(),
                await store.dueOnOrBefore(1000),
                await store.loadByDay(),
              ];
          final before = await snapshot();

          await store.setDiscuss(g.id, note: 'why wrong?', atUtc: at(6));
          await store.setDiscuss(p.id, atUtc: at(6));
          await store.setDiscuss('unknown-item', atUtc: at(6));
          expect(await snapshot(), before,
              reason: 'a set touches nothing else');

          // A rebuild replays the log alone: the marks change none of its states.
          final rebuilt = await store.rebuild(catalog.byId, scheduler);
          expect(rebuilt.srs, before[2]);
          expect(rebuilt.mastery, before[3]);
          expect(await snapshot(), before);
          expect((await store.discussMarks()).length, 3,
              reason: 'a rebuild keeps the marks');

          await store.clearDiscuss(g.id);
          expect(await snapshot(), before,
              reason: 'a clear touches nothing else');
        });

        test('marks ride the export and replace the record on import',
            () async {
          final g = firstOf(ItemKind.grammar), p = firstOf(ItemKind.particle);
          await store.recordAnswer(answer(g, 1, Grade.clear),
              item: g, scheduler: scheduler);
          await store.setNote(g.id, kNoteCanUseIt);
          // Written in the reverse of their id order: the export sorts them.
          await store.setDiscuss(p.id, note: 'は or が', atUtc: at(2));
          await store.setDiscuss(g.id, atUtc: at(1));
          final marks = await store.discussMarks();

          final text = await exportStudy(store, exportedAt: at(10));
          final lines = const LineSplitter().convert(text);
          final header = jsonDecode(lines.first) as Map<String, dynamic>;
          expect(header['discuss'], 2);
          final discussLines = [
            for (final l in lines.skip(1))
              if ((jsonDecode(l) as Map)['type'] == 'discuss')
                jsonDecode(l) as Map<String, dynamic>
          ];
          expect(discussLines.map((j) => j['itemId']), [g.id, p.id]..sort());
          expect(discussLines.firstWhere((j) => j['itemId'] == g.id),
              isNot(contains('note')),
              reason: 'a mark with no note writes no note key');
          expect(decodeStudyExport(text).discuss, marks);

          for (final open in implementations.values) {
            final other = await open();
            try {
              await other.setDiscuss('stale', note: 'gone', atUtc: at(0));
              await importStudy(other, text,
                  lookup: catalog.byId, scheduler: scheduler);
              expect(await other.discussMarks(), marks,
                  reason: 'the import replaces the marks');
              expect(await other.allSrs(), await store.allSrs());
              expect(await other.allMastery(), await store.allMastery());
              expect(await other.notes(), {g.id: kNoteCanUseIt});
              expect(await exportStudy(other, exportedAt: at(10)), text);
            } finally {
              await other.close();
            }
          }
        });

        test(
            'an export written before this plan imports unchanged (End state 8)',
            () async {
          final fixture =
              File('test/fixtures/study_export_v1.jsonl').readAsStringSync();
          final fixtureLines = const LineSplitter().convert(fixture);
          final fixtureHeader =
              jsonDecode(fixtureLines.first) as Map<String, dynamic>;
          expect(fixtureHeader['version'], 1,
              reason: 'the fixture is a pre-plan export');
          expect(fixtureHeader, isNot(contains('discuss')));

          final log = decodeStudyExport(fixture);
          expect([
            log.attempts.length,
            log.seeds.length,
            log.notes.length
          ], [
            fixtureHeader['attempts'],
            fixtureHeader['seeds'],
            fixtureHeader['notes']
          ]);
          expect(log.discuss, isEmpty);

          await store.setDiscuss('stale', atUtc: at(0));
          final result = await importStudy(store, fixture,
              lookup: catalog.byId, scheduler: scheduler);
          expect(await store.discussMarks(), isEmpty);
          expect(await store.attempts(), log.attempts,
              reason: 'no attempt is rewritten');
          expect(await store.seeds(), log.seeds);
          expect(await store.notes(), log.notes);
          expect(await store.allSrs(), result.srs);
          expect(await store.allMastery(), result.mastery);
          expect(result.srs, isNotEmpty);
          expect(result.mastery, isNotEmpty);

          // Re-exported, every record line is the fixture's own once the event id the import
          // gave it (plan 2026-11-19, Task 1) is taken out, and every line has one. A legacy
          // row carries no device id (operator ruling, Checkpoint 2026-11-19). The header
          // moves to this build's version and gains zero Discuss and event counts.
          final again = const LineSplitter()
              .convert(await exportStudy(store, exportedAt: at(10)));
          expect(again.length, fixtureLines.length);
          for (var i = 1; i < again.length; i++) {
            final line = jsonDecode(again[i]) as Map<String, dynamic>;
            expect(line['eventId'], isA<String>(), reason: again[i]);
            expect(line.containsKey('deviceId'), isFalse, reason: again[i]);
            final own = {...line}..remove('eventId');
            if (line['type'] == 'note') own.remove('atUtc');
            expect(jsonEncode(own), fixtureLines[i]);
          }
          final header = jsonDecode(again.first) as Map<String, dynamic>;
          expect(header, {
            ...fixtureHeader,
            'version': kStudyExportVersion,
            'discuss': 0,
            'events': 0,
          });
        });

        test('a Discuss line the header does not count is refused', () async {
          final good = encodeStudyExport(const StudyLog(), exportedAt: at(0));
          final mark = jsonEncode({
            'type': 'discuss',
            'itemId': 'x',
            'atUtc': at(0).toIso8601String()
          });
          final v1 = '{"format":"$kStudyExportFormat","version":1,'
              '"exportedAtUtc":"${at(0).toIso8601String()}",'
              '"attempts":0,"seeds":0,"notes":0}\n';
          for (final text in ['$good$mark\n', '$v1$mark\n']) {
            await expectLater(
                importStudy(store, text,
                    lookup: catalog.byId, scheduler: scheduler),
                throwsA(isA<FormatException>().having((x) => x.message,
                    'message', contains('line counts disagree'))),
                reason: text);
          }
          await expectLater(
              importStudy(store, '$good{"type":"discuss","itemId":"x"}\n',
                  lookup: catalog.byId, scheduler: scheduler),
              throwsA(isA<FormatException>()
                  .having((x) => x.message, 'message', contains('line 2'))));
        });
      });

      group('the v2 migration', () {
        final point = catalog.ofKind(ItemKind.grammar).first;
        final other = catalog.ofKind(ItemKind.grammar)[1];
        final third = catalog.ofKind(ItemKind.grammar)[2];
        final today = localDay(DateTime(2026, 11, 3, 9));
        final sentence = sayItSentences(grammarDoc)
            .entries
            .firstWhere((e) => e.value.itemId == point.id);
        // A practice sentence and a ／-split example form, read from the asset itself.
        final practice = (pointDef(point.id)['practice'] as List).first as Map;
        final practiceKana = (practice['prompt'] as String)
            .replaceAll('＿＿', practice['answer'] as String);
        final slash = firstSlashExample();
        final spokenAt = [
          DateTime(2026, 10, 20, 19),
          DateTime(2026, 10, 21, 19),
          DateTime(2026, 10, 23, 19),
          DateTime(2026, 10, 24, 19),
        ];

        setUp(() async {
          SharedPreferences.setMockInitialValues({});
          // Written the way the v2 screens write them.
          await SelfCheck.set(point.id, 'review_needed');
          await SelfCheck.set(other.id, 'can_use_it');
          await SelfCheck.set('mari.L99.9', 'review_needed');
          await SelfCheck.set(third.id, 'something_else');
          await addOldSpeakScore(SpeakAttempt(
              sentence: sentence.key,
              verdict: Judgement.correct,
              at: spokenAt[0]));
          await addOldSpeakScore(SpeakAttempt(
              sentence: sentence.key,
              verdict: Judgement.unverified,
              at: spokenAt[1],
              selfMark: false));
          await addOldSpeakScore(SpeakAttempt(
              sentence: 'どこにもないぶん',
              verdict: Judgement.correct,
              at: DateTime(2026, 10, 22, 19)));
          await addOldSpeakScore(SpeakAttempt(
              sentence: practiceKana,
              verdict: Judgement.correct,
              at: spokenAt[2]));
          await addOldSpeakScore(SpeakAttempt(
              sentence: slash.form,
              verdict: Judgement.correct,
              at: spokenAt[3]));
        });

        /// The attempt the migration writes for the first spoken sentence.
        Attempt firstSayIt({String sessionId = kV2MigrationSession}) => Attempt(
              itemId: point.id,
              probeId: sentence.value.probeId,
              template: kSayItTemplate,
              production: true,
              selfGraded: false,
              atUtc: spokenAt[0].toUtc(),
              localDay: localDay(spokenAt[0]),
              grade: Grade.clear,
              rating: fsrsRatingFor(Grade.clear),
              wasDue: false,
              source: Source.sayIt,
              sessionId: sessionId,
            );

        Future<V2MigrationReport> migrate() async => migrateV2Keys(
              store,
              await SharedPreferences.getInstance(),
              grammar: grammarDoc,
              known: (id) => catalog.byId(id) != null,
              today: today,
              nowUtc: DateTime.utc(2026, 11, 3, 9),
            );

        test('imports self-checks and Say-it history once and leaves the keys',
            () async {
          final report = await migrate();
          expect(report.dueToday, 1);
          expect(report.notes, 1);
          expect(report.sayIt, 4);
          expect(report.alreadyLogged, 0);
          expect(report.skipped, 3);

          // review_needed: due today, by a seed event, with no attempt on the self-check.
          expect(await store.dueOnOrBefore(today),
              [DueItem(itemId: point.id, dueDay: today, seeded: true)]);
          expect(await store.notes(), {other.id: kNoteCanUseIt});
          expect(await store.srs(other.id), isNull);

          // Say-it history: on the point, never credit, never a schedule.
          final log = await store.attempts();
          expect(log.map((a) => a.itemId).toSet(), {point.id, slash.itemId});
          expect(
              log.every((a) => a.source == Source.sayIt && !a.wasDue), isTrue);
          // The example, the practice item (answer in the blank) and the ／-split form each
          // name the probe they came from.
          expect(log.map((a) => a.probeId), [
            sentence.value.probeId,
            sentence.value.probeId,
            'p0',
            'ex${slash.index}'
          ]);
          expect(log.map((a) => a.grade),
              [Grade.clear, Grade.unscored, Grade.clear, Grade.clear],
              reason: 'an unverified check is never wrong');
          // Each attempt keeps its own instant and local day, not the migration's.
          expect(log.map((a) => a.localDay), spokenAt.map(localDay).toList());
          expect(
              log.map((a) => a.atUtc), spokenAt.map((d) => d.toUtc()).toList());
          expect(await store.srs(point.id), isNull);
          await store.rebuild(catalog.byId, scheduler);
          expect((await store.mastery(point.id))!.status, MasteryStatus.neu);
          expect(await store.srs(point.id), isNull);
          expect(await store.srs(slash.itemId), isNull);

          // The keys stay for one release.
          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getString('jp.selfcheck.${point.id}'), 'review_needed');
          expect(prefs.getString(SpeakScoreLog.prefsKey), isNotNull);

          // Once only.
          final again = await migrate();
          expect(again.alreadyRan, isTrue);
          expect((await store.attempts()).length, 4);
          expect((await store.seeds()).length, 1);
        });

        // The first spoken time as a phone keeps it, with microseconds, and the same time cut
        // to the millisecond by plain epoch arithmetic (not by `legacyTime`, the code under
        // test).
        final spokenMicro = spokenAt[0].add(const Duration(microseconds: 300));
        final spokenCut = DateTime.fromMillisecondsSinceEpoch(
            spokenMicro.millisecondsSinceEpoch,
            isUtc: true);

        /// Rewrites the first old score's time to [at], the way an old build wrote it.
        Future<void> setFirstOldScoreTime(DateTime at) async {
          final prefs = await SharedPreferences.getInstance();
          final list =
              jsonDecode(prefs.getString(SpeakScoreLog.prefsKey)!) as List;
          (list.first as Map)['at'] = at.toIso8601String();
          await prefs.setString(SpeakScoreLog.prefsKey, jsonEncode(list));
        }

        for (final (name, oldScoreAt, loggedAt)
            in <(String, DateTime, DateTime)>[
          ('on a whole millisecond', spokenAt[0], spokenAt[0].toUtc()),
          // A pre-v3 run logged the attempt, and the v3 migration then cut its time.
          ('cut by the v3 migration', spokenMicro, spokenCut),
          // The mirror: the store still holds the microseconds.
          ('logged with its microseconds', spokenMicro, spokenMicro.toUtc()),
        ]) {
          test(
              'a run cut short before the flag logs no Say-it attempt twice '
              '($name)', () async {
            expect(spokenCut.isBefore(spokenMicro), isTrue,
                reason: 'the fixture is under a millisecond past the cut');
            await setFirstOldScoreTime(oldScoreAt);
            // The first run died after the seed and one Say-it attempt, before the flag.
            await store.appendSeed(point.id, today,
                atUtc: DateTime.utc(2026, 11, 3, 9));
            await store.appendAttempt(Attempt.fromJson({
              ...firstSayIt(sessionId: 'first-run').toJson(),
              'atUtc': loggedAt.toIso8601String(),
            }));
            final report = await migrate();
            expect(report.sayIt, 3);
            expect(report.alreadyLogged, 1);
            expect(report.dueToday, 1);
            final log = await store.attempts();
            expect(log.length, 4);
            expect(
                log.where((a) =>
                    a.itemId == point.id &&
                    a.probeId == sentence.value.probeId &&
                    a.atUtc.millisecondsSinceEpoch ==
                        oldScoreAt.millisecondsSinceEpoch),
                hasLength(1));
            expect(log.first.sessionId, 'first-run',
                reason: 'the logged one stays');
            // The seed repeats in the log and the item is still due once, today.
            expect((await store.seeds()).length, 2);
            expect(await store.dueOnOrBefore(today),
                [DueItem(itemId: point.id, dueDay: today, seeded: true)]);
            expect((await migrate()).alreadyRan, isTrue);
          });
        }

        test('a logged Say-it attempt a millisecond away is another attempt',
            () async {
          // The cut is to the millisecond and no wider: the neighbor does not hide the entry.
          await setFirstOldScoreTime(spokenMicro);
          await store.appendAttempt(Attempt.fromJson({
            ...firstSayIt(sessionId: 'first-run').toJson(),
            'atUtc': spokenCut
                .add(const Duration(milliseconds: 1))
                .toIso8601String(),
          }));
          final report = await migrate();
          expect(report.sayIt, 4);
          expect(report.alreadyLogged, 0);
          expect((await store.attempts()).length, 5);
        });

        test(
            'an unreadable score log is counted as skipped, never read as empty',
            () async {
          for (final (raw, name) in [
            ('not json', 'not JSON'),
            ('{"a":1}', 'not a list'),
            (1, 'not a string'),
          ]) {
            await store.close();
            store = await entry.value();
            final prefs = await SharedPreferences.getInstance();
            if (raw is String) {
              await prefs.setString(SpeakScoreLog.prefsKey, raw);
            } else {
              await prefs.setInt(SpeakScoreLog.prefsKey, raw as int);
            }
            final report = await migrate();
            expect(report.sayIt, 0, reason: name);
            expect(report.skipped, 3, reason: '$name: two keys and the blob');
            expect(await store.attempts(), isEmpty, reason: name);
            expect(await store.meta(kV2MigrationFlag), isNotNull, reason: name);
          }
        });
      });
    });
  }

  test('every drill sentence of every lesson maps to a point of that lesson',
      () {
    // The oracle is the drill's own `lessonSentences` over each whole lesson, not the map
    // under test. A sentence it would show must land on a point of its lesson.
    final map = sayItSentences(grammarDoc);
    var sentences = 0, practice = 0, forms = 0;
    for (final lesson in (grammarDoc['grammar'] as List)) {
      final l = Map<String, dynamic>.from(lesson as Map);
      final ids = {for (final p in l['points'] as List) (p as Map)['id']};
      for (final s in lessonSentences(l)) {
        sentences++;
        final hit = map[s.kana];
        expect(hit, isNotNull, reason: 'lesson ${l['lesson']}: ${s.kana}');
        expect(ids, contains(hit!.itemId), reason: s.kana);
        if (hit.probeId.startsWith('p')) practice++;
        if (RegExp(r'^ex\d+$').hasMatch(hit.probeId)) forms++;
      }
    }
    expect(sentences, greaterThan(0));
    expect(practice, greaterThan(0), reason: 'the practice branch is mapped');
    expect(forms, greaterThan(0), reason: 'the examples branch is mapped');
    // A ／-joined example maps each form, by the asset's own split.
    final slash = firstSlashExample();
    expect(
        map[slash.form], (itemId: slash.itemId, probeId: 'ex${slash.index}'));
  });

  test(
      'the last lesson, the say-it scores, a side event write and an import read one kind (#204)',
      () async {
    final store = _NoFullScan();
    await store.recordSpeakScore({'n': 1}, atUtc: at(1));
    await store.setLastLesson('L1', atUtc: at(1));
    await store.setLastLesson('L2', atUtc: at(1));
    await store.setNote('n1', 'a');
    await store.setNote('n1', null);
    await store.setDiscuss('n1', note: 'ask', atUtc: at(2));
    await store.clearDiscuss('n1');
    expect(await store.lastLesson(), 'L2');
    expect(await store.speakScores(), hasLength(1));
    await store.importLog(
        StudyLog(
            notes: const {'n2': 'kept'},
            discuss: {'n2': DiscussMark(itemId: 'n2', atUtc: at(2))}),
        catalog.byId,
        scheduler);
    expect(await store.notes(), {'n2': 'kept'});
    await store.close();
  });

  group('the write chain', () {
    final g = firstOf(ItemKind.grammar);

    test('an answer never lands between a rebuild\'s read and its write',
        () async {
      final store = _Gated();
      final first = await store.recordAnswer(answer(g, 1, Grade.clear),
          item: g, scheduler: scheduler);
      store.gate = Completer<void>();
      final rebuilding = store.rebuild(catalog.byId, scheduler);
      final answering = store.recordAnswer(answer(g, 2, Grade.clear),
          item: g, scheduler: scheduler);
      // Everything that can run before the gate opens has run.
      await Future<void>.delayed(Duration.zero);
      expect(await store.attempts(), [first.attempt],
          reason: 'the answer waits for the rebuild');
      store.gate!.complete();
      final result = await rebuilding;
      final second = await answering;
      expect(result.srs[g.id], first.srs);
      expect(second.srs!.reps, 2);
      expect(await store.srs(g.id), second.srs,
          reason: 'the answer\'s write stands, not the stale replay');
      expect(await store.mastery(g.id), second.mastery);
      expect((await store.attempts()).length, 2);
      await store.close();
    });

    test('an answer never lands during an import\'s write', () async {
      final store = _Gated();
      store.gate = Completer<void>();
      final log =
          StudyLog(seeds: [SeedEvent(itemId: 'x', dueDay: 1, atUtc: at(0))]);
      final importing = store.importLog(log, catalog.byId, scheduler);
      final answering = store.recordAnswer(answer(g, 1, Grade.clear),
          item: g, scheduler: scheduler);
      await Future<void>.delayed(Duration.zero);
      expect(await store.attempts(), isEmpty,
          reason: 'the answer waits for the import');
      store.gate!.complete();
      await importing;
      final out = await answering;
      expect(await store.attempts(), [out.attempt]);
      expect(await store.srs(g.id), out.srs);
      expect((await store.seeds()).single.itemId, 'x');
      await store.close();
    });

    // The kept-record restore (jp_sync_host_service.dart `_restoreKept`) joins a record into
    // the working one: an answer recorded while it runs must survive its replace.
    group('a merge import', () {
      final extra = StudyLog(attempts: [answer(g, 0, Grade.clear)]);

      Future<void> expectAll(JpStore store, List<Attempt> answered) async {
        final events = {for (final a in await store.attempts()) a.eventId};
        expect(events, hasLength(answered.length + 1),
            reason: 'the joined attempt and every answer, each once');
        for (final a in answered) {
          expect(events, contains(a.eventId), reason: 'the answer survives');
        }
      }

      test('keeps an answer recorded after the merge starts', () async {
        final store = _Gated();
        final first = await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        store.gate = Completer<void>();
        final merging = store.mergeImport(extra, catalog.byId, scheduler);
        final answering = store.recordAnswer(answer(g, 2, Grade.clear),
            item: g, scheduler: scheduler);
        await Future<void>.delayed(Duration.zero);
        expect(await store.attempts(), [first.attempt],
            reason: 'the answer waits for the merge');
        store.gate!.complete();
        await merging;
        final second = await answering;
        await expectAll(store, [first.attempt, second.attempt]);
        expect(await store.srs(g.id), second.srs,
            reason: 'the answer\'s write follows the merge\'s replay');
        await store.close();
      });

      test('keeps an answer recorded before the merge starts', () async {
        final store = JpStoreMemory();
        final answering = store.recordAnswer(answer(g, 2, Grade.clear),
            item: g, scheduler: scheduler);
        final merging = store.mergeImport(extra, catalog.byId, scheduler);
        final out = await answering;
        final result = await merging;
        await expectAll(store, [out.attempt]);
        expect(result.srs[g.id]!.reps, 2,
            reason: 'the merge replays the answer with the joined attempt');
        await store.close();
      });
    });

    test('a failed rebuild does not break the chain for the next answer',
        () async {
      final store = JpStoreMemory();
      await store.appendAttempt(withBadRating(answer(g, 1, Grade.clear)));
      final rebuilding = store.rebuild(catalog.byId, scheduler);
      final answering = store.recordAnswer(answer(g, 2, Grade.clear),
          item: g, scheduler: scheduler);
      await expectLater(rebuilding, throwsBadRating);
      expect((await answering).srs, isNotNull);
      await store.close();
    });
  });

  test(
      'sayItGrade: a speech close is hinted, unverified is never wrong (PIN-3)',
      () {
    SpeakAttempt spoke(Judgement verdict, {bool? selfMark}) => SpeakAttempt(
        sentence: 'x', verdict: verdict, at: at(0), selfMark: selfMark);
    expect(sayItGrade(spoke(Judgement.correct)), Grade.clear);
    expect(sayItGrade(spoke(Judgement.close)), Grade.hinted);
    expect(sayItGrade(spoke(Judgement.wrong)), Grade.wrong);
    expect(sayItGrade(spoke(Judgement.unverified, selfMark: true)), Grade.self);
    expect(sayItGrade(spoke(Judgement.unverified, selfMark: false)),
        Grade.unscored);
    expect(sayItGrade(spoke(Judgement.unverified)), Grade.unscored);
  });

  test('the web store keeps unknown events and values across a reload (D3)',
      () async {
    final storage = MemoryJpWebStorage();
    final g = firstOf(ItemKind.grammar);
    final unknown = unknownEvent('futureKind', at(2), {'lesson': 31});
    final attempt = attemptEvent(Attempt.fromJson({
      ...answer(g, 3, Grade.clear).toJson(),
      'grade': 'futureGrade',
      'source': 'futureSource',
    }).withEvent(eventId: newEventId(), deviceId: 'phone-next'));
    var store = await JpStoreWeb.open(storage: storage);
    await store.appendRemoteEvents([unknown, attempt]);
    final sent = [for (final e in await store.allEvents()) e.toFirestore()];
    await store.close();
    store = await JpStoreWeb.open(storage: storage);
    expect([for (final e in await store.allEvents()) e.toFirestore()], sent);
    expect(sent, containsAll([unknown.toFirestore(), attempt.toFirestore()]));
    await store.close();
  });

  test(
      'the shared store runs the mastery rule rebuild on its first open '
      '(plan 2026-11-30, Task 3)', () async {
    debugSetSharedJpStore(null);
    addTearDown(() => debugSetSharedJpStore(null));
    final store = JpStoreMemory();
    expect(await sharedJpStore(open: () async => store), same(store));
    expect(await store.meta(kMasteryRuleMetaKey), kMasteryRuleVersion);
  });

  group('JpStoreSqlite', () {
    test('an answer that fails inside its transaction writes nothing',
        () async {
      final store = await JpStoreSqlite.open(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      try {
        final g = firstOf(ItemKind.grammar);
        // The throw lands in the mastery write, after the attempt and schedule rows went
        // in: only a rollback leaves all three empty.
        await expectLater(
            store.appendAttempt(answer(g, 1, Grade.clear),
                srs: scheduler.first(SrsRating.good, 1),
                mastery: _Unwritable(g.id)),
            throwsUnwritable);
        expect(await store.attempts(), isEmpty);
        expect(await store.srs(g.id), isNull);
        expect(await store.mastery(g.id), isNull);
      } finally {
        await store.close();
      }
    });

    test('an import whose derived write fails keeps the old record', () async {
      final store = await JpStoreSqlite.open(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      try {
        final g = firstOf(ItemKind.grammar);
        await store.appendSeed('keep', 1, atUtc: at(0));
        await store.setNote('keep', 'note');
        await store.setDiscuss('keep', note: 'mark', atUtc: at(0));
        await store.putMeta('k', 'v');
        final kept = await store.recordAnswer(answer(g, 1, Grade.clear),
            item: g, scheduler: scheduler);
        // The throw lands in the mastery write, after the new log and the new schedule rows
        // went in: only one transaction over both leaves the old record whole.
        final log = StudyLog(
            attempts: [answer(g, 2, Grade.clear)],
            seeds: [SeedEvent(itemId: 'x', dueDay: 2, atUtc: at(0))],
            notes: const {'x': 'new'},
            discuss: {'x': DiscussMark(itemId: 'x', atUtc: at(1))});
        final result = ReplayResult(
            srs: {g.id: scheduler.first(SrsRating.good, 2)},
            mastery: {g.id: _Unwritable(g.id)},
            seedDue: const {'x': 2});
        await expectLater(store.replaceAll(log, result), throwsUnwritable);
        expect((await store.seeds()).single.itemId, 'keep');
        expect(await store.attempts(), [kept.attempt]);
        expect(await store.notes(), {'keep': 'note'});
        expect(await store.discussMarks(),
            {'keep': DiscussMark(itemId: 'keep', note: 'mark', atUtc: at(0))});
        expect(await store.srs(g.id), kept.srs);
        expect(await store.mastery(g.id), kept.mastery);
        expect((await store.item('keep'))!.seedDueDay, 1);
        expect(await store.item('x'), isNull);
        expect(await store.meta('k'), 'v');
      } finally {
        await store.close();
      }
    });

    test('a read of one kind never decodes the say-it score rows (#204)',
        () async {
      final dir = await Directory.systemTemp.createTemp('jp_store_test');
      final path = '${dir.path}/jp_study.db';
      try {
        var store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        await store.recordSpeakScore({'n': 1}, atUtc: at(1));
        await store.setLastLesson('L1', atUtc: at(1));
        await store.close();
        // A score row no decode survives: only a read that skips it still works.
        final raw = await databaseFactoryFfi.openDatabase(path);
        await raw.update('events', {'body': '{'},
            where: 'kind = ?', whereArgs: [JpEventKind.speakScore.wire]);
        await raw.close();

        store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        try {
          expect(await store.lastLesson(), 'L1');
          await store.setLastLesson('L2', atUtc: at(2));
          await store.setNote('n1', 'a note');
          expect(await store.lastLesson(), 'L2');
          expect(await store.notes(), {'n1': 'a note'});
          await expectLater(store.speakScores(), throwsFormatException,
              reason: 'the fixture row is unreadable');
        } finally {
          await store.close();
        }
      } finally {
        try {
          await dir.delete(recursive: true);
        } on FileSystemException {
          // Windows can hold the file a moment after close.
        }
      }
    });

    test('unknown events and values survive a reopen of the file (D3)',
        () async {
      final dir = await Directory.systemTemp.createTemp('jp_store_test');
      final path = '${dir.path}/jp_study.db';
      try {
        final g = firstOf(ItemKind.grammar);
        final unknown = unknownEvent('futureKind', at(2), {'lesson': 31});
        final attempt = attemptEvent(Attempt.fromJson({
          ...answer(g, 3, Grade.clear).toJson(),
          'grade': 'futureGrade',
          'source': 'futureSource',
          'template': 'futureTemplate',
        }).withEvent(eventId: newEventId(), deviceId: 'phone-next'));
        var store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        await store.appendRemoteEvents([unknown, attempt]);
        final sent = {
          for (final e in await store.allEvents()) e.eventId: e.toFirestore()
        };
        await store.close();
        store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        expect({
          for (final e in await store.allEvents()) e.eventId: e.toFirestore()
        }, sent);
        expect(sent[unknown.eventId], unknown.toFirestore());
        expect(sent[attempt.eventId], attempt.toFirestore());
        await store.close();
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('the file survives a reopen, and the schema is the planned one',
        () async {
      final dir = await Directory.systemTemp.createTemp('jp_store_test');
      final path = '${dir.path}/jp_study.db';
      try {
        final g = firstOf(ItemKind.grammar);
        var store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        final out = await store.recordAnswer(answer(g, 3, Grade.clear),
            item: g, scheduler: scheduler);
        await store.appendSeed('seeded', 5, atUtc: at(0));
        await store
            .putDay(const DayRecord(day: 3, plan: '{"x":1}', position: 1));
        await store.close();

        store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        expect(await store.schemaVersion(), kJpStoreSchemaVersion);
        expect(await store.attempts(), [out.attempt]);
        expect(await store.srs(g.id), out.srs);
        expect(await store.mastery(g.id), out.mastery);
        expect((await store.item('seeded'))!.seedDueDay, 5);
        expect(await store.lastDay(), 3);
        await store.close();

        final db = await databaseFactoryFfi.openDatabase(path);
        final tables = (await db.rawQuery(
                "SELECT name FROM sqlite_master WHERE type = 'table'"))
            .map((r) => r['name'])
            .toSet();
        expect(
            tables,
            containsAll(
                ['items', 'srs', 'mastery', 'attempts', 'days', 'discuss']));
        final indexes = await db.rawQuery(
            "SELECT tbl_name, sql FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL");
        expect(
            indexes.map((r) => r['sql'] as String),
            containsAll([
              contains('ON srs (dueDay)'),
              contains('ON attempts (itemId)'),
            ]));
        await db.close();
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test(
        'a version 1 file upgrades to the Discuss table and keeps every row (PIN-6)',
        () async {
      final dir = await Directory.systemTemp.createTemp('jp_store_test');
      final path = '${dir.path}/jp_study.db';
      try {
        final g = firstOf(ItemKind.grammar);
        // A file as the build before the Discuss marks wrote it: version 1, no upgrade step,
        // its rows written with that build's columns.
        var store = await JpStoreSqlite.open(
            factory: databaseFactoryFfi, path: path, version: 1, upgrades: {});
        expect(await store.schemaVersion(), 1);
        await store.close();
        final out = await JpStoreMemory().recordAnswer(
            answer(g, 3, Grade.clear),
            item: g,
            scheduler: scheduler);
        await writeOldRows(path,
            attempts: [out.attempt],
            srs: {g.id: out.srs!},
            mastery: [out.mastery!],
            seeds: [SeedEvent(itemId: 'seeded', dueDay: 5, atUtc: at(0))],
            notes: {g.id: kNoteCanUseIt});

        store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        expect(kJpStoreSchemaVersion, 3);
        expect(await store.schemaVersion(), 3);
        expect(await store.attempts(), [out.attempt]);
        expect(await store.srs(g.id), out.srs);
        expect(await store.mastery(g.id), out.mastery);
        expect((await store.item('seeded'))!.seedDueDay, 5);
        expect(await store.notes(), {g.id: kNoteCanUseIt});
        expect(await store.discussMarks(), isEmpty);
        await store.setDiscuss(g.id, note: 'ask Mari', atUtc: at(4));
        await store.close();

        store =
            await JpStoreSqlite.open(factory: databaseFactoryFfi, path: path);
        expect(await store.discuss(g.id),
            DiscussMark(itemId: g.id, note: 'ask Mari', atUtc: at(4)));
        expect(await store.attempts(), [out.attempt]);
        await store.close();
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('onUpgrade runs the step to each later version and keeps the rows',
        () async {
      final dir = await Directory.systemTemp.createTemp('jp_store_test');
      final path = '${dir.path}/jp_study.db';
      try {
        final g = firstOf(ItemKind.grammar);
        // A version 1 file: the seam's own step 2 must be the one that runs.
        var store = await JpStoreSqlite.open(
            factory: databaseFactoryFfi, path: path, version: 1, upgrades: {});
        await store.close();
        final out = await JpStoreMemory().recordAnswer(
            answer(g, 3, Grade.clear),
            item: g,
            scheduler: scheduler);
        await writeOldRows(path,
            attempts: [out.attempt],
            srs: {g.id: out.srs!},
            mastery: [out.mastery!]);

        final ran = <int>[];
        final toV2 = {
          2: (Database db) async {
            ran.add(2);
            await db.execute('CREATE TABLE v2 (x INTEGER)');
          },
        };
        store = await JpStoreSqlite.open(
            factory: databaseFactoryFfi,
            path: path,
            version: 2,
            upgrades: toV2);
        expect(ran, [2]);
        expect(await store.schemaVersion(), 2);
        expect(await store.attempts(), [out.attempt]);
        expect(await store.srs(g.id), out.srs);
        await store.close();

        // No step to version 3: the open throws, and the file stays at 2 with its rows.
        await expectLater(
            JpStoreSqlite.open(
                factory: databaseFactoryFfi,
                path: path,
                version: 3,
                upgrades: toV2),
            throwsA(isA<StateError>().having((e) => e.message, 'message',
                contains('no upgrade step to version 3'))));
        store = await JpStoreSqlite.open(
            factory: databaseFactoryFfi,
            path: path,
            version: 2,
            upgrades: toV2);
        expect(ran, [2], reason: 'a step runs once per file');
        expect(await store.schemaVersion(), 2);
        expect(await store.attempts(), [out.attempt]);
        await store.close();
      } finally {
        await dir.delete(recursive: true);
      }
    });

    test('onCreate at a later version runs the steps after version 1',
        () async {
      final ran = <int>[];
      final store = await JpStoreSqlite.open(
          factory: databaseFactoryFfi,
          path: inMemoryDatabasePath,
          version: 3,
          upgrades: {
            2: (db) async => ran.add(2),
            3: (db) async => ran.add(3),
          });
      try {
        expect(ran, [2, 3]);
        expect(await store.schemaVersion(), 3);
        expect(await store.attempts(), isEmpty);
      } finally {
        await store.close();
      }
      await expectLater(
          JpStoreSqlite.open(
              factory: databaseFactoryFfi,
              path: inMemoryDatabasePath,
              version: 2,
              upgrades: {}),
          throwsA(isA<StateError>().having((e) => e.message, 'message',
              contains('no upgrade step to version 2'))));
    });
  });
}
