// Relaunch (D9, PIN-9). `onLaunch` decides, before the first screen draws, what the app opens on.
//
//   * firstLaunch: the seed has never run (no `kSeedFlag`). The caller shows the seed
//     confirmation, runs `seedFromLessons` (seed.dart) and calls `onLaunch` again, which then
//     builds today's daily practice: first launch seeds, then plans.
//   * done: today already has a plan and its session is complete; the end card. A stored plan
//     that holds nothing, outside return mode, is built again with its completion dropped: a
//     day with nothing to give is never done (#322), and an older build stored such a plan for
//     a learner with nothing studied. The Tonight card never shows an empty plan as done.
//   * resume: today already has a plan and its session is not complete.
//   * today: the last session was yesterday, two days ago with one day missed, or never (a seed
//     with no plan yet); today's daily practice is built and stored.
//   * welcomeBack: two or more local days were missed since the last session; the Welcome back
//     plan (the daily practice with New paused, plan_builder.dart) is built and stored behind the
//     Welcome back card on Today. Relaunched the same day before its first answer, it shows Welcome
//     back again.
//
// The practice reads the learner's goals through `LaunchSettings.goals` (plan 2026-11-30, D14):
// by default the shared source, which reads the signed-in learner's goal store and holds no
// goals when signed out (goal_source.dart). A source that fails to load is reported, and the
// practice is built with no goals, so a goal load never stops the day's practice.
//
// It reads the course's lessons through `LaunchSettings.lessons` (plan 2026-12-16, Task 20,
// #453): each app caller loads them with `launchLessons`, so the stored plan takes New only
// from recent unfinished lessons, the same rule extra practice uses, apart from the
// lesson-free foundation items, which pass (operator ruling 2026-12-17). Null, the default a
// test keeps, leaves New unfiltered.
//
// "The last session" is the latest local day whose `DayRecord` shows an answer (position above
// 0, or completed), and the days missed are the local days strictly between it and today
// (`localDay`, D15). A plan that was built but never answered is no session day (operator
// ruling ASK-5): a Welcome back left unanswered keeps return mode on the next launch.
//
// 🚨 NOTHING HERE RESETS AN ITEM. `onLaunch` reads the record and writes only today's
// `DayRecord`: no attempt, no `SrsState`, no `MasteryState`, however long the break. A return
// changes what the plan shows first, never an item's schedule or mastery (PIN-9).
//
// One more write, once per record, again after an account switch empties it and the new
// account's first pull lands (plan 2026-11-30, Task 5, D10): a store an older build seeded
// kept no record of its studied lessons, so its first launch on this build writes `studied`
// events for the lessons its seeded items and its items with an SRS state belong to
// (`backfillStudied`, studied.dart). A store that already holds a `studied` event, or was
// seeded by this build, writes none.

import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/lessons/lesson_builder.dart' show courseLessonSheets;
import '/quiet_room/course_source.dart'
    show CourseNoMaterial, CourseUnavailable;
import '/quiet_room/course_source_firebase.dart' show readySheetsStrict;
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet;
import '/quiet_room/lessons/skill_mapping.dart' show ReadySheet;
import '/quiet_room/report_caught.dart';
import 'fsrs.dart';
import 'item_catalog.dart';
import 'jp_store.dart';
import 'local_day.dart';
import 'plan_builder.dart';
import 'scheduler.dart';
import 'seed.dart';
import 'studied.dart' show backfillStudied;

/// What the app opens on (D9).
enum LaunchDecision { firstLaunch, done, resume, today, welcomeBack }

/// The settings a launch builds its plan with.
class LaunchSettings {
  const LaunchSettings({
    this.budget = PlanBudget.standard,
    this.scheduler = const FsrsScheduler(),
    this.goals = const SharedGoalSource(),
    this.lessons,
  });

  final PlanBudget budget;
  final Scheduler scheduler;

  /// The goals the daily practice draws New and Practice from (D14).
  final GoalSource goals;

  /// The course cut into lessons ([launchLessons]). Given, today's plan takes New only from
  /// the unfinished lessons added in the recent window, as extra practice does. A foundation
  /// item sits on no lesson and passes the filter (operator ruling 2026-12-17). (Plan
  /// 2026-12-16, Task 20, #453.) Null keeps the New sources unfiltered.
  final List<LessonSheet>? lessons;
}

/// The signed-in account's course cut into lessons, for [LaunchSettings.lessons], read through
/// [load]; or null when it fails to load. The failure is reported (S4), and the plan is built
/// with no lesson filter, so a course load never stops the day's plan. [onError] gets the
/// caught error, so a caller can tell why it got null ([noCourseError]).
Future<List<LessonSheet>?> launchLessons(
    [Future<List<LessonSheet>> Function() load = courseLessonSheets,
    void Function(Object error)? onError]) async {
  try {
    return await load();
  } on Object catch (e, s) {
    reportCaught(e, s, reason: 'while loading the lessons for daily practice');
    onError?.call(e);
    return null;
  }
}

/// Why an account with no course got no lesson from [launchLessons]: [failure] is the error
/// it caught, or null. [CourseNoMaterial] stands only when the ready sheets read again as
/// none ([ready]), so a learner whose read failed is not told to pick a material (#564).
/// [launchLessons] and the ready-sheet read have reported each failure, so this reports none.
Future<Object> noCourseError(Object? failure,
    [Future<List<ReadySheet>> Function() ready = readySheetsStrict]) async {
  if (failure != null && failure is! CourseNoMaterial) return failure;
  try {
    final sheets = await ready();
    if (sheets.isEmpty) return const CourseNoMaterial();
    // The sheets read now and not before, so the lessons did not load this time.
    return const CourseUnavailable('the ready sheets did not load');
  } on Object catch (e) {
    // quiet: readySheets reported this read's failure inside launchLessons
    return e;
  }
}

/// The launch's decision and what the first screen needs.
class Launch {
  const Launch({
    required this.decision,
    required this.day,
    this.plan,
    this.record,
    this.daysMissed = 0,
  });

  final LaunchDecision decision;

  /// Today's local day.
  final int day;

  /// Today's plan; null on [LaunchDecision.firstLaunch].
  final DayPlan? plan;

  /// Today's stored record (position and completion); null on [LaunchDecision.firstLaunch].
  final DayRecord? record;

  /// Local days with no session since the last one.
  final int daysMissed;

  @override
  String toString() => 'Launch(${decision.name} on $day, missed $daysMissed)';
}

/// Decides what the app opens on at [now] (see the file comment). Writes today's `DayRecord`,
/// and only when it builds today's plan, plus the studied backfill of an older seed or a
/// switched account.
Future<Launch> onLaunch(
  DateTime now,
  JpStore store,
  ItemCatalog catalog, [
  LaunchSettings settings = const LaunchSettings(),
]) async {
  final today = localDay(now);
  if (await store.meta(kSeedFlag) == null) {
    return Launch(decision: LaunchDecision.firstLaunch, day: today);
  }
  // A store an older build seeded, or an account switch emptied, records its studied lessons
  // once per record (studied.dart).
  await backfillStudied(store, catalog, nowUtc: now.toUtc());

  final record = await store.day(today);
  // A stored plan that holds nothing gave nothing, so its completion means nothing: today's
  // plan is built again below and is not done (#322). A Welcome back plan is kept as it is:
  // the break, not an empty record, left it empty.
  var emptyStored = false;
  if (record != null) {
    final stored = _decode(record.plan);
    emptyStored =
        stored != null && stored.entries.isEmpty && !stored.returnMode;
    if (stored != null && !emptyStored) {
      final decision = record.completed
          ? LaunchDecision.done
          : stored.returnMode && record.position == 0
              ? LaunchDecision.welcomeBack
              : LaunchDecision.resume;
      return Launch(
          decision: decision,
          day: today,
          plan: stored,
          record: record,
          daysMissed: stored.daysMissed);
    }
    // A record this build cannot read: today's plan is built again below. Its completion is
    // kept, so a finished session never reopens and never takes a second intake (PIN-6).
  }

  final last = await _lastSessionBefore(store, today);
  final daysMissed = last == null || last >= today ? 0 : today - last - 1;
  final plan = await buildPlan(
    day: today,
    budget: settings.budget,
    daysMissed: daysMissed,
    store: store,
    catalog: catalog,
    goals: await _goals(settings.goals),
    clock: FixedClock(now),
    scheduler: settings.scheduler,
    lessons: settings.lessons,
  );
  final completed = !emptyStored && (record?.completed ?? false);
  final written =
      DayRecord(day: today, plan: plan.encode(), completed: completed);
  await store.putDay(written);
  return Launch(
    decision: completed
        ? LaunchDecision.done
        : plan.returnMode
            ? LaunchDecision.welcomeBack
            : LaunchDecision.today,
    day: today,
    plan: plan,
    record: written,
    daysMissed: daysMissed,
  );
}

/// The learner's goals from [source], or none when it fails to load. The failure is reported
/// (S4), and the practice still builds from the studied lessons.
Future<GoalSnapshot> _goals(GoalSource source) async {
  try {
    return await source.load();
  } on Object catch (e, s) {
    reportCaught(e, s,
        reason: 'while loading the goals for the daily practice');
    return GoalSnapshot.empty;
  }
}

/// Today's stored plan, or null when this build cannot read it. The failure is reported, so
/// a rebuilt plan never hides a record that would not decode (S4).
DayPlan? _decode(String plan) {
  try {
    return DayPlan.decode(plan);
  } on Object catch (e, s) {
    reportCaught(e, s, reason: 'while reading the stored plan of today');
    return null;
  }
}

/// Whether [record] shows an answer: a session day for the days missed (ASK-5).
bool _answered(DayRecord record) => record.answered;

/// The latest local day before [today] whose `DayRecord` shows an answer, walking back from
/// `store.lastDay()` (ASK-5); [today] when today's record exists or a later one does (the clock
/// moved back), which the caller counts as no day missed; or null when no record shows an
/// answer.
Future<int?> _lastSessionBefore(JpStore store, int today) async {
  final last = await store.lastDay();
  if (last == null) return null;
  // Today's record exists only when it did not decode; any later one is from a clock that
  // moved back. Neither counts as a day missed.
  if (last >= today) return today;
  // No record predates the seed (a plan needs it) and no answer predates the first attempt,
  // so the walk stops at the earlier of the two.
  final floor = await _earliestDay(store);
  if (floor == null) return null;
  for (var d = last; d >= floor; d--) {
    final record = await store.day(d);
    if (record != null && _answered(record)) return d;
  }
  return null;
}

/// The earliest local day of a seed or an attempt, or null when the log is empty.
Future<int?> _earliestDay(JpStore store) async {
  final seeds = await store.seeds();
  final attempts = await store.attempts();
  int? floor;
  for (final s in seeds) {
    final d = localDay(s.atUtc);
    if (floor == null || d < floor) floor = d;
  }
  for (final a in attempts) {
    if (floor == null || a.localDay < floor) floor = a.localDay;
  }
  return floor;
}
