// The good-goal checks (plan docs/plans/2026-11-30-learning-mastery-build.md, Task 16, D13;
// spec docs/learning-and-mastery-pathways.md, "Good goals").
//
// Each check is pass, ask or fail, never a score. A gap asks a question. Only a fail stops a
// save. The rule checks always run:
//   * C2 Approach-framed: the can-do names something to gain, not something to avoid;
//   * C4 Realistic stretch: one line of pace math ("25 of 40 known. 15 new fit in about 2 weeks
//     at 8 a day."), the 2 to 6 week span of a small goal, and a warning when the open goals
//     need more new items a day than the daily new limit (`kNewPerDay`, plan_builder.dart);
//   * C5 Short-term step: a dated real-world milestone, on or before the end date;
//   * C7 Check-in: borrowed from the big goal's weekly check-in.
// A big goal (Task 24) has its own rule checks, [bigGoalRuleChecks]:
//   * C2 Approach-framed: the end state names something to gain;
//   * C4 Realistic stretch: the weeks to the due date and the days a week of practice fit the
//     target, the new words and grammar the learner expects it to take ("100 new fit in 10
//     weeks at 5 days a week of practice, 2 a day."), at what daily practice teaches
//     (`kTeachPerDay`), as the starter tree counts. The weekly time is counted in practice
//     days, never in minutes;
//   * C5 Short-term step: the weekly action, daily practice some days a week;
//   * C7 Check-in: the big goal's own weekly check-in day.
// Its why, end state, due date and if-then are required fields, so an empty one stops the save
// on its own.
// The AI checks (C1 Owned, C3 End state and date, C6 If-then) sit behind [kAiGoalChecksOn],
// off until the Anthropic key is confirmed in the project secrets (D13). With the flag off they
// never run.
//
// Pure Dart: every date is a local day number (local_day.dart).

import '/components/pages/quiet_room_mastery/plan_builder.dart'
    show kNewPerDay, kTeachPerDay;
import 'goal_model.dart';

/// The AI checks (C1, C3, C6) run only when this is on (D13).
const bool kAiGoalChecksOn = false;

/// A small goal runs 2 to 6 weeks.
const int kSmallGoalMinDays = 14;
const int kSmallGoalMaxDays = 42;

/// The result of one check.
enum CheckOutcome { pass, ask, fail }

/// One check on a goal: its id ("C2"), its outcome and what it says to the learner.
class GoalCheck {
  const GoalCheck(this.id, this.outcome, this.message);

  final String id;
  final CheckOutcome outcome;
  final String message;

  @override
  String toString() => 'GoalCheck($id ${outcome.name}: $message)';
}

/// The name of each check as the learner sees it.
String checkName(String id) => switch (id) {
      'C1' => 'Your reason',
      'C2' => 'Something to gain',
      'C3' => 'End state and date',
      'C4' => 'Pace',
      'C5' => 'Milestone',
      'C6' => 'If-then',
      'C7' => 'Check-in',
      _ => id,
    };

/// The word an outcome shows as.
String outcomeWord(CheckOutcome o) => switch (o) {
      CheckOutcome.pass => 'Pass',
      CheckOutcome.ask => 'Ask',
      CheckOutcome.fail => 'Fail',
    };

final RegExp _avoidWords = RegExp(
    r"\b(avoid|avoiding|stop|stopping|quit|never|don't|dont|do not|not be|no longer|"
    r'less|fewer|afraid|embarrass\w*)\b',
    caseSensitive: false);

/// C2: [canDo] names something to gain. An empty can-do fails with [empty]. One that names
/// something to avoid asks for the gain instead.
GoalCheck checkApproach(String canDo,
    {String empty = 'Write what you will be able to do.'}) {
  final text = canDo.trim();
  if (text.isEmpty) {
    return GoalCheck('C2', CheckOutcome.fail, empty);
  }
  if (_avoidWords.hasMatch(text)) {
    return const GoalCheck('C2', CheckOutcome.ask,
        'This names something to avoid. What will you be able to do instead?');
  }
  return const GoalCheck(
      'C2', CheckOutcome.pass, 'It names something you will gain.');
}

/// [days] in whole weeks, rounded to the nearest week, at least 1.
int weeksIn(int days) => ((days + 3) ~/ 7).clamp(1, 1 << 30);

/// [days] as words: "about 1 week", "about 2 weeks".
String spanWords(int days) {
  final weeks = weeksIn(days);
  return 'about $weeks ${weeks == 1 ? 'week' : 'weeks'}';
}

/// The days from [today] to [endDay], at least 1.
int _daysLeft(int today, int endDay) => endDay - today < 1 ? 1 : endDay - today;

/// The pace math of one small goal (C4).
class PaceMath {
  const PaceMath({
    required this.total,
    required this.known,
    required this.days,
    required this.dailyNew,
  });

  /// The goal's tools.
  final int total;

  /// The tools already met: on a studied lesson, or seen in a lesson.
  final int known;

  /// The days from today to the end date, at least 1.
  final int days;

  /// The daily new-item limit.
  final int dailyNew;

  /// The tools still new: each needs a teach card.
  int get fresh => total - known;

  /// Every new tool fits under the daily new limit.
  bool get fits => fresh <= days * dailyNew;

  String get _span => spanWords(days);

  /// One line of math: "25 of 40 known. 15 new fit in about 2 weeks at 8 a day."
  String get line => fits
      ? '$known of $total known. $fresh new fit in $_span at $dailyNew a day.'
      : '$known of $total known. $fresh new need more than $dailyNew a day '
          'to fit in $_span.';
}

/// The pace math of a goal with [toolIds] ending on [endDay], seen on [today]. [known] says
/// whether a tool is already met.
PaceMath paceMath({
  required List<String> toolIds,
  required bool Function(String itemId) known,
  required int today,
  required int endDay,
  int dailyNew = kNewPerDay,
}) {
  final ids = toolIds.toSet();
  return PaceMath(
    total: ids.length,
    known: ids.where(known).length,
    days: _daysLeft(today, endDay),
    dailyNew: dailyNew,
  );
}

/// New items a day that [goals] need together, seen on [today]: per goal, its new tools over
/// its days left. A tool shared by goals counts once, in the first goal that holds it, because
/// daily practice brings each item in once. A word in [mergedWords] counts as the word it
/// joined, so a merged pair counts once too. The walk runs nearest end first, as daily practice
/// draws New: the goals and a [draft] not yet saved sort by end day, ties in the order
/// given with the draft after the goals.
double newPerDayNeeded(Iterable<SmallGoal> goals,
    {required bool Function(String itemId) known,
    required int today,
    ({List<String> toolIds, int endDay})? draft,
    MergedWords mergedWords = const {}}) {
  final given = [
    for (final g in goals) (toolIds: g.itemIds, endDay: g.endDay),
    if (draft != null) draft,
  ];
  // List.sort is not stable, so the index breaks a tie.
  final order = [for (var i = 0; i < given.length; i++) i]..sort((a, b) {
      final byEnd = given[a].endDay.compareTo(given[b].endDay);
      return byEnd != 0 ? byEnd : a.compareTo(b);
    });
  final walk = [for (final i in order) given[i]];
  final seen = <String>{};
  var sum = 0.0;
  for (final g in walk) {
    final fresh = g.toolIds
        .where((id) => !known(id) && seen.add(mergedWords[id] ?? id))
        .length;
    sum += fresh / _daysLeft(today, g.endDay);
  }
  return sum;
}

/// The warning shown when the open goals need more new items a day than [dailyNew], or null.
String? overLimitWarning(double perDay, {int dailyNew = kNewPerDay}) =>
    perDay > dailyNew
        ? 'Your open goals need about ${perDay.ceil()} new a day. '
            'The daily limit is $dailyNew, so some will wait.'
        : null;

/// C4: the target sits above the start point and the pace fits. [pastLearning] counts the
/// tools that have already left Learning. [span] is the goal's days from start to end.
GoalCheck checkStretch(PaceMath pace,
    {required int span, required int pastLearning}) {
  if (pace.total == 0) {
    return const GoalCheck(
        'C4', CheckOutcome.ask, 'Which words and grammar will you use?');
  }
  final asks = <String>[
    if (pastLearning == pace.total)
      'Every tool is grown already. Add something new?',
    if (!pace.fits) 'Fewer tools, or a later end date?',
    if (span < kSmallGoalMinDays || span > kSmallGoalMaxDays)
      'A small goal runs 2 to 6 weeks. This one runs ${spanWords(span)}.',
  ];
  return GoalCheck('C4', asks.isEmpty ? CheckOutcome.pass : CheckOutcome.ask,
      [pace.line, ...asks].join(' '));
}

/// C5: a dated real-world milestone between [today] and [endDay].
GoalCheck checkMilestone(
    {required int? milestoneDay, required int today, required int endDay}) {
  if (milestoneDay == null) {
    return const GoalCheck('C5', CheckOutcome.fail,
        'Pick the day you will use it for real: your milestone.');
  }
  if (milestoneDay < today) {
    return const GoalCheck(
        'C5', CheckOutcome.fail, 'The milestone day has passed.');
  }
  if (milestoneDay > endDay) {
    return const GoalCheck(
        'C5', CheckOutcome.fail, 'The milestone falls after the end date.');
  }
  return const GoalCheck(
      'C5', CheckOutcome.pass, 'A dated step you will take for real.');
}

const List<String> _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// C7: the small goal borrows [big]'s weekly check-in. The day before the milestone, a
/// reminder shows the key phrase.
GoalCheck checkCheckIn(BigGoal? big) {
  final day = big?.checkInWeekday;
  if (day == null || day < DateTime.monday || day > DateTime.sunday) {
    return const GoalCheck(
        'C7', CheckOutcome.ask, 'Pick a weekly check-in day on the big goal.');
  }
  return GoalCheck(
      'C7',
      CheckOutcome.pass,
      'Check-in every ${_weekdays[day - 1]}, from the big goal. '
          'The day before the milestone, a reminder shows your key phrase.');
}

/// The rule checks of a small goal: C2, C4, C5 and C7, in that order. [known] and
/// [leftLearning] read a tool's state through [goalItemState], so a word the lessons merged
/// into another counts with that word.
List<GoalCheck> smallGoalRuleChecks({
  required String canDo,
  required List<String> toolIds,
  required bool Function(String itemId) known,
  required bool Function(String itemId) leftLearning,
  required int today,
  required int endDay,
  required int? milestoneDay,
  required BigGoal? big,
  int dailyNew = kNewPerDay,
}) {
  final pace = paceMath(
      toolIds: toolIds,
      known: known,
      today: today,
      endDay: endDay,
      dailyNew: dailyNew);
  return [
    checkApproach(canDo),
    checkStretch(pace,
        span: endDay - today,
        pastLearning: toolIds.toSet().where(leftLearning).length),
    checkMilestone(milestoneDay: milestoneDay, today: today, endDay: endDay),
    checkCheckIn(big),
  ];
}

/// Whether any of [checks] failed. A fail stops a save; an ask never does.
bool anyFailed(Iterable<GoalCheck> checks) =>
    checks.any((c) => c.outcome == CheckOutcome.fail);

/// A big goal plans on 1 to 7 days a week of practice.
const int kMinPracticeDaysPerWeek = 1;
const int kMaxPracticeDaysPerWeek = 7;

/// The days a week of practice a new big goal starts with. The learner can change it.
const int kDefaultPracticeDaysPerWeek = 5;

/// [n] with its noun: "1 day", "5 days".
String _count(int n, String noun) => '$n ${n == 1 ? noun : '${noun}s'}';

/// The pace math of a big goal (C4): the whole weeks to its due date, the days a week of
/// practice and the new items a practice day teaches, against its [target] of new words and
/// grammar. The check counts what daily practice teaches ([kTeachPerDay], plan_builder.dart),
/// as the starter tree does, so big goal setup and the starter tree agree on what fits.
class BigPaceMath {
  const BigPaceMath({
    required this.weeks,
    required this.practiceDaysPerWeek,
    required this.dailyNew,
    this.target,
  });

  /// Whole weeks from today to the due date.
  final int weeks;
  final int practiceDaysPerWeek;

  /// The new items one practice day teaches: [kTeachPerDay] by default in [checkBigStretch].
  final int dailyNew;

  /// The new words and grammar the learner expects the goal to take, or null if not given.
  final int? target;

  /// The most new items the weeks and practice days hold.
  int get capacity => weeks * practiceDaysPerWeek * dailyNew;

  /// The target fits. With no target there is nothing to fit yet.
  bool get fits => (target ?? 0) <= capacity;

  String get _time => '${_count(weeks, 'week')} at '
      '${_count(practiceDaysPerWeek, 'day')} a week of practice';

  /// One line of math: "100 new fit in 10 weeks at 5 days a week of practice, 2 a day."
  String get line {
    final t = target;
    if (t == null || t <= 0) {
      return '$_time hold up to $capacity new at $dailyNew a day.';
    }
    return fits
        ? '$t new fit in $_time, $dailyNew a day.'
        : '$t new need more than $_time, $dailyNew a day.';
  }
}

/// C4 for a big goal: a due date after [today], and the weeks to it with [practiceDaysPerWeek] fit
/// [target]. No due date, or one not after today, fails. No target, a target that does not
/// fit, or a span too short to hold a small goal asks. [dailyNew] defaults to what daily
/// practice teaches, [kTeachPerDay], not the daily new limit [kNewPerDay] (ruling #379).
GoalCheck checkBigStretch({
  required int today,
  required int? dueDay,
  required int practiceDaysPerWeek,
  required int? target,
  int dailyNew = kTeachPerDay,
}) {
  if (dueDay == null) {
    return const GoalCheck('C4', CheckOutcome.fail, 'Pick the due date.');
  }
  if (dueDay <= today) {
    return const GoalCheck(
        'C4', CheckOutcome.fail, 'Pick a due date after today.');
  }
  final days = dueDay - today;
  final pace = BigPaceMath(
    weeks: days ~/ 7,
    practiceDaysPerWeek: practiceDaysPerWeek,
    dailyNew: dailyNew,
    target: target,
  );
  final asks = <String>[
    if (target == null || target <= 0)
      'About how many new words and grammar will it take?',
    if (!pace.fits) 'Fewer, a later due date, or more days a week of practice?',
    if (days < kSmallGoalMinDays)
      'A small goal runs 2 to 6 weeks. This goal ends in ${spanWords(days)}.',
  ];
  return GoalCheck('C4', asks.isEmpty ? CheckOutcome.pass : CheckOutcome.ask,
      [pace.line, ...asks].join(' '));
}

/// C5 for a big goal: the weekly action, daily practice [practiceDaysPerWeek] days a week.
GoalCheck checkWeeklyAction(int practiceDaysPerWeek) {
  if (practiceDaysPerWeek < kMinPracticeDaysPerWeek ||
      practiceDaysPerWeek > kMaxPracticeDaysPerWeek) {
    return const GoalCheck('C5', CheckOutcome.fail,
        'Pick how many days a week you will practice.');
  }
  return GoalCheck('C5', CheckOutcome.pass,
      'Daily practice, ${_count(practiceDaysPerWeek, 'day')} a week.');
}

/// C7 for a big goal: its own weekly check-in day, [DateTime.monday] to [DateTime.sunday].
GoalCheck checkBigCheckIn(int? weekday) {
  if (weekday == null ||
      weekday < DateTime.monday ||
      weekday > DateTime.sunday) {
    return const GoalCheck(
        'C7', CheckOutcome.ask, 'Pick a weekly check-in day.');
  }
  return GoalCheck(
      'C7', CheckOutcome.pass, 'Check-in every ${_weekdays[weekday - 1]}.');
}

/// The rule checks of a big goal: C2, C4, C5 and C7, in that order.
List<GoalCheck> bigGoalRuleChecks({
  required String endState,
  required int today,
  required int? dueDay,
  required int practiceDaysPerWeek,
  required int? target,
  required int? checkInWeekday,
  int dailyNew = kTeachPerDay,
}) =>
    [
      checkApproach(endState,
          empty: 'Write the end state: what you will do in Japanese.'),
      checkBigStretch(
          today: today,
          dueDay: dueDay,
          practiceDaysPerWeek: practiceDaysPerWeek,
          target: target,
          dailyNew: dailyNew),
      checkWeeklyAction(practiceDaysPerWeek),
      checkBigCheckIn(checkInWeekday),
    ];

/// The AI checks of a goal: C1, C3 and C6. Nothing in this build implements them.
abstract class AiGoalChecker {
  const AiGoalChecker();

  Future<List<GoalCheck>> checkSmallGoal(SmallGoal goal, BigGoal big);

  /// The AI checks of a big goal. A checker that does not check big goals returns none.
  Future<List<GoalCheck>> checkBigGoal(BigGoal big) async => const [];
}

/// The AI checks of [big], or none when [on] is false or no [checker] is set (D13).
Future<List<GoalCheck>> aiBigGoalChecks(BigGoal big,
    {AiGoalChecker? checker, bool on = kAiGoalChecksOn}) async {
  if (!on || checker == null) return const [];
  return checker.checkBigGoal(big);
}

/// The AI checks of [goal], or none when [on] is false or no [checker] is set (D13).
Future<List<GoalCheck>> aiGoalChecks(SmallGoal goal, BigGoal big,
    {AiGoalChecker? checker, bool on = kAiGoalChecksOn}) async {
  if (!on || checker == null) return const [];
  return checker.checkSmallGoal(goal, big);
}
