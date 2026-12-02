// The 120-day simulator (Task 16, End state 8, PIN-5, PIN-6, PIN-7). A synthetic learner
// (test/support/synthetic_learner.dart: 85% clear while retrievable, otherwise the chance
// tracks retrievability, the rest 45% hinted and 55% wrong) answers the shipped catalog's items
// through their real probes and templates for 120 days, through `buildPlan`, the FSRS scheduler
// and the mastery rule, with a memory store and an injected clock. Each card is the session's
// own pick (`nextProbe`, D19), and the rule needs a clear in every mode the item has a card for
// (plan 2026-11-06, Task 7, PIN-7). Since Task 9 a particle asks three sentences and needs
// clears on two, the pick moves off a sentence cleared on 2 days (D11), and a re-ask after a
// wrong rotates (plan 2026-11-06, ASK-5). Re-measured on 2026-11-07 at the phase 6 base: run
// A mastered 397 items by day 120 (first on day 41, 27 conjugation ideas), run C 709 (first
// on day 37, every kind). At the phase 5 base, before Task 9, run C was 687 and run A had 24
// conjugation ideas; the mode clause alone moved neither run, because the pick asks a missing
// mode before the clears run out. Under the phase 5 rule, the old rotation by answer count gave
// run A 352 and 5 conjugation ideas: its first four cards on an idea are all typed, so the
// run A conjugation floor (`kScratchConjugationFloor`) guards the pick. Four runs:
// from scratch (A), with a 10-day break on days 50 to 59 (B), seeded per `seedFromLessons` (C),
// and with the stretch taken whenever the end card offers it (D). The test prints each run's summary and a
// 10-day table, so the simulator numbers in the plan's Context can be re-measured here. The
// last test holds the plan's two `wasDue` stamps the harness and the session copy (ASK-6).
// Since the Learning and Mastery fold (plan 2026-11-30, Task 3) the Mastered numbers above
// are history: the runs now pin the fold's floors (19 days from Learning to Mastered) and
// what leaves Learning, until the daily lesson's simulation replaces this file (Task 6).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';

import 'support/synthetic_learner.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(_read('assets/lessons/jp_grammar.json'),
    _read('assets/lessons/jp_lessons.json'));

/// The days of run B's break.
final Set<int> breakDays = {for (var d = 50; d < 60; d++) d};

/// The fewest conjugation ideas run A must move past Learning by day 120 under the Learning
/// and Mastery fold (plan 2026-11-30, Task 3): measured 2 on 2026-12-01 with this plan
/// builder. The old rule's floor (12 Mastered) measured the 4-clears rule.
const int kScratchConjugationFloor = 2;

void main() {
  late SimRun scratch, withBreak, seeded, stretch;

  setUpAll(() async {
    scratch =
        await simulate(const SimConfig(label: 'A, from scratch'), catalog);
    withBreak = await simulate(
        SimConfig(label: 'B, a break on days 50 to 59', breakDays: breakDays),
        catalog);
    seeded = await simulate(
        const SimConfig(label: 'C, seeded', seeded: true), catalog);
    stretch = await simulate(
        const SimConfig(label: 'D, the stretch taken', takeStretch: true),
        catalog);
    for (final run in [scratch, withBreak, seeded, stretch]) {
      // The run summaries are the test's output: the plan's Context numbers come from here.
      // ignore: avoid_print
      print('\n${run.table()}${run.summary()}');
    }
  });

  List<SimRun> all() => [scratch, withBreak, seeded, stretch];

  test('every run answers under the 15-minute target on average (PIN-5)', () {
    for (final run in all()) {
      expect(run.meanSeconds, lessThan(kTargetSeconds), reason: run.summary());
    }
  });

  test(
      'no session passes the 20-minute ceiling and no plan fills past the '
      'ceiling less the repair slot (PIN-5)', () {
    for (final run in all()) {
      // Holds by the harness hard stop: `ask` refuses any answer that would pass the ceiling
      // (session behavior, PIN-5). The planner check is `peakPlannedSeconds` below.
      expect(run.peakSeconds, lessThanOrEqualTo(kCeilingSeconds),
          reason: run.summary());
      expect(run.peakPlannedSeconds,
          lessThanOrEqualTo(kCeilingSeconds - kRepairSlotSeconds),
          reason: run.summary());
    }
  });

  test('from scratch, no session leaves a due item behind', () {
    for (final day in scratch.days) {
      expect(day.backlogAfter, 0,
          reason: 'day ${day.day}: ${scratch.summary()}');
    }
  });

  test(
      'from scratch, items leave Learning, and none reaches Mastered sooner than '
      '19 days after it left (plan 2026-11-30, Task 3)', () {
    // The old rule's floors (a first Mastered before day 70, 200 by day 120) measured the
    // 4-clears rule. Under the Learning and Mastery fold with this plan builder, run A had
    // 74 items leave Learning and 11 Mastered on 2026-12-01; the daily lesson (plan
    // 2026-11-30, Task 6) replaces this simulation and its throughput floors.
    expect(scratch.leftLearningOn, isNotEmpty, reason: scratch.summary());
    expect(scratch.firstMasteredDay, isNotNull, reason: scratch.summary());
    for (final run in all()) {
      for (final e in run.masteredAfter.entries) {
        expect(e.value, greaterThanOrEqualTo(19),
            reason: '${e.key}: ${run.summary()}');
      }
    }
  });

  test(
      'from scratch, the session pick moves at least $kScratchConjugationFloor '
      'conjugation ideas past Learning by day 120 (D19)', () {
    // A conjugation idea leaves Learning only with 3 write ticks and 3 say ticks, so the
    // pick must ask its missing format, not only the typed card (`nextProbe`).
    expect(scratch.leftLearningByKind[ItemKind.conjugation],
        greaterThanOrEqualTo(kScratchConjugationFloor),
        reason: scratch.summary());
  });

  test('the seeded run clears its backlog before day 45 (PIN-8)', () {
    expect(seeded.peakBacklog, greaterThan(0),
        reason: 'the seed should start with more due than one session holds');
    expect(seeded.lastBacklogDay, isNotNull, reason: seeded.summary());
    expect(seeded.lastBacklogDay!, lessThan(45), reason: seeded.summary());
  });

  test(
      'the seeded run masters nothing before real answers earn it, and seeding '
      'moves more items past Learning than a start from scratch (PIN-7)', () {
    // A seed earns no tick, so Mastered needs real answers: a tick, then 3 right checks,
    // the earliest 19 days after Learning ends (plan 2026-11-30, Task 3).
    expect(seeded.firstMasteredDay, isNotNull, reason: seeded.summary());
    expect(seeded.firstMasteredDay!, greaterThanOrEqualTo(19),
        reason: seeded.summary());
    expect(seeded.leftLearningOn.length,
        greaterThan(scratch.leftLearningOn.length),
        reason: seeded.summary());
  });

  test(
      'the stretch is never offered with repairs or due items left, and is '
      'taken when offered in run D (PIN-6)', () {
    for (final run in all()) {
      for (final day in run.days) {
        expect(day.stretchWithWorkLeft, isFalse,
            reason: 'run ${run.config.label}, day ${day.day}');
        if (day.stretchOffered) {
          // These two restate how the harness builds `stretchOffered` (the plan offered it,
          // every entry was answered, the ceiling left room). The real check is
          // `stretchWithWorkLeft` above, which reads the store on its own.
          expect(day.planStretchOffer, isTrue);
          expect(day.hitCeiling, isFalse);
        }
      }
    }
    // The checks above are not vacuous: the plan offered the stretch, and run D took it.
    expect(stretch.stretchOfferedDays, greaterThan(0));
    expect(stretch.stretchTaken, greaterThan(0));
    expect(scratch.stretchTaken, 0);
    // The stretch adds items without breaking the budget, and masters more by day 120.
    expect(stretch.masteredEnd, greaterThan(scratch.masteredEnd));
  });

  test(
      'the break pauses New on the return and the backlog clears after it (PIN-9)',
      () {
    final back = withBreak.days[breakDays.reduce((a, b) => a > b ? a : b) + 1];
    expect(back.returnMode, isTrue);
    expect(back.newItems, 0);
    expect(back.newSkip, NewSkip.daysMissed);
    // The break leaves a backlog, gone within two weeks of the return.
    expect(withBreak.peakBacklog, greaterThan(0));
    // `lastBacklogDay` reads active days only, so a null (no backlog left after the return)
    // is the outcome this test wants, not a failure.
    expect((withBreak.lastBacklogDay ?? 0), lessThan(back.day + 14),
        reason: withBreak.summary());
  });

  test(
      'the plan stamps a New and a stretch entry as due and a re-ask as not due, '
      'the flag the harness and the session copy (ASK-6)', () async {
    // The expected values are the header pins of synthetic_learner.dart, written by hand.
    final p = await buildPlan(
        day: 300,
        store: JpStoreMemory(),
        catalog: catalog,
        clock: FixedClock(dayStart(300).add(const Duration(hours: 6))));
    final fresh = p.section(PlanSection.newItems);
    expect(fresh, isNotEmpty);
    expect(fresh.every((e) => e.wasDue && e.source == Source.review), isTrue);
    expect(p.stretchEntries, isNotEmpty);
    expect(p.stretchEntries.every((e) => e.wasDue), isTrue);
    // The re-ask pin: a re-ask is not due, whichever entry the wrong came from.
    for (var i = 0; i < p.entries.length; i++) {
      final after = p.afterWrong(i);
      final reask = after.entries.firstWhere((e) => e.reask);
      expect(reask.itemId, p.entries[i].itemId);
      expect(reask.wasDue, isFalse, reason: 'entry $i');
    }
  });
}
