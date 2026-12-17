// The lesson sources and the lesson_done event (plan 2026-12-16, Task 5, End state 1, D3, D4,
// PIN-3, PIN-4).
//
// `Source.lesson` is a first-run lesson answer: the Learning rule credits it as it credits a
// practice answer, and it is never a surprise check. `Source.lessonRepeat` is an answer in a
// repeated lesson: it changes nothing, in the mastery fold and in the schedule. A
// `lesson_done` side event records that a lesson's first run ended, so every device agrees.
// Every store, sync and the export keep it. A build before these names reads each as unknown
// (D3), which the existing unknown-value tests pin with neutral names.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_event.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_web.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Item implements ItemDefLike {
  const _Item(this.id, this.formats);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 2;
  @override
  bool get hasProductionProbe => false;
  @override
  int get probeCount => 2;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  final Set<AttemptFormat> formats;
}

// A word asked by picking and by writing: pick needs 1 credit, write needs 3.
const word = _Item('L30_02', {AttemptFormat.pick, AttemptFormat.write});
const String tPick = 'choose';
const String tWrite = 'cloze';

var _seq = 0;

Attempt att(int day, Grade grade, Source source,
    {String template = tWrite, bool due = false, String itemId = 'L30_02'}) {
  _seq++;
  return Attempt(
    itemId: itemId,
    probeId: 'p1',
    template: template,
    production: false,
    selfGraded: false,
    atUtc: DateTime.utc(2026, 1, 1, 12).add(Duration(days: day, minutes: _seq)),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    wasDue: due,
    source: source,
    durationMs: 8000,
    sessionId: 's$_seq',
  );
}

MasteryState replay(List<Attempt> attempts) =>
    masteryFromAttempts(word, attempts);

/// The answers that finish Learning for [word] from [from]: one pick credit, then three write
/// credits on three days, all first-run lesson answers. Learning ends on day [from] + 2.
List<Attempt> learnInLessons({int from = 0}) => [
      att(from, Grade.clear, Source.lesson, template: tPick),
      for (var k = 0; k < 3; k++) att(from + k, Grade.clear, Source.lesson),
    ];

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final DateTime t0 = DateTime.utc(2026, 3, 2, 12);
DateTime at(int day, [int minute = 0]) =>
    t0.add(Duration(days: day, minutes: minute));
DateTime now = at(0);
DateTime clock() => now;

typedef Opener = Future<JpStore> Function();

final Map<String, Opener> stores = {
  'memory': () async => JpStoreMemory(clock: clock),
  'sqlite': () => JpStoreSqlite.open(
      factory: databaseFactoryFfi, path: inMemoryDatabasePath, clock: clock),
  'web': () => JpStoreWeb.open(storage: MemoryJpWebStorage(), clock: clock),
};

/// A `lesson_done` event from another device.
JpEvent remoteDone(String lessonId, DateTime atUtc) => JpEvent(
      eventId: newEventId(),
      deviceId: 'phone-b',
      atUtc: atUtc,
      kind: JpEventKind.lessonDone,
      body: {'lessonId': lessonId},
    );

List<Map<String, dynamic>> contentOf(Iterable<JpEvent> events) =>
    [for (final e in events) e.toFirestore()];

void main() {
  sqfliteFfiInit();
  setUp(() => now = at(0));

  group('the lesson sources (PIN-3)', () {
    test('both are sources this build knows, and round-trip by name', () {
      expect(Source.fromWire('lesson'), Source.lesson);
      expect(Source.fromWire('lessonRepeat'), Source.lessonRepeat);
      for (final s in [Source.lesson, Source.lessonRepeat]) {
        final a = att(1, Grade.clear, s);
        expect(a.hasUnknownValue, isFalse);
        final back = Attempt.fromJson(a.toJson());
        expect(back.source, s);
        expect(back.rawSource, isNull);
        expect(back.toJson()['source'], s.name);
      }
      // A name no build of this one writes stays unknown and keeps its raw name (D3).
      final later = Attempt.fromJson(
          {...att(1, Grade.clear, Source.review).toJson(), 'source': 'zeta'});
      expect(later.source, Source.unknown);
      expect(later.toJson()['source'], 'zeta');
    });

    test('a first-run lesson answer earns a tick by the existing rule', () {
      // Not due, not a review: a lesson answer still earns its credit, as practice does.
      final first = att(0, Grade.clear, Source.lesson, template: tPick);
      expect(creditOf(first), AnswerCredit.earned);
      final s = replay([first]);
      expect(s.status, MasteryStatus.learning);
      expect(s.ticks(AttemptFormat.pick), 1);

      // The same answers as practice fold to the same state.
      final lesson = learnInLessons();
      final practice = [
        for (final a in lesson)
          att(a.localDay, a.grade, Source.review,
              template: a.template, due: true),
      ];
      expect(replay(lesson).status, MasteryStatus.waiting);
      expect(replay(lesson).status, replay(practice).status);
      expect(replay(lesson).leftLearningOn, replay(practice).leftLearningOn);
      expect(replay(lesson).ticksByFormat, replay(practice).ticksByFormat);

      // Once per format per local day, as practice.
      final twice = replay([
        att(5, Grade.clear, Source.lesson),
        att(5, Grade.clear, Source.lesson),
      ]);
      expect(twice.ticks(AttemptFormat.write), 1);
    });

    test('a repeat earns nothing and changes nothing', () {
      final repeat = att(0, Grade.clear, Source.lessonRepeat, template: tPick);
      expect(creditOf(repeat), AnswerCredit.none);
      expect(replay([repeat]), MasteryState.initial(word.id));
      expect(replay([repeat]).status, MasteryStatus.neu);

      // In Learning: no tick, no last scored day.
      final first = att(0, Grade.clear, Source.lesson);
      final before = replay([first]);
      final after = replay([
        first,
        att(1, Grade.clear, Source.lessonRepeat),
        att(2, Grade.wrong, Source.lessonRepeat),
        att(3, Grade.clear, Source.lessonRepeat, template: tPick),
      ]);
      expect(after, before);
      expect(after.lastScoredDay, 0);

      // In Waiting: a due repeat is no check, and a due repeat miss is no miss.
      final learnt = learnInLessons();
      final waiting = replay(learnt);
      expect(waiting.status, MasteryStatus.waiting);
      for (final g in [Grade.clear, Grade.wrong]) {
        expect(
            replay([
              ...learnt,
              att(2 + kCheckWindows[0].min, g, Source.lessonRepeat, due: true),
            ]),
            waiting);
      }
    });

    test('no lesson answer counts as a surprise check', () {
      final learnt = learnInLessons();
      final left = replay(learnt).leftLearningOn!;
      final inWindow = left + kCheckWindows[0].min;

      // A due lesson answer inside the first window: no check, though a due review would be.
      final lessonRight = replay(
          [...learnt, att(inWindow, Grade.clear, Source.lesson, due: true)]);
      expect(lessonRight.status, MasteryStatus.waiting);
      expect(lessonRight.checks, 0);
      final reviewRight = replay(
          [...learnt, att(inWindow, Grade.clear, Source.review, due: true)]);
      expect(reviewRight.checks, 1, reason: 'the control: a due review checks');

      // A due lesson miss inside the window is no failed check: the item stays Waiting.
      final lessonMiss = replay(
          [...learnt, att(inWindow, Grade.wrong, Source.lesson, due: true)]);
      expect(lessonMiss.status, MasteryStatus.waiting);
      expect(lessonMiss.leftLearningOn, left);

      // Mastered: a due lesson miss keeps the checks, and a lesson answer is no kept review.
      var day = left;
      final mastered = [...learnt];
      for (final w in kCheckWindows) {
        day += w.min;
        mastered.add(att(day, Grade.clear, Source.review, due: true));
      }
      final m = replay(mastered);
      expect(m.status, MasteryStatus.mastered);
      final afterMiss = replay(
          [...mastered, att(day + 3, Grade.wrong, Source.lesson, due: true)]);
      expect(afterMiss.status, MasteryStatus.mastered);
      expect(afterMiss.checks, m.checks);
      expect(afterMiss.keptReviews, m.keptReviews);
      expect(afterMiss.keptClear, m.keptClear);
    });

    test('the schedule: a lesson answer moves it, a repeat never does', () {
      const scheduler = FsrsScheduler();
      final first = att(0, Grade.clear, Source.lesson);
      final s1 = srsAfter(scheduler, null, first, const {});
      expect(s1, isNotNull, reason: 'a first-run answer schedules the item');
      final review = srsAfter(scheduler, null,
          att(0, Grade.clear, Source.review, due: true), const {});
      expect(s1!.dueDay, review!.dueDay);

      for (final g in [Grade.clear, Grade.wrong]) {
        expect(
            srsAfter(scheduler, null, att(1, g, Source.lessonRepeat), const {}),
            isNull);
        expect(
            srsAfter(scheduler, s1, att(1, g, Source.lessonRepeat), const {}),
            s1);
      }
    });

    // Operator ruling 2026-12-17 (phase 1 Checkpoint, Task 18): on an item past Learning, a
    // lesson answer follows the early-practice rule, so a lesson never spends the surprise
    // check's schedule. Only a wrong moves the due day.
    test('past Learning, only a wrong lesson answer moves the schedule', () {
      const scheduler = FsrsScheduler();
      final learnt = learnInLessons();
      SrsState? state;
      for (final a in learnt) {
        state = srsAfter(scheduler, state, a, const {});
      }
      final waitingSrs = state!;
      final due = waitingSrs.dueDay;

      // Waiting or Mastered: a right lesson answer on the due day leaves the schedule alone.
      for (final g in [Grade.clear, Grade.hinted]) {
        expect(
            srsAfter(scheduler, waitingSrs,
                att(due, g, Source.lesson, due: true), const {},
                pastLearning: true),
            waitingSrs);
      }
      // A wrong one is a real Again, and the item is due the next day.
      final missed = srsAfter(scheduler, waitingSrs,
          att(due, Grade.wrong, Source.lesson, due: true), const {},
          pastLearning: true)!;
      expect(missed.dueDay, due + 1);
      expect(
          missed,
          srsAfter(scheduler, waitingSrs, att(due, Grade.wrong, Source.early),
              const {}),
          reason: 'the same rule as an early wrong');

      // New or Learning: a lesson answer schedules as a review does.
      final asLesson = srsAfter(scheduler, waitingSrs,
          att(due, Grade.clear, Source.lesson, due: true), const {})!;
      final asReview = srsAfter(scheduler, waitingSrs,
          att(due, Grade.clear, Source.review, due: true), const {})!;
      expect(asLesson, asReview);
      expect(asLesson, isNot(waitingSrs));
    });

    // A cached old-rule Shaky state folds as Mastered (masteryAfter), so it is past Learning
    // too. The oracle is a hand table over every status, not the code under test.
    test('isPastLearning reads every status as the fold does', () {
      bool expected(MasteryStatus s) => switch (s) {
            MasteryStatus.neu => false,
            MasteryStatus.learning => false,
            MasteryStatus.waiting => true,
            MasteryStatus.mastered => true,
            MasteryStatus.shaky => true,
          };
      expect(isPastLearning(null), isFalse);
      for (final s in MasteryStatus.values) {
        expect(isPastLearning(MasteryState(itemId: word.id, status: s)),
            expected(s),
            reason: '$s');
      }
    });

    test('the replay reads the state before each answer', () {
      const scheduler = FsrsScheduler();
      ItemDefLike? lookup(String id) => id == word.id ? word : null;
      final learnt = learnInLessons();
      final base = replayLog(StudyLog(attempts: learnt), lookup, scheduler);
      expect(base.mastery[word.id]!.status, MasteryStatus.waiting);
      final waitingSrs = base.srs[word.id]!;
      final due = waitingSrs.dueDay;

      // A right lesson answer on the due Waiting item: the due day stays.
      final right = replayLog(
          StudyLog(attempts: [
            ...learnt,
            att(due, Grade.clear, Source.lesson, due: true),
          ]),
          lookup,
          scheduler);
      expect(right.srs[word.id], waitingSrs);
      expect(right.mastery[word.id]!.checks, 0);

      // A wrong one moves the due day to the next day.
      final wrong = replayLog(
          StudyLog(attempts: [
            ...learnt,
            att(due, Grade.wrong, Source.lesson, due: true),
          ]),
          lookup,
          scheduler);
      expect(wrong.srs[word.id]!.dueDay, due + 1);

      // The answer that ends Learning still schedules: the state before it is Learning.
      final partial = replayLog(
          StudyLog(attempts: learnt.sublist(0, learnt.length - 1)),
          lookup,
          scheduler);
      expect(partial.mastery[word.id]!.status, MasteryStatus.learning);
      expect(waitingSrs, isNot(partial.srs[word.id]),
          reason: 'a Learning item still schedules');

      // A Mastered item keeps its due day on a right lesson answer too.
      var day = base.mastery[word.id]!.leftLearningOn!;
      final mastered = [...learnt];
      for (final w in kCheckWindows) {
        day += w.min;
        mastered.add(att(day, Grade.clear, Source.review, due: true));
      }
      final m = replayLog(StudyLog(attempts: mastered), lookup, scheduler);
      expect(m.mastery[word.id]!.status, MasteryStatus.mastered);
      final mRight = replayLog(
          StudyLog(attempts: [
            ...mastered,
            att(m.srs[word.id]!.dueDay, Grade.clear, Source.lesson, due: true),
          ]),
          lookup,
          scheduler);
      expect(mRight.srs[word.id], m.srs[word.id]);
    });

    test('the store keeps a due Waiting item\'s day on a right lesson answer',
        () async {
      const scheduler = FsrsScheduler();
      for (final entry in stores.entries) {
        for (final g in [Grade.clear, Grade.wrong]) {
          final store = await entry.value();
          try {
            for (final a in learnInLessons()) {
              await store.recordAnswer(a, item: word, scheduler: scheduler);
            }
            expect(
                (await store.mastery(word.id))!.status, MasteryStatus.waiting,
                reason: entry.key);
            final before = (await store.srs(word.id))!;
            final out = await store.recordAnswer(
                att(before.dueDay, g, Source.lesson, due: true),
                item: word,
                scheduler: scheduler);
            if (g == Grade.clear) {
              expect(out.srs, before, reason: entry.key);
            } else {
              expect(out.srs!.dueDay, before.dueDay + 1, reason: entry.key);
            }
            expect(await store.srs(word.id), out.srs, reason: entry.key);
            // The live writer and the replay agree.
            final rebuilt = await store.rebuild(
                (id) => id == word.id ? word : null, scheduler);
            expect(rebuilt.srs[word.id], out.srs, reason: entry.key);
          } finally {
            await store.close();
          }
        }
      }
    });

    test(
        'the store writes a repeat and leaves schedule and mastery as they were',
        () async {
      final catalog = ItemCatalog.fromDocs(
          _read('test/fixtures/course/jp_grammar.json'),
          _read('test/fixtures/course/jp_lessons.json'));
      final item = catalog.ofKind(ItemKind.word).first;
      final p = item.scoredProbes.first;
      Attempt answer(int day, Source source) => Attempt(
            itemId: item.id,
            probeId: p.id,
            template: p.template,
            production: p.production,
            selfGraded: p.selfGraded,
            atUtc: at(day),
            localDay: day,
            grade: Grade.clear,
            rating: fsrsRatingFor(Grade.clear),
            wasDue: false,
            source: source,
            sessionId: 's$day',
          );
      const scheduler = FsrsScheduler();
      for (final entry in stores.entries) {
        final store = await entry.value();
        try {
          await store.recordAnswer(answer(1, Source.lesson),
              item: item, scheduler: scheduler);
          final srs = await store.srs(item.id);
          final mastery = await store.mastery(item.id);
          expect(srs, isNotNull, reason: entry.key);
          expect(mastery?.status, MasteryStatus.learning, reason: entry.key);
          await store.recordAnswer(answer(2, Source.lessonRepeat),
              item: item, scheduler: scheduler);
          expect(await store.srs(item.id), srs, reason: entry.key);
          expect(await store.mastery(item.id), mastery, reason: entry.key);
          expect((await store.attempts()).map((a) => a.source),
              [Source.lesson, Source.lessonRepeat],
              reason: 'the repeat is logged, so it syncs (${entry.key})');
        } finally {
          await store.close();
        }
      }
    });
  });

  group('the lesson_done event (PIN-4)', () {
    test('is a kind this build knows, and round-trips its map form', () {
      expect(JpEventKind.fromWire('lesson_done'), JpEventKind.lessonDone);
      expect(JpEventKind.known, contains(JpEventKind.lessonDone));
      expect(JpEventKind.lessonDone.replayed, isFalse);
      final e = remoteDone('sheet-3.lesson-2', at(1));
      expect(e.wire, 'lesson_done');
      expect(e.subject, isNull, reason: 'a lesson done replaces nothing');
      final back = JpEvent.fromFirestore(
          json.decode(json.encode(e.toFirestore())) as Map<String, dynamic>);
      expect(back.kind, JpEventKind.lessonDone);
      expect(back.sameContent(e), isTrue);
    });

    test('the lessons done are every lesson named by a readable event', () {
      final events = [
        remoteDone('a.1', at(1)),
        remoteDone('a.1', at(2)),
        remoteDone('b.4', at(3)),
        JpEvent(
            eventId: newEventId(),
            atUtc: at(4),
            kind: JpEventKind.lessonDone,
            body: {'lessonId': 7}),
        JpEvent(
            eventId: newEventId(),
            atUtc: at(5),
            kind: JpEventKind.lastLesson,
            body: {'lessonId': 'c.9'}),
      ];
      expect(resolveLessonsDone(events), {'a.1', 'b.4'});
      expect(resolveLessonsDone(events.reversed), {'a.1', 'b.4'});
      expect(resolveLessonsDone(const []), isEmpty);
    });

    for (final entry in stores.entries) {
      test('the ${entry.key} store keeps it, syncs it and exports it',
          () async {
        final store = await entry.value();
        try {
          expect(await store.lessonsDone(), isEmpty);
          now = at(1);
          final mine =
              await store.markLessonDone('a.1', atUtc: clock().toUtc());
          expect(mine.kind, JpEventKind.lessonDone);
          expect(mine.body, {'lessonId': 'a.1'});
          expect(await store.lessonsDone(), {'a.1'});

          // Sync: unpushed until marked, and a remote one lands once, pushed.
          expect((await store.unpushedEvents()).map((e) => e.eventId),
              [mine.eventId]);
          await store.markPushed([mine.eventId]);
          final theirs = remoteDone('b.4', at(2));
          expect(await store.appendRemoteEvents([theirs, theirs]), [theirs]);
          expect(await store.appendRemoteEvents([theirs]), isEmpty);
          expect(await store.unpushedEvents(), isEmpty);
          expect(await store.lessonsDone(), {'a.1', 'b.4'});
          expect(contentOf(await store.eventsOfKind(JpEventKind.lessonDone)),
              contentOf([mine, theirs]));

          // Export and import into every store keep both events field for field.
          final text = await exportStudy(store, exportedAt: at(10));
          expect(
              const LineSplitter()
                  .convert(text)
                  .where((l) => l.contains('"type":"lesson_done"'))
                  .length,
              2);
          final log = decodeStudyExport(text);
          expect(
              contentOf(
                  log.events.where((e) => e.kind == JpEventKind.lessonDone)),
              contentOf([mine, theirs]));
          for (final open in stores.values) {
            final other = await open();
            try {
              await importStudy(other, text,
                  lookup: (_) => null, scheduler: const FsrsScheduler());
              expect(await other.lessonsDone(), {'a.1', 'b.4'});
              expect(
                  contentOf(await other.eventsOfKind(JpEventKind.lessonDone)),
                  contentOf([mine, theirs]));
              expect(await exportStudy(other, exportedAt: at(10)), text);
            } finally {
              await other.close();
            }
          }
        } finally {
          await store.close();
        }
      });
    }

    test('the web store keeps it across a reload', () async {
      final storage = MemoryJpWebStorage();
      var store = await JpStoreWeb.open(storage: storage, clock: clock);
      final e = await store.markLessonDone('a.1', atUtc: at(1));
      await store.close();
      store = await JpStoreWeb.open(storage: storage, clock: clock);
      try {
        expect(await store.lessonsDone(), {'a.1'});
        expect(contentOf(await store.eventsOfKind(JpEventKind.lessonDone)),
            contentOf([e]));
      } finally {
        await store.close();
      }
    });
  });
}
