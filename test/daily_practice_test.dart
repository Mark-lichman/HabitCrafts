// The daily practice builder (plan 2026-11-30, Task 6, End states 5 and 6). Every case builds a day's
// practice from a memory store, the test course catalog and an injected clock, and states one rule:
// 10 items, fewer only when the pools run short; at most 2 New; the order New, Practice, Keep;
// at most 3 surprise checks; Keep first when space is short; 2 places for studied words no
// goal uses, latest lesson first; New from the goal's open small goals, nearest due date first,
// with a teach card for an item not on a sheet; with no goal, studied lessons; with no goal and
// nothing studied, the first lessons of the course, each taught (#322); a break of
// 2 or more days pauses New; New pauses past the target and at the day's cap (8, or 12 after a
// finished day); extra practice has no check, asks only the formats not earned today, and its
// new items count toward the cap; a studied toggle moves a goal item between New and Practice.
// The last group keeps the old plan builder's cases that still hold: the requeue of an unscored
// entry or a re-ask, a re-ask that starts unrequeued, the intake order with no goal, the record
// round-trip, a build that writes nothing, and an answer with a later build's value that spends
// no new place.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/check_scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show SeedLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

import 'jp_screen_harness.dart' show ReportCapture, kReportCaughtLibrary;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));
const scheduler = FsrsScheduler();

const int today = 400;

/// 10:00 local on [day].
FixedClock clockOn(int day) =>
    FixedClock(dayStart(day).add(const Duration(hours: 6)));

/// The word lessons, in order.
final List<int> wordLessons = {
  for (final w in catalog.ofKind(ItemKind.word))
    if (w.lesson != null) w.lesson!
}.toList()
  ..sort();

List<ItemDef> wordsOf(int lesson) => [
      for (final w in catalog.ofKind(ItemKind.word))
        if (w.lesson == lesson && w.scoredProbes.isNotEmpty) w
    ];

/// Every word of [lesson], scored or not: the intake order places them all.
List<ItemDef> allWordsOf(int lesson) => [
      for (final w in catalog.ofKind(ItemKind.word))
        if (w.lesson == lesson) w
    ];

/// The lesson whose words the tests mark studied, and the one they leave unstudied.
final int studiedLesson = wordLessons[4];
final int laterStudiedLesson = wordLessons[6];
final int unstudiedLesson = wordLessons[10];

/// Words of [lesson] no studied lesson meets (a homograph-free pick for goal tests).
Future<List<ItemDef>> unmetWordsOf(JpStore store, int lesson) async {
  final met = metItems(catalog.items, await studiedLessons(store));
  return [
    for (final w in wordsOf(lesson))
      if (!met.contains(w.id)) w
  ];
}

Future<void> study(JpStore store, Set<int> words,
        {Set<int> grammar = const {}}) =>
    recordStudiedSet(
        store, SeedLessons(wordLessons: words, grammarLessons: grammar),
        atUtc: DateTime.utc(2026, 1, 1));

Future<void> learning(JpStore store, ItemDef item) => store
    .putMastery(MasteryState(itemId: item.id, status: MasteryStatus.learning));

/// A waiting item whose first check is overdue on [today].
Future<void> waitingOverdue(JpStore store, ItemDef item) =>
    store.putMastery(MasteryState(
      itemId: item.id,
      status: MasteryStatus.waiting,
      leftLearningOn: today - 10,
      checkFrom: today - 10,
    ));

/// A Mastered item with all its checks, its FSRS day on [dueDay].
Future<void> resurfacing(JpStore store, ItemDef item, int dueDay) async {
  await store.putMastery(MasteryState(
    itemId: item.id,
    status: MasteryStatus.mastered,
    leftLearningOn: today - 60,
    checks: kChecksToMaster,
    checkFrom: today - 30,
    masteredOn: today - 30,
  ));
  await store.putSrs(
      item.id,
      SrsState(
          stability: 30,
          difficulty: 5,
          lastReviewDay: dueDay - 30,
          dueDay: dueDay,
          interval: 30));
}

var _tick = 0;

/// A right answer on [item] on [day] in [probe] (its first scored probe by default), written
/// through the store so its mastery state moves.
Future<void> answer(JpStore store, ItemDef item, int day,
    {ProbeDef? probe, Grade grade = Grade.clear}) async {
  final p = probe ?? item.scoredProbes.first;
  await store.recordAnswer(
      Attempt(
        itemId: item.id,
        probeId: p.id,
        template: p.template,
        production: p.production,
        selfGraded: p.selfGraded,
        atUtc: dayStart(day).add(Duration(hours: 2, seconds: _tick++)).toUtc(),
        localDay: day,
        grade: grade,
        rating: fsrsRatingFor(grade),
        wasDue: true,
        source: Source.review,
        sessionId: 's$day',
      ),
      item: item,
      scheduler: scheduler);
}

Future<DayPlan> lesson(JpStore store,
        {int day = today,
        int daysMissed = 0,
        PlanBudget budget = PlanBudget.standard,
        GoalSnapshot goals = GoalSnapshot.empty,
        bool extra = false}) =>
    buildPlan(
      day: day,
      budget: budget,
      daysMissed: daysMissed,
      store: store,
      catalog: catalog,
      goals: goals,
      extra: extra,
      clock: clockOn(day),
      scheduler: scheduler,
    );

BigGoal bigGoal({GoalStatus status = GoalStatus.active}) => BigGoal(
      id: 'coffee',
      why: 'To talk with a friend.',
      endState: 'A coffee with little English.',
      startDay: today - 10,
      dueDay: today + 200,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'I feel tired', action: 'do the lesson first'),
      status: status,
    );

SmallGoal smallGoal(String id, List<ItemDef> items,
        {required int endDay, int? doneDay}) =>
    SmallGoal(
      doneDay: doneDay,
      id: id,
      bigGoalId: 'coffee',
      canDo: 'I can say a few things.',
      itemIds: [for (final i in items) i.id],
      startDay: today - 10,
      endDay: endDay,
      milestoneDay: endDay - 2,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

/// Whether [p]'s parts run New, then Practice, then Keep.
void expectPartOrder(DayPlan p) {
  final order = [for (final e in p.entries) e.section.index];
  final sorted = [...order]..sort();
  expect(order, sorted, reason: '${p.entries}');
}

void main() {
  test('the practice numbers: 10 items, 2 new, 8 or 12 a day, 3 checks', () {
    expect(kLessonSize, 10);
    expect(kNewPerLesson, 2);
    expect(kNewPerDay, 8);
    expect(kNewPerDayFinished, 12);
    expect(kTeachPerDay, 2);
    expect(kStudiedWordPlaces, 2);
    expect(kChecksPerDay, 3);
    expect(kTargetSeconds, 15 * 60);
    expect(kReturnModeDaysMissed, 2);
    expect(PlanSection.values,
        [PlanSection.newItems, PlanSection.practice, PlanSection.keep]);
  });

  test('the day and the build time come from the injected clock', () async {
    final clock = clockOn(today);
    final p =
        await buildPlan(store: JpStoreMemory(), catalog: catalog, clock: clock);
    expect(p.day, today);
    expect(p.builtAtUtc, clock.now().toUtc());
  });

  group('with no goal and nothing studied, the first lessons (#322)', () {
    final askableWords = [
      for (final w in catalog.ofKind(ItemKind.word))
        if (w.lesson != null && w.scoredProbes.isNotEmpty) w
    ];
    final askableGrammar = [
      for (final i in catalog.items)
        if (i.kind != ItemKind.word &&
            i.lesson != null &&
            !i.isFoundation &&
            i.scoredProbes.isNotEmpty)
          i
    ];
    int lowest(List<ItemDef> items) =>
        items.map((i) => i.lesson!).reduce((a, b) => a < b ? a : b);

    test(
        'empty history: New teaches a word and a grammar point from the lowest '
        'lessons, within the caps', () async {
      final p = await lesson(JpStoreMemory());
      final fresh = p.section(PlanSection.newItems);
      expect(fresh, hasLength(kNewPerLesson));
      expect(fresh.length, lessThanOrEqualTo(kTeachPerDay));
      expect(fresh.every((e) => e.teach && e.fresh), isTrue,
          reason:
              'none is on a studied lesson, so each opens with a teach card');
      expect(
          fresh.every((e) => e.formats.contains(AttemptFormat.pick)), isTrue);
      expect(p.newSkip, NewSkip.none);
      // Mixed kinds: a word first, then a grammar point, not all words.
      expect(fresh.first.kind, ItemKind.word);
      expect(fresh.last.kind, isNot(ItemKind.word));
      expect(fresh.first.lesson, lowest(askableWords));
      expect(fresh.last.lesson, lowest(askableGrammar));
      // Nothing in Learning and nothing studied: no Practice and no Keep.
      expect(p.entries, hasLength(fresh.length));
      expectPartOrder(p);
    });

    test(
        'the intake runs each kind in lesson order, a word then a grammar point in '
        'turn, and leaves out the foundation items', () {
      final order = firstLessonsIntake(catalog, const {}, 40);
      expect(order, hasLength(40));
      for (var i = 0; i < order.length; i++) {
        expect(order[i].kind == ItemKind.word, i.isEven, reason: '$i');
      }
      expect(order.any((i) => i.isFoundation || i.lesson == null), isFalse);
      for (final ofKind in [
        order.where((i) => i.kind == ItemKind.word).toList(),
        order.where((i) => i.kind != ItemKind.word).toList(),
      ]) {
        final lessons = [for (final i in ofKind) i.lesson!];
        expect(lessons, [...lessons]..sort());
      }
      // A left-out item is skipped and the next one takes its place.
      final skipped = firstLessonsIntake(catalog, {order.first.id}, 1);
      expect(skipped.single.id, isNot(order.first.id));
    });

    test('the next day brings the next items: what was taught is not new',
        () async {
      final store = JpStoreMemory();
      final first = await lesson(store, day: today - 1);
      for (final e in first.section(PlanSection.newItems)) {
        await answer(store, catalog.byId(e.itemId)!, today - 1);
      }
      final p = await lesson(store);
      final fresh = p.section(PlanSection.newItems);
      expect(fresh, hasLength(kNewPerLesson));
      expect(fresh.every((e) => e.teach), isTrue);
      final taught = {for (final e in first.entries) e.itemId};
      expect(fresh.any((e) => taught.contains(e.itemId)), isFalse);
      // Yesterday's items are in Learning now, so Practice takes them.
      expect({for (final e in p.section(PlanSection.practice)) e.itemId},
          containsAll(taught));
    });

    test(
        'the teach cap holds: after 2 taught items today, extra practice teaches '
        'none', () async {
      final store = JpStoreMemory();
      final p = await lesson(store);
      for (final e in p.section(PlanSection.newItems)) {
        await answer(store, catalog.byId(e.itemId)!, today);
      }
      final extra = await lesson(store, extra: true);
      expect(extra.extra, isTrue);
      expect(extra.entries.any((e) => e.teach), isFalse);
      expect(extra.section(PlanSection.newItems), isEmpty);
      expect(extra.section(PlanSection.keep), isEmpty);
    });

    test('extra practice on an empty history teaches the first lessons too',
        () async {
      final extra = await lesson(JpStoreMemory(), extra: true);
      final fresh = extra.section(PlanSection.newItems);
      expect(fresh, hasLength(kNewPerLesson));
      expect(fresh.every((e) => e.teach), isTrue);
      expect({for (final e in fresh) e.kind == ItemKind.word}, {true, false});
    });

    test('a break of 2 or more days still pauses New', () async {
      final p =
          await lesson(JpStoreMemory(), daysMissed: kReturnModeDaysMissed);
      expect(p.newSkip, NewSkip.daysMissed);
      expect(p.entries, isEmpty);
    });

    test('a spent day cap still pauses New', () async {
      final store = JpStoreMemory();
      // 8 items first answered today, the day's cap.
      for (final w in askableWords.skip(20).take(kNewPerDay)) {
        await answer(store, w, today);
      }
      final p = await lesson(store);
      expect(p.newSkip, NewSkip.capReached);
      expect(p.section(PlanSection.newItems), isEmpty);
    });

    test('a studied lesson switches back to the studied rule', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final met = metItems(catalog.items, await studiedLessons(store));
      final p = await lesson(store);
      final fresh = p.section(PlanSection.newItems);
      expect(fresh, isNotEmpty);
      expect(fresh.every((e) => met.contains(e.itemId) && !e.teach), isTrue);
    });

    test('a goal that supplies items switches back to the goal rule', () async {
      final store = JpStoreMemory();
      final goalWords = wordsOf(unstudiedLesson).take(3).toList();
      final goals = GoalSnapshot(
          bigGoals: [bigGoal()],
          smallGoals: [smallGoal('a', goalWords, endDay: today + 20)]);
      final p = await lesson(store, goals: goals);
      final ids = {for (final w in goalWords) w.id};
      final fresh = p.section(PlanSection.newItems);
      expect(fresh, isNotEmpty);
      expect(fresh.every((e) => ids.contains(e.itemId)), isTrue);
    });
  });

  group('with no goals and a lesson studied, studied lessons only (D14)', () {
    test(
        'New and Practice draw from studied lessons only: 10 items, 2 new, no '
        'teach card', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final met = metItems(catalog.items, await studiedLessons(store));
      // A learning word off the sheets stays out while studied items fill the practice.
      for (final w in wordsOf(studiedLesson).take(9)) {
        await learning(store, w);
      }
      final p = await lesson(store);
      expect(p.entries, hasLength(kLessonSize));
      expect(p.section(PlanSection.newItems), hasLength(kNewPerLesson));
      expect(p.entries.every((e) => met.contains(e.itemId)), isTrue);
      expect(p.entries.any((e) => e.teach), isFalse);
      expect(p.section(PlanSection.keep), isEmpty);
      expectPartOrder(p);
      // Practice takes the items in Learning before untouched ones.
      final practice = p.section(PlanSection.practice);
      expect(practice, hasLength(8));
      expect(practice.every((e) => !e.fresh), isTrue);
    });

    test('fewer than 10 only when the pools run short: the cap of new items',
        () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final p = await lesson(store);
      // Nothing in Learning: every item is new to Learning, so the day's cap of 8 is the pool.
      expect(p.entries, hasLength(kNewPerDay));
      expect(p.entries.every((e) => e.fresh), isTrue);
    });
  });

  group('with a goal', () {
    test(
        'New draws from the open small goals, nearest due date first, with a teach '
        'card then a pick', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      final far = smallGoal('far', unmet.sublist(0, 3), endDay: today + 90);
      final near = smallGoal('near', unmet.sublist(3, 6), endDay: today + 30);
      final p = await lesson(store,
          goals: GoalSnapshot(bigGoals: [bigGoal()], smallGoals: [far, near]));
      final fresh = p.section(PlanSection.newItems);
      expect([for (final e in fresh) e.itemId],
          [for (final i in unmet.sublist(3, 5)) i.id]);
      expect(fresh.every((e) => e.teach && e.fresh), isTrue);
      for (final e in fresh) {
        final item = catalog.byId(e.itemId)!;
        if (item.formats.contains(AttemptFormat.pick)) {
          expect(e.formats, [AttemptFormat.pick]);
        }
        expect(e.costSeconds, 2 * kCostSeconds[item.kind]!,
            reason: 'a teach card and a pick');
      }
      expectPartOrder(p);
    });

    test('a paused or dropped big goal has no open small goal', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      final p = await lesson(store,
          goals: GoalSnapshot(bigGoals: [
            bigGoal(status: GoalStatus.paused)
          ], smallGoals: [
            smallGoal('g', unmet.take(3).toList(), endDay: today + 9)
          ]));
      expect(p.entries.where((e) => e.teach), isEmpty);
      final met = metItems(catalog.items, await studiedLessons(store));
      expect(p.entries.every((e) => met.contains(e.itemId)), isTrue);
    });

    test(
        'Practice draws goal items from sheets, then goal items a lesson taught, '
        'and keeps 2 places for studied words no goal uses, latest lesson first',
        () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson, laterStudiedLesson});
      final sheetWords = wordsOf(studiedLesson);
      final laterWords = wordsOf(laterStudiedLesson);
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      // Goal items: 4 on a sheet in Learning, 4 taught earlier (off the sheets, in Learning).
      final onSheet = sheetWords.take(4).toList();
      final taught = unmet.take(4).toList();
      for (final i in [...onSheet, ...taught]) {
        await learning(store, i);
      }
      // Studied words no goal uses, in Learning in both studied lessons.
      final freeEarly = sheetWords.skip(4).take(3).toList();
      final freeLate = laterWords.take(3).toList();
      for (final i in [...freeEarly, ...freeLate]) {
        await learning(store, i);
      }
      final goal = smallGoal('g', [...taught, ...onSheet], endDay: today + 20);
      final p = await lesson(store,
          goals: GoalSnapshot(bigGoals: [bigGoal()], smallGoals: [goal]));
      // Every goal item is touched, so New is empty and Practice holds all 10 places.
      expect(p.section(PlanSection.newItems), isEmpty);
      final practice = [
        for (final e in p.section(PlanSection.practice)) e.itemId
      ];
      expect(practice, hasLength(kLessonSize));
      expect(practice.sublist(0, 4), [for (final i in onSheet) i.id]);
      expect(practice.sublist(4, 8), [for (final i in taught) i.id]);
      // The 2 places: studied words no goal uses, the latest lesson first.
      expect(practice.sublist(8), [for (final i in freeLate.take(2)) i.id]);
    });

    test('when goal items run short, studied items fill the rest', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final sheetWords = wordsOf(studiedLesson);
      for (final i in sheetWords.take(9)) {
        await learning(store, i);
      }
      final goal = smallGoal('g', [sheetWords[0]], endDay: today + 20);
      final p = await lesson(store,
          goals: GoalSnapshot(bigGoals: [bigGoal()], smallGoals: [goal]));
      final practice = [
        for (final e in p.section(PlanSection.practice)) e.itemId
      ];
      expect(practice.first, sheetWords[0].id);
      expect(practice, hasLength(greaterThanOrEqualTo(9)));
      expect(practice.toSet(),
          containsAll([for (final i in sheetWords.take(9)) i.id]));
    });

    test(
        'an untouched studied word of a done small goal reaches Practice while '
        'another goal is open', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final word = wordsOf(studiedLesson).first;
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      final open =
          smallGoal('open', unmet.take(3).toList(), endDay: today + 30);
      final done =
          smallGoal('done', [word], endDay: today + 20, doneDay: today - 1);
      final goals =
          GoalSnapshot(bigGoals: [bigGoal()], smallGoals: [open, done]);
      expect(goals.goalItemIds(), isNot(contains(word.id)),
          reason: 'the done goal is closed');
      final p = await lesson(store, goals: goals);
      final practice = [
        for (final e in p.section(PlanSection.practice)) e.itemId
      ];
      expect(practice, contains(word.id), reason: '${p.entries}');
    });

    test(
        'unmarking a studied lesson turns its goal item new with a teach card, '
        'and marking it again returns it to Practice', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final word = wordsOf(studiedLesson).first;
      final goals = GoalSnapshot(bigGoals: [
        bigGoal()
      ], smallGoals: [
        smallGoal('g', [word], endDay: today + 20)
      ]);
      // The oracle is the entry's part and flag, read for the one goal item.
      Future<QueueEntry> entryOf() async {
        final p = await lesson(store, goals: goals);
        return p.entries.singleWhere((e) => e.itemId == word.id,
            orElse: () => fail('${word.id} not planned: ${p.entries}'));
      }

      final on = await entryOf();
      expect(on.section, PlanSection.practice);
      expect(on.teach, isFalse);
      await setStudied(store, StudiedKind.words, studiedLesson, false,
          atUtc: DateTime.utc(2026, 1, 2));
      final off = await entryOf();
      expect(off.section, PlanSection.newItems);
      expect(off.teach, isTrue);
      await setStudied(store, StudiedKind.words, studiedLesson, true,
          atUtc: DateTime.utc(2026, 1, 3));
      final again = await entryOf();
      expect(again.section, PlanSection.practice);
      expect(again.teach, isFalse);
      // The toggles wrote no answer and moved no state: only the plan changed.
      expect(await store.attempts(), isEmpty);
      expect(await store.allMastery(), isEmpty);
    });
  });

  group('Keep', () {
    test('at most 3 surprise checks, marked, each in its seeded format',
        () async {
      final store = JpStoreMemory();
      final items = wordsOf(studiedLesson).take(5).toList();
      for (final i in items) {
        await waitingOverdue(store, i);
      }
      final p = await lesson(store);
      final keep = p.section(PlanSection.keep);
      expect(keep, hasLength(kChecksPerDay));
      expect(keep.every((e) => e.check && e.wasDue), isTrue);
      for (final e in keep) {
        final state = await store.mastery(e.itemId);
        final next = nextCheck(state!, catalog.byId(e.itemId)!);
        expect(e.formats, [next!.format]);
      }
      // The other 2 checks move to the next day with room, never earlier.
      final days = checkDays(
          await store.allMastery(), {for (final i in items) i.id: i},
          fromDay: today);
      expect(days.values.where((d) => d == today), hasLength(kChecksPerDay));
      expect(days.values.where((d) => d == today + 1),
          hasLength(items.length - kChecksPerDay));
      expect({
        for (final e in keep) e.itemId
      }, {
        for (final e in days.entries)
          if (e.value == today) e.key
      });
    });

    test('a second build of a day that answered its 3 checks adds no fourth',
        () async {
      final store = JpStoreMemory();
      final items = wordsOf(studiedLesson).take(4).toList();
      // Each item leaves Learning through its own answers, 30 days back, so every first
      // check is overdue today and the log alone says which checks today answered.
      for (final i in items) {
        for (final f in i.formats) {
          final probe = i.scoredProbes.firstWhere((p) => p.format == f);
          for (var k = 0; k < kFormatCreditsNeeded[f]!; k++) {
            await answer(store, i, today - 30 + k, probe: probe);
          }
        }
        expect((await store.mastery(i.id))!.status, MasteryStatus.waiting);
      }
      final first = (await lesson(store)).section(PlanSection.keep);
      expect(first.where((e) => e.check), hasLength(kChecksPerDay));
      for (final e in first.where((e) => e.check)) {
        final item = catalog.byId(e.itemId)!;
        final probe =
            item.scoredProbes.firstWhere((p) => p.format == e.formats.single);
        await answer(store, item, today, probe: probe);
      }
      final again = await lesson(store);
      expect(again.entries.where((e) => e.check), isEmpty,
          reason: 'today already answered $kChecksPerDay checks');
      // The fourth check waits for tomorrow.
      final fourth =
          items.singleWhere((i) => !first.any((e) => e.itemId == i.id));
      final tomorrow = await lesson(store, day: today + 1);
      expect(tomorrow.entries.where((e) => e.check).map((e) => e.itemId),
          contains(fourth.id));
    });

    test('Keep comes first when space is short: New and Practice give way',
        () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final words = wordsOf(studiedLesson);
      for (final i in words.take(3)) {
        await waitingOverdue(store, i);
      }
      for (final i in words.skip(3).take(5)) {
        await learning(store, i);
      }
      final p = await lesson(store, budget: const PlanBudget(lessonSize: 3));
      expect(p.entries, hasLength(3));
      expect(p.entries.every((e) => e.section == PlanSection.keep), isTrue);
      // With room for 5, Keep keeps its 3 and Practice shrinks first.
      final five = await lesson(store, budget: const PlanBudget(lessonSize: 5));
      expect(five.section(PlanSection.keep), hasLength(3));
      expect(five.entries, hasLength(5));
      expectPartOrder(five);
    });

    test(
        'a Mastered item resurfaces about 1 day in 3, when FSRS says it is due',
        () async {
      final days = [for (var d = 0; d < 300; d++) d];
      final on = days.where(resurfaceDay).length;
      expect(on, inInclusiveRange(70, 130));
      final store = JpStoreMemory();
      final item = wordsOf(studiedLesson).first;
      await resurfacing(store, item, today);
      final dayOn =
          [for (var d = today; d < today + 30; d++) d].firstWhere(resurfaceDay);
      final dayOff = [for (var d = today; d < today + 30; d++) d]
          .firstWhere((d) => !resurfaceDay(d));
      final pOn = await lesson(store, day: dayOn);
      expect(
          [for (final e in pOn.section(PlanSection.keep)) e.itemId], [item.id]);
      expect(pOn.section(PlanSection.keep).single.check, isFalse);
      final pOff = await lesson(store, day: dayOff);
      expect(pOff.section(PlanSection.keep), isEmpty);
      // Not yet due by FSRS: no resurfacing even on a resurface day.
      final later = JpStoreMemory();
      await resurfacing(later, item, dayOn + 5);
      expect(
          (await lesson(later, day: dayOn)).section(PlanSection.keep), isEmpty);
    });

    test('Practice never holds a waiting or Mastered item', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final words = wordsOf(studiedLesson);
      await store.putMastery(MasteryState(
          itemId: words[0].id,
          status: MasteryStatus.waiting,
          leftLearningOn: today - 1,
          checkFrom: today - 1));
      await resurfacing(store, words[1], today + 40);
      final p = await lesson(store);
      final ids = {for (final e in p.entries) e.itemId};
      expect(ids.contains(words[0].id), isFalse);
      expect(ids.contains(words[1].id), isFalse);
    });
  });

  group('New pauses', () {
    test('after 2 or more missed days (the Welcome back plan)', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      for (final w in wordsOf(studiedLesson).take(5)) {
        await learning(store, w);
      }
      final back = await lesson(store, daysMissed: 2);
      expect(back.returnMode, isTrue);
      expect(back.newSkip, NewSkip.daysMissed);
      expect(back.section(PlanSection.newItems), isEmpty);
      expect(back.entries.where((e) => e.fresh), isEmpty);
      final one = await lesson(store, daysMissed: 1);
      expect(one.returnMode, isFalse);
      expect(one.section(PlanSection.newItems), isNotEmpty);
    });

    test('once Keep and Practice pass the target (about 15 minutes)', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      for (final w in wordsOf(studiedLesson).take(9)) {
        await learning(store, w);
      }
      final p = await lesson(store,
          budget: const PlanBudget(targetSeconds: 60, ceilingSeconds: 120));
      expect(p.newSkip, NewSkip.targetSpent);
      expect(p.section(PlanSection.newItems), isEmpty);
      expect(p.section(PlanSection.practice), isNotEmpty);
    });

    test('at the day\'s cap of 8 new items, extra practice included', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final words = wordsOf(studiedLesson);
      for (final w in words.take(kNewPerDay)) {
        await answer(store, w, today);
      }
      final p = await lesson(store);
      expect(p.newSkip, NewSkip.capReached);
      expect(p.newCap, kNewPerDay);
      expect(p.entries.where((e) => e.fresh), isEmpty);
      final extra = await lesson(store, extra: true);
      expect(extra.entries.where((e) => e.fresh), isEmpty);
    });

    test(
        'the cap is 12 when the previous day\'s practice was answered to its end',
        () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final y = await lesson(store, day: today - 1);
      await store.putDay(DayRecord(
          day: today - 1,
          plan: y.encode(),
          position: y.entries.length,
          completed: true));
      final words = wordsOf(studiedLesson);
      for (final w in words.take(kNewPerDay)) {
        await answer(store, w, today);
      }
      final p = await lesson(store);
      expect(p.newCap, kNewPerDayFinished);
      expect(p.entries.where((e) => e.fresh).length,
          lessThanOrEqualTo(kNewPerDayFinished - kNewPerDay));
      expect(p.entries.where((e) => e.fresh), isNotEmpty);
      // A day stopped early is not finished: the cap stays 8.
      await store.putDay(DayRecord(
          day: today - 1, plan: y.encode(), position: 1, completed: true));
      expect((await lesson(store)).newCap, kNewPerDay);
    });

    test('at most 2 items new to the learner a day', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      // Two items off the sheets were already taught today.
      for (final w in unmet.take(2)) {
        await answer(store, w, today);
      }
      final goal = smallGoal('g', unmet.take(6).toList(), endDay: today + 9);
      final p = await lesson(store,
          goals: GoalSnapshot(bigGoals: [bigGoal()], smallGoals: [goal]));
      expect(p.entries.where((e) => e.teach), isEmpty);
    });
  });

  group('extra practice (End state 6)', () {
    test('no surprise check, only New and Practice', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final words = wordsOf(studiedLesson);
      for (final i in words.take(3)) {
        await waitingOverdue(store, i);
      }
      for (final i in words.skip(3).take(4)) {
        await learning(store, i);
      }
      final p = await lesson(store, extra: true);
      expect(p.extra, isTrue);
      expect(p.section(PlanSection.keep), isEmpty);
      expect(p.entries.any((e) => e.check), isFalse);
      expect(p.entries, isNotEmpty);
    });

    test('each entry asks only the formats the item has not earned today',
        () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final word =
          wordsOf(studiedLesson).firstWhere((w) => w.formats.length >= 2);
      final first = word.scoredProbes.first;
      final earned = formatOfTemplate(first.template)!;
      await answer(store, word, today, probe: first);
      final p = await lesson(store, extra: true);
      final entry = p.entries.firstWhere((e) => e.itemId == word.id);
      expect(entry.formats, isNot(contains(earned)));
      expect(entry.formats.toSet(),
          word.formats.where((f) => f != earned).toSet());
      // Every format earned today: the item is out of extra practice.
      final store2 = JpStoreMemory();
      await study(store2, {studiedLesson});
      final single = wordsOf(studiedLesson)
          .firstWhere((w) => w.formats.length == 1, orElse: () => word);
      for (final f in single.formats) {
        final probe = single.scoredProbes
            .firstWhere((p) => formatOfTemplate(p.template) == f);
        await answer(store2, single, today, probe: probe);
      }
      final p2 = await lesson(store2, extra: true);
      expect(p2.entries.map((e) => e.itemId), isNot(contains(single.id)));
      // The daily practice itself does not narrow the formats.
      final daily = await lesson(store);
      expect(daily.entries.firstWhere((e) => e.itemId == word.id).formats,
          isEmpty);
    });

    test('its new items count toward the daily cap', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final daily = await lesson(store);
      final dailyFresh = daily.entries.where((e) => e.fresh).length;
      for (final e in daily.entries) {
        await answer(store, catalog.byId(e.itemId)!, today);
      }
      final extra = await lesson(store, extra: true);
      expect(extra.entries.where((e) => e.fresh).length,
          lessThanOrEqualTo(kNewPerDay - dailyFresh));
    });
  });

  group('the record (the old plan builder cases that still hold)', () {
    Future<DayPlan> mixed() async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      final words = wordsOf(studiedLesson);
      for (final i in words.take(2)) {
        await waitingOverdue(store, i);
      }
      for (final i in words.skip(2).take(4)) {
        await learning(store, i);
      }
      // One word off the sheets in an open goal: a New teach entry.
      final unmet = await unmetWordsOf(store, unstudiedLesson);
      return lesson(store,
          goals: GoalSnapshot(bigGoals: [
            bigGoal()
          ], smallGoals: [
            smallGoal('g', unmet.take(1).toList(), endDay: today + 20)
          ]));
    }

    test('an unscored entry returns to the end of its part, once', () async {
      final p = await mixed();
      final start =
          p.entries.indexWhere((e) => e.section == PlanSection.practice);
      final first = p.entries[start];
      final once = p.afterUnscored(start);
      final end =
          once.entries.lastIndexWhere((e) => e.section == PlanSection.practice);
      expect(once.entries[end].itemId, first.itemId);
      expect(once.entries[end].requeued, isTrue);
      expect(once.entries.length, p.entries.length);
      expect(once.entries[end + 1].section, PlanSection.keep);
      expect(identical(once.afterUnscored(end), once), isTrue);
    });

    test('an unscored re-ask moves to the end of its part, after the others',
        () async {
      final p = await mixed();
      final start =
          p.entries.indexWhere((e) => e.section == PlanSection.practice);
      final firstKeep =
          p.entries.indexWhere((e) => e.section == PlanSection.keep);
      expect(firstKeep - start, greaterThanOrEqualTo(2));
      // The first two Practice entries wrong: two re-asks at the end of Practice, before Keep.
      final twice = p.afterWrong(start).afterWrong(start + 1);
      final keepAt =
          twice.entries.indexWhere((e) => e.section == PlanSection.keep);
      final reasks = [
        for (var i = 0; i < twice.entries.length; i++)
          if (twice.entries[i].reask) i
      ];
      expect(reasks, [firstKeep, firstKeep + 1]);
      expect(keepAt, firstKeep + 2);
      expect(twice.entries[reasks.first].itemId, p.entries[start].itemId);
      expect(twice.entries[reasks.last].itemId, p.entries[start + 1].itemId);
      // The first re-ask, unscored, lands after the second re-ask, still in Practice.
      final moved = twice.afterUnscored(reasks.first);
      expect(moved.entries.length, twice.entries.length);
      final last = moved.entries.lastIndexWhere((e) => e.reask);
      expect(last, reasks.last);
      expect(moved.entries[last].itemId, p.entries[start].itemId);
      expect(moved.entries[last].requeued, isTrue);
      expect(moved.entries[last].reask, isTrue);
      expect(moved.entries[last].section, PlanSection.practice);
      expect(moved.entries[last - 1].itemId, p.entries[start + 1].itemId);
      expect(moved.entries[last - 1].reask, isTrue);
      // The entries before the re-asks and the Keep part are untouched.
      expect(moved.entries.sublist(0, firstKeep),
          twice.entries.sublist(0, firstKeep));
      expect(moved.entries.sublist(keepAt), twice.entries.sublist(keepAt));
      expect(moved.entries.sublist(0, firstKeep).every((e) => !e.requeued),
          isTrue);
    });

    test(
        'a re-ask of a requeued entry starts unrequeued, so a skip moves it once',
        () async {
      final p = await mixed();
      final start =
          p.entries.indexWhere((e) => e.section == PlanSection.practice);
      // The first Practice entry skipped, then answered wrong at the end of Practice.
      final once = p.afterUnscored(start);
      final end =
          once.entries.lastIndexWhere((e) => e.section == PlanSection.practice);
      expect(once.entries[end].requeued, isTrue);
      final wrong = once.afterWrong(end);
      final reaskAt = wrong.entries.indexWhere((e) => e.reask);
      expect(wrong.entries[reaskAt].itemId, once.entries[end].itemId);
      expect(wrong.entries[reaskAt].requeued, isFalse,
          reason: 'requeued is the skipped entry\'s own, never inherited');
      // So the re-ask, skipped, moves once like any entry, and is marked as skipped.
      final moved = wrong.afterUnscored(reaskAt);
      expect(identical(moved, wrong), isFalse);
      final re = moved.entries.lastIndexWhere((e) => e.reask);
      expect(moved.entries[re].itemId, once.entries[end].itemId);
      expect(moved.entries[re].requeued, isTrue);
      expect(moved.entries[re + 1].section, PlanSection.keep);
      expect(identical(moved.afterUnscored(re), moved), isTrue);
    });

    test(
        'an unscored say card returns the same day in another format '
        '(plan 2026-11-30, Task 9)', () async {
      final p = await mixed();
      final start =
          p.entries.indexWhere((e) => e.section == PlanSection.practice);
      final entry = p.entries[start];
      final item = catalog.byId(entry.itemId)!;
      expect(item.formats, contains(AttemptFormat.say));
      final formats = formatsAfterUnscoredSay(item, entry)!;
      expect(formats, isNotEmpty);
      expect(formats, isNot(contains(AttemptFormat.say)));
      expect(formats.every(item.formats.contains), isTrue);

      final once = p.afterUnscored(start, formats: formats);
      final end =
          once.entries.lastIndexWhere((e) => e.section == PlanSection.practice);
      expect(once.entries[end].itemId, entry.itemId);
      expect(once.entries[end].requeued, isTrue);
      expect(once.entries[end].formats, formats);
      expect(DayPlan.decode(once.encode()).entries[end].formats, formats,
          reason: 'a relaunch asks the other format too');
      // Without formats the entry keeps its own, as every other unscored answer does.
      expect(p.afterUnscored(start).entries[end].formats, entry.formats);
    });

    test('the format after an unscored say card', () {
      final item = catalog.ofKind(ItemKind.word).firstWhere((i) => i.formats
          .containsAll(
              {AttemptFormat.pick, AttemptFormat.say, AttemptFormat.write}));
      QueueEntry entry(
              {List<AttemptFormat> formats = const [], bool check = false}) =>
          QueueEntry(
              itemId: item.id,
              kind: item.kind,
              section: check ? PlanSection.keep : PlanSection.practice,
              costSeconds: 30,
              wasDue: true,
              check: check,
              formats: formats);
      // No formats named: every other format the item has.
      expect(formatsAfterUnscoredSay(item, entry()), [
        for (final f in AttemptFormat.values)
          if (f != AttemptFormat.say && item.formats.contains(f)) f
      ]);
      // The entry's own formats without say.
      expect(
          formatsAfterUnscoredSay(
              item, entry(formats: [AttemptFormat.pick, AttemptFormat.say])),
          [AttemptFormat.pick]);
      // Only say named: the item's other formats.
      expect(formatsAfterUnscoredSay(item, entry(formats: [AttemptFormat.say])),
          isNot(contains(AttemptFormat.say)));
      // A surprise check stays a production check: write.
      expect(
          formatsAfterUnscoredSay(
              item, entry(formats: [AttemptFormat.say], check: true)),
          [AttemptFormat.write]);
    });

    test(
        'intake: words of a lesson before its grammar, a point after the forms '
        'it uses', () {
      final lessons = [26, 27, 28, 29, 30];
      for (final lesson in lessons) {
        // Everything before this lesson's words is introduced, and none of the forms.
        final introduced = <String>{
          for (final i in catalog.items)
            if (i.prereqLevel == 0 && i.kind != ItemKind.conjugation) i.id,
          for (final i in catalog.items)
            if (i.lesson != null && i.lesson! < lesson) i.id,
        };
        // Leave only the last two words of the lesson to introduce.
        final words = allWordsOf(lesson);
        expect(words.length, greaterThan(2), reason: 'lesson $lesson');
        introduced.addAll(words.take(words.length - 2).map((w) => w.id));
        final out = newIntakeOrder(catalog, introduced, 40);
        final seen = {...introduced};
        for (final item in out) {
          if (item.kind == ItemKind.grammar) {
            for (final w in allWordsOf(item.lesson!)) {
              expect(seen, contains(w.id),
                  reason: '${item.id} before word ${w.id} of its lesson');
            }
            for (final pre in item.prereqs) {
              expect(seen, contains(pre),
                  reason: '${item.id} before its form $pre');
            }
          }
          seen.add(item.id);
        }
        expect(out.where((i) => i.kind == ItemKind.grammar), isNotEmpty);
        expect(out.length, 40);
      }
    });

    test('intake never offers an introduced or a duplicate item', () {
      // Every item but the last 50 is introduced, so exactly 50 are left to offer.
      final introduced = {
        for (final i in catalog.items.take(catalog.items.length - 50)) i.id
      };
      final out = newIntakeOrder(catalog, introduced, 50);
      expect(out, hasLength(50));
      expect(out.where((i) => introduced.contains(i.id)), isEmpty);
      expect(out.map((i) => i.id).toSet().length, out.length);
      // The empty arm: with nothing introduced the first items are the foundation ones.
      final fresh = newIntakeOrder(catalog, const {}, 50);
      expect(fresh.map((i) => i.id).toSet().length, fresh.length);
      expect(fresh.take(kFoundationNewPerDay).every((i) => i.isFoundation),
          isTrue);
    });

    test(
        'a wrong is re-asked at the end of its part, not due, and never a check',
        () async {
      final p = await mixed();
      // The mixed plan holds a New teach entry and a Keep check, so both flags are exercised.
      expect(p.entries.where((e) => e.teach), hasLength(1));
      expect(p.entries.any((e) => e.check), isTrue);
      for (var i = 0; i < p.entries.length; i++) {
        final after = p.afterWrong(i);
        final at = after.entries.indexWhere((e) => e.reask);
        final reask = after.entries[at];
        expect(reask.itemId, p.entries[i].itemId);
        expect(reask.wasDue, isFalse, reason: 'entry $i');
        expect(reask.teach, isFalse, reason: 'entry $i: no second teach card');
        expect(reask.check, isFalse, reason: 'entry $i: never a check');
        // The source entry keeps its flags.
        expect(after.entries[i], p.entries[i]);
        expect(reask.section, p.entries[i].section);
        expect(
            at,
            after.entries
                .lastIndexWhere((e) => e.section == p.entries[i].section));
        expect(identical(after.afterWrong(at), after), isTrue);
      }
    });

    test('every planned entry is due and written as a review', () async {
      final p = await mixed();
      expect(p.entries, isNotEmpty);
      expect(p.entries.every((e) => e.wasDue && e.source == Source.review),
          isTrue);
    });

    test('the plan round-trips through the day record, which keeps each part',
        () async {
      final store = JpStoreMemory();
      final p = await mixed();
      await store.putDay(DayRecord(day: today, plan: p.encode()));
      final record = (await store.day(today))!;
      final back = DayPlan.decode(record.plan);
      expect(back.toJson(), p.toJson());
      expect(back.entries, p.entries);
      expect(record.parts, [for (final e in p.entries) e.section]);
      expect(record.parts.toSet(),
          {PlanSection.newItems, PlanSection.practice, PlanSection.keep});
    });

    test(
        'a plan stored before the daily practice still reads, its sections as parts',
        () {
      final old = {
        'day': today,
        'builtAtUtc': '2026-01-01T00:00:00.000Z',
        'entries': [
          for (final s in ['warmUp', 'repair', 'due', 'keepSharp', 'newItems'])
            {
              'itemId': 'x$s',
              'kind': 'word',
              'section': s,
              'costSeconds': 10,
              'wasDue': true,
              'seeded': false,
              'lesson': null,
              'retrievability': 0.7,
              'requeued': false,
              'reask': false,
            }
        ],
        'daysMissed': 0,
        'backlogSeconds': 0,
        'targetSeconds': 900,
        'ceilingSeconds': 1200,
        'gateSeconds': 1350,
        'repairSlotSeconds': 90,
        'newSkip': 'backlog',
        'keepSharpRan': true,
        'dueLeft': 0,
        'stretchOffer': false,
        'stretchEntries': [],
        'catchUpOffer': false,
        'catchUpEntries': [],
      };
      final p = DayPlan.fromJson(old);
      expect(p.parts, [
        PlanSection.practice,
        PlanSection.practice,
        PlanSection.practice,
        PlanSection.keep,
        PlanSection.newItems,
      ]);
      expect(p.newSkip, NewSkip.none);
      expect(p.extra, isFalse);
    });

    test('a record that does not decode is reported and has no parts (S4)', () {
      final capture = ReportCapture();
      final parts =
          const DayRecord(day: today, plan: '{"not": "a plan"}', position: 1)
              .parts;
      final reports = capture.stop();
      expect(parts, isEmpty);
      expect(reports, hasLength(1));
      expect(reports.single.library, kReportCaughtLibrary);
      expect(reports.single.context.toString(),
          contains('while reading the parts of day $today'));
    });

    test('a store row whose id left the catalog is skipped', () async {
      final store = JpStoreMemory();
      await store.putMastery(const MasteryState(
          itemId: 'gone:item', status: MasteryStatus.learning));
      await store.putMastery(const MasteryState(
          itemId: 'gone:check',
          status: MasteryStatus.waiting,
          leftLearningOn: today - 10,
          checkFrom: today - 10));
      final p = await lesson(store);
      // Nothing studied, so New teaches the first lessons (#322); neither gone id joins.
      expect(p.entries.any((e) => e.itemId.startsWith('gone:')), isFalse);
      expect(p.section(PlanSection.keep), isEmpty);
      expect(p.section(PlanSection.practice), isEmpty);
    });

    test('building a practice writes nothing to the record', () async {
      final store = JpStoreMemory();
      await study(store, {studiedLesson});
      await answer(store, wordsOf(studiedLesson).first, today - 1);
      Future<String> snapshot() async => jsonEncode([
            for (final a in await store.attempts()) a.toJson(),
            for (final s in await store.seeds()) s.toJson(),
            (await store.allSrs()).length,
            {
              for (final e in (await store.allMastery()).entries)
                e.key: e.value.toJson()
            },
            (await store.allEvents()).length,
          ]);
      final before = await snapshot();
      await lesson(store);
      await lesson(store, extra: true);
      expect(await snapshot(), before);
      expect(await store.lastDay(), isNull);
    });

    test(
        'an answer with a later build\'s template, source or grade is no first '
        'answer and spends no new place (D3, #259)', () async {
      for (final field in const {
        'template': 'futureTemplate',
        'source': 'futureSource',
        'grade': 'futureGrade',
      }.entries) {
        final store = JpStoreMemory();
        await study(store, {studiedLesson});
        final words = wordsOf(studiedLesson).take(kNewPerDay).toList();
        for (final w in words) {
          final p = w.scoredProbes.first;
          final known = Attempt(
            itemId: w.id,
            probeId: p.id,
            template: p.template,
            production: p.production,
            selfGraded: p.selfGraded,
            atUtc: dayStart(today)
                .add(Duration(hours: 2, seconds: _tick++))
                .toUtc(),
            localDay: today,
            grade: Grade.wrong,
            rating: fsrsRatingFor(Grade.wrong),
            wasDue: true,
            source: Source.review,
            sessionId: 's$today',
          );
          final unknown =
              Attempt.fromJson({...known.toJson(), field.key: field.value});
          expect(unknown.hasUnknownValue, isTrue, reason: field.key);
          await store.appendAttempt(unknown);
        }
        final p = await lesson(store);
        expect(p.newSkip, isNot(NewSkip.capReached), reason: field.key);
        expect(p.entries.where((e) => e.fresh), isNotEmpty, reason: field.key);
        final states = await store.allMastery();
        for (final w in words) {
          expect(states[w.id]?.status ?? MasteryStatus.neu, MasteryStatus.neu,
              reason: '${field.key} ${w.id}');
        }
      }
    });
  });

  // Test plan row 6 names the New pause. The trigger is the daily practice passing
  // kTargetSeconds, not a lesson's length, because a lesson is a sheet cut of its own.
  test(
      'test plan row 6 names the practice, not the lesson, as the New pause trigger',
      () {
    final row = File('docs/testing/learning-mastery-test-plan.md')
        .readAsLinesSync()
        .singleWhere((l) => l.startsWith('| 6 | '));
    expect(kTargetSeconds, 15 * 60);
    expect(
        row, contains('New pauses once the practice passes about 15 minutes.'));
    expect(row, isNot(contains('lesson passes about')));
  });
}
