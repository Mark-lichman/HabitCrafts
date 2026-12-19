// The synthetic learner and the day loop behind test/learning_mastery_simulation_test.dart
// (plan 2026-11-30, Task 6, End state 7).
//
// The learner answers the shipped catalog's items through their real probes and templates.
// Each answer is right without help 80% of the time, right with a hint 10% (no credit, never a
// miss) and wrong 10%, from one seeded random source. A run may set its own rates
// (`SimConfig.right`, `SimConfig.hinted`), such as a learner who is always right.
//
// The day loop is the app's, with nothing stubbed: `seedFromLessons` records the default
// studied lessons on day 0; each day `buildPlan` builds the daily practice from a
// `JpStoreMemory`; the session walks the entries in order and records every answer through
// `JpStore.recordAnswer` (the Learning and Mastery fold); a wrong is re-asked through
// `DayPlan.afterWrong`; the day's `DayRecord` is stored finished. A run may take one extra
// practice after the daily practice each day (`buildPlan(extra: true)`).
//
// The card asked: an entry that names formats (a New pick, a surprise check, extra practice)
// asks a probe in one of them; any other entry asks a format the item still needs and has not
// earned today, else the session's own pick (`nextProbe`). The session asks the formats of an
// entry in Phase 2 (Task 7); the simulator asks them already, so the caps and floors it
// measures are the ones the daily practice plans for.
//
// 🚨 THE ANSWER CARRIES THE ENTRY'S `wasDue`, as the Review session writes it: every planned
// entry is due, so a Keep entry's right answer is a surprise check, and a re-ask is not due,
// so it never is one.

import 'dart:convert';
import 'dart:math' as math;

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/scheduler.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart'
    show nextProbe;
import 'package:habit_craft/components/pages/quiet_room_mastery/studied.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

/// The learner's chance of a right answer without help, and of a hinted one.
const double kLearnerRight = 0.80;
const double kLearnerHinted = 0.10;

/// The local day simulation day 0 falls on.
const int kSimFirstDay = 300;

/// How one run starts and what the learner does.
class SimConfig {
  const SimConfig({
    required this.label,
    this.days = 30,
    this.breakDays = const {},
    this.goalItems = 0,
    this.extraPractice = false,
    this.randomSeed = 7,
    this.right = kLearnerRight,
    this.hinted = kLearnerHinted,
  });

  /// The learner's chance of a right answer without help, and of a hinted one. The rest are
  /// wrong. `right: 1, hinted: 0` is the learner who is always right.
  final double right;
  final double hinted;

  final String label;
  final int days;

  /// Simulation days (0-based) with no session.
  final Set<int> breakDays;

  /// The items off the studied lessons one small goal holds; 0 runs with no goal.
  final int goalItems;

  /// Whether the learner takes one extra practice after each daily practice.
  final bool extraPractice;

  final int randomSeed;
}

/// One simulated day.
class SimDay {
  SimDay({required this.day, this.onBreak = false});

  /// The simulation day, 0-based.
  final int day;
  final bool onBreak;

  /// The daily practice's items, its New items, its teach cards and its surprise checks.
  int lessonItems = 0;
  int newItems = 0;
  int teach = 0;
  int checks = 0;

  /// The extra practice's items, its New items and its checks.
  int extraItems = 0;
  int extraNew = 0;
  int extraChecks = 0;

  /// Items first answered today, and of them the ones off the studied lessons.
  int firstAnswered = 0;
  int firstAnsweredOffSheets = 0;

  /// The day's cap of new items the practice was built under.
  int newCap = 0;
  int answers = 0;
  bool returnMode = false;
  NewSkip newSkip = NewSkip.none;

  /// The mastery states when the day began and when it ended, as JSON.
  String statesBefore = '';
  String statesAfter = '';

  int learning = 0;
  int waiting = 0;
  int mastered = 0;
}

/// A finished run: its days and its Learning and Mastery dates.
class SimRun {
  SimRun(this.config, this.days,
      {required this.firstAnswerOn,
      required this.leftLearningOn,
      required this.masteredOn,
      required this.masteredAfter});

  final SimConfig config;
  final List<SimDay> days;

  /// Item id to the simulation day of its first answer, whatever the grade.
  final Map<String, int> firstAnswerOn;

  /// Item id to the simulation day it first left Learning.
  final Map<String, int> leftLearningOn;

  /// Item id to the simulation day it first reached Mastered.
  final Map<String, int> masteredOn;

  /// Item id to the days from the day it last left Learning to the day it reached Mastered:
  /// never under 19, the sum of the earliest days of the 3 check windows.
  final Map<String, int> masteredAfter;

  Iterable<SimDay> get active => days.where((d) => !d.onBreak);

  String summary() {
    int peak(int Function(SimDay d) f) => days.map(f).reduce(math.max);
    return 'Run ${config.label}: ${leftLearningOn.length} left Learning, '
        '${masteredOn.length} Mastered, peak lesson ${peak((d) => d.lessonItems)} items, '
        'peak New ${peak((d) => d.newItems)}, peak checks ${peak((d) => d.checks)}, '
        'peak first answers ${peak((d) => d.firstAnswered)}, '
        'peak off-sheet first answers ${peak((d) => d.firstAnsweredOffSheets)}';
  }

  /// A 5-day table of the run, for re-measuring by eye.
  String table() {
    final b = StringBuffer(
        'day  items new teach checks extra first cap | learning waiting mastered\n');
    for (final d in days) {
      if (d.day % 5 != 0 && d.day != days.length - 1) continue;
      String p(int v, int w) => v.toString().padLeft(w);
      b.writeln('${p(d.day, 3)}  ${p(d.lessonItems, 5)} ${p(d.newItems, 3)} '
          '${p(d.teach, 5)} ${p(d.checks, 6)} ${p(d.extraItems, 5)} '
          '${p(d.firstAnswered, 5)} ${p(d.newCap, 3)} | ${p(d.learning, 8)} '
          '${p(d.waiting, 7)} ${p(d.mastered, 8)}'
          '${d.onBreak ? '  (break)' : ''}${d.returnMode ? '  (return)' : ''}');
    }
    return b.toString();
  }
}

/// The probe asked for [entry] of [item] in [state] on [day] after [n] answers on it.
ProbeDef probeFor(
    QueueEntry entry, ItemDef item, MasteryState state, int day, int n) {
  final probes = item.scoredProbes.toList();
  List<ProbeDef> inFormats(Iterable<AttemptFormat> formats) => [
        for (final p in probes)
          if (formats.contains(formatOfTemplate(p.template))) p
      ];
  if (entry.formats.isNotEmpty) {
    final asked = inFormats(entry.formats);
    if (asked.isNotEmpty) return asked[n % asked.length];
  }
  final earned = {
    for (final c in state.credits)
      if (c.day == day) c.format
  };
  final needed = inFormats([
    for (final f in formatsShort(item, state))
      if (!earned.contains(f)) f
  ]);
  if (needed.isNotEmpty) return needed[n % needed.length];
  return nextProbe(item, state, n, rotate: entry.reask);
}

String _statesJson(Map<String, MasteryState> states) {
  final ids = states.keys.toList()..sort();
  return json.encode([for (final id in ids) states[id]!.toJson()]);
}

/// Runs one simulation against [catalog].
Future<SimRun> simulate(SimConfig config, ItemCatalog catalog,
    {Scheduler scheduler = const FsrsScheduler()}) async {
  final store = JpStoreMemory();
  final rng = math.Random(config.randomSeed);
  final clock =
      FixedClock(dayStart(kSimFirstDay).add(const Duration(hours: 4)));
  final answersOn = <String, int>{};
  final firstAnswerOn = <String, int>{};
  final leftLearningOn = <String, int>{};
  final masteredOn = <String, int>{};
  final masteredAfter = <String, int>{};
  final days = <SimDay>[];
  int? lastSession;

  await seedFromLessons(kSimFirstDay, store, catalog,
      nowUtc: clock.now().toUtc());
  final met = metItems(catalog.items, await studiedLessons(store));
  var goals = GoalSnapshot.empty;
  if (config.goalItems > 0) {
    final offSheets = [
      for (final i in catalog.ofKind(ItemKind.word))
        if (!met.contains(i.id) && i.scoredProbes.isNotEmpty) i.id
    ].take(config.goalItems).toList();
    goals = GoalSnapshot(bigGoals: [
      const BigGoal(
        id: 'sim',
        why: 'To talk.',
        endState: 'A chat.',
        startDay: kSimFirstDay,
        dueDay: kSimFirstDay + 200,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
      ),
    ], smallGoals: [
      SmallGoal(
        id: 'sim-small',
        bigGoalId: 'sim',
        canDo: 'I can say a few words.',
        itemIds: offSheets,
        startDay: kSimFirstDay,
        endDay: kSimFirstDay + 60,
        milestoneDay: kSimFirstDay + 50,
        keyPhrase: 'こんにちは',
        successQuestions: const ['One?', 'Two?', 'Three?'],
      ),
    ]);
  }

  var tick = 0;
  Future<Grade> ask(QueueEntry entry, int today, int sim) async {
    final item = catalog.byId(entry.itemId)!;
    final before =
        await store.mastery(item.id) ?? MasteryState.initial(item.id);
    final n = answersOn[item.id] ?? 0;
    final probe = probeFor(entry, item, before, today, n);
    final x = rng.nextDouble();
    final right = config.right;
    final hinted = config.hinted;
    final grade = gradeAnswer(
        outcome: x < right + hinted ? Outcome.right : Outcome.wrong,
        selfGraded: probe.selfGraded,
        hintLevel: x >= right && x < right + hinted ? 1 : 0);
    final outcome = await store.recordAnswer(
        Attempt(
          itemId: item.id,
          probeId: probe.id,
          template: probe.template,
          production: probe.production,
          selfGraded: probe.selfGraded,
          atUtc: clock.now().add(Duration(seconds: tick++ * 15)).toUtc(),
          localDay: today,
          grade: grade,
          rating: fsrsRatingFor(grade),
          hintLevel: grade == Grade.hinted ? 1 : 0,
          wasDue: entry.wasDue,
          source: entry.source,
          sessionId: 'sim${config.label}-$today',
        ),
        item: item,
        scheduler: scheduler);
    answersOn[item.id] = n + 1;
    firstAnswerOn.putIfAbsent(item.id, () => sim);
    final after = outcome.mastery;
    if (after?.leftLearningOn != null) {
      leftLearningOn.putIfAbsent(item.id, () => sim);
    }
    if (after?.status == MasteryStatus.mastered &&
        !masteredOn.containsKey(item.id)) {
      masteredOn[item.id] = sim;
      masteredAfter[item.id] = today - after!.leftLearningOn!;
    }
    return grade;
  }

  /// Walks [plan] in order, a wrong re-asked at the end of its part; returns the walked plan.
  Future<DayPlan> walk(DayPlan plan, int today, int sim, SimDay record) async {
    var p = plan;
    for (var i = 0; i < p.entries.length; i++) {
      final grade = await ask(p.entries[i], today, sim);
      record.answers++;
      if (grade == Grade.wrong) p = p.afterWrong(i);
    }
    return p;
  }

  for (var sim = 0; sim < config.days; sim++) {
    final today = kSimFirstDay + sim;
    clock.set(dayStart(today).add(const Duration(hours: 4)));
    final record = SimDay(day: sim, onBreak: config.breakDays.contains(sim));
    days.add(record);
    record.statesBefore = _statesJson(await store.allMastery());
    if (!record.onBreak) {
      final daysMissed = lastSession == null ? 0 : today - lastSession - 1;
      final plan = await buildPlan(
        day: today,
        daysMissed: daysMissed,
        store: store,
        catalog: catalog,
        goals: goals,
        clock: clock,
        scheduler: scheduler,
      );
      lastSession = today;
      record
        ..lessonItems = plan.entries.length
        ..newItems = plan.section(PlanSection.newItems).length
        ..teach = plan.entries.where((e) => e.teach).length
        ..checks = plan.entries.where((e) => e.check).length
        ..newCap = plan.newCap
        ..returnMode = plan.returnMode
        ..newSkip = plan.newSkip;
      final walked = await walk(plan, today, sim, record);
      await store.putDay(DayRecord(
          day: today,
          plan: walked.encode(),
          position: walked.entries.length,
          completed: true));

      if (config.extraPractice) {
        final extra = await buildPlan(
          day: today,
          daysMissed: daysMissed,
          store: store,
          catalog: catalog,
          goals: goals,
          extra: true,
          clock: clock,
          scheduler: scheduler,
        );
        record
          ..extraItems = extra.entries.length
          ..extraNew = extra.section(PlanSection.newItems).length
          ..extraChecks = extra.entries.where((e) => e.check).length;
        await walk(extra, today, sim, record);
      }
    }

    final firstDay = <String, int>{};
    for (final a in canonicalAttempts(await store.attempts())) {
      firstDay.putIfAbsent(a.itemId, () => a.localDay);
    }
    for (final e in firstDay.entries) {
      if (e.value != today) continue;
      record.firstAnswered++;
      if (!met.contains(e.key)) record.firstAnsweredOffSheets++;
    }
    final states = await store.allMastery();
    record.statesAfter = _statesJson(states);
    for (final m in states.values) {
      switch (m.status) {
        case MasteryStatus.learning:
          record.learning++;
        case MasteryStatus.waiting:
          record.waiting++;
        case MasteryStatus.mastered:
        case MasteryStatus.shaky:
          record.mastered++;
        case MasteryStatus.neu:
          break;
      }
    }
  }

  return SimRun(config, days,
      firstAnswerOn: firstAnswerOn,
      leftLearningOn: leftLearningOn,
      masteredOn: masteredOn,
      masteredAfter: masteredAfter);
}
