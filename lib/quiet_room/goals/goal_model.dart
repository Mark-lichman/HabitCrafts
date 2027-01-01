// The goal model (plan docs/plans/2026-11-30-learning-mastery-build.md, Task 23; spec
// docs/learning-and-mastery-pathways.md, "Goal skills", "Good goals" and "Points").
//
// Pure Dart: no Flutter, no Firebase, no clock. Every date is a local day number
// (local_day.dart), so the model compares days the same way the study record does.
//
// - A big goal ([BigGoal]) holds the why, the end state with its due day, the weekly check-in
//   day, a required if-then and a status, and an optional pace: days a week of practice and a size
//   estimate (plan 2026-12-09 starter tree, Task 6). Pausing or dropping is a normal choice.
//   A big goal may support another big goal ([BigGoal.supportsGoalId], plan 2026-12-11
//   onboarding, Task 10, #394): the goal at the top of a chain of such links is a north star.
//   [supportChoices] lists the goals one may support without closing a cycle.
// - A small goal ([SmallGoal]) is a goal skill: a can-do with its items (the tools), a gate of
//   other skills that must be done first, the core skills it builds (its roots), an end day, a
//   milestone day, a key phrase, 3 success questions, an optional if-then, and the judge of each
//   measure.
// - A self-assessment ([SelfAssessment]) is the one-tap completion check of a small goal.
// - [skillStatus] says whether a small goal is locked, growing, ready or done.
// - [goalItemState] is the one read of a skill or goal item's mastery state (plan
//   2026-12-30-lesson-end-and-fixes, Task 2.1, #673, PIN-2, PIN-7): a word the lessons merged
//   into another ([MergedWords]) reads that word's state.
// - [pointsForGoal] and [pointsAcrossGoals] apply the points rules: a unit counts once across
//   goals, items Mastered before a goal began do not count for it, an item counts on the day it
//   reaches Mastered and a can-do on the day its skill is done.
//
// Unknown values: a status, judge, measure kind, core skill or answer that a later build writes
// reads as an `unknown` member (or, for a core skill, is set aside) and never throws. The raw
// name is kept and written back unchanged by `toMap`.

/// The 3 yes or not-yet success questions every small goal carries.
const int kSuccessQuestionCount = 3;

/// The 5 core skills a small goal builds (its roots).
enum CoreSkill {
  words,
  kanji,
  grammar,
  listening,
  conversation;

  /// The skill named [name], or null for a name no skill has. Never throws.
  static CoreSkill? fromWire(Object? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// Where a goal stands. [complete] is the whole big goal marked done (any time, spec "Goal
/// skills" rules). [unknown] is a status a later build writes.
enum GoalStatus {
  active,
  paused,
  dropped,
  complete,
  unknown;

  /// The status named [name], or [unknown]. Never throws.
  static GoalStatus fromWire(Object? name) => values
      .firstWhere((s) => s != unknown && s.name == name, orElse: () => unknown);
}

/// Who judges a measure: the app, the learner, a tutor or a friend.
enum MeasureJudge {
  app,
  learner,
  tutor,
  friend,
  unknown;

  /// The judge named [name], or [unknown]. Never throws.
  static MeasureJudge fromWire(Object? name) => values
      .firstWhere((j) => j != unknown && j.name == name, orElse: () => unknown);
}

/// The two measures of a small goal: [learning] (its items past Learning) and [realWorld] (the
/// milestone, with every success question answered yes).
enum MeasureKind {
  learning,
  realWorld,
  unknown;

  /// The kind named [name], or [unknown]. Never throws.
  static MeasureKind fromWire(Object? name) => values
      .firstWhere((k) => k != unknown && k.name == name, orElse: () => unknown);
}

/// One answer to a success question.
enum SuccessAnswer {
  yes,
  notYet,
  unknown;

  /// The answer named [name], or [unknown]. Never throws.
  static SuccessAnswer fromWire(Object? name) => values
      .firstWhere((a) => a != unknown && a.name == name, orElse: () => unknown);
}

/// "How much help did you need?"
enum HelpLevel {
  none,
  aLittle,
  aLot,
  unknown;

  /// The level named [name], or [unknown]. Never throws.
  static HelpLevel fromWire(Object? name) => values
      .firstWhere((h) => h != unknown && h.name == name, orElse: () => unknown);
}

/// "How much English did you use?" A trend on the big goal, never a gate.
enum EnglishLevel {
  none,
  aLittle,
  aLot,
  unknown;

  /// The level named [name], or [unknown]. Never throws.
  static EnglishLevel fromWire(Object? name) => values
      .firstWhere((e) => e != unknown && e.name == name, orElse: () => unknown);
}

/// The status of one small goal on the tree.
enum SkillStatus {
  /// A gate skill is not done yet.
  locked,

  /// Some item is still in Learning.
  growing,

  /// Every item has left Learning, so "I did it" can open.
  ready,

  /// The learner marked it done in the self-assessment.
  done,
}

String _str(Object? v) => v is String ? v : '';
int _int(Object? v, [int fallback = 0]) => v is int ? v : fallback;
int? _intOrNull(Object? v) => v is int ? v : null;

/// [v] as a non-empty string, else null.
String? _idOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;

/// Marks a `copyWith` argument the caller left out, so null can still clear a field.
const Object _unset = Object();
List<String> _strings(Object? v) =>
    v is List ? [for (final e in v) _str(e)] : const <String>[];

/// [v] as a string-keyed map, or null if it is not a map. A map read from Firestore or JSON may
/// not carry the type `Map<String, dynamic>`, so a nested map is copied, never type-tested.
Map<String, dynamic>? _map(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': e.value} : null;

/// "If [cue], then I will [action]."
class IfThen {
  const IfThen({required this.cue, required this.action});

  factory IfThen.fromMap(Map<String, dynamic> m) =>
      IfThen(cue: _str(m['cue']), action: _str(m['action']));

  final String cue;
  final String action;

  /// The plan as one sentence.
  String get sentence => 'If $cue, then I will $action.';

  Map<String, dynamic> toMap() => {'cue': cue, 'action': action};
}

/// One measure of a small goal and who judges it.
class Measure {
  const Measure({
    required this.kind,
    required this.judge,
    required this.description,
    this.rawKind,
    this.rawJudge,
  });

  factory Measure.fromMap(Map<String, dynamic> m) {
    final kind = MeasureKind.fromWire(m['kind']);
    final judge = MeasureJudge.fromWire(m['judge']);
    return Measure(
      kind: kind,
      judge: judge,
      description: _str(m['description']),
      rawKind: kind == MeasureKind.unknown ? _str(m['kind']) : null,
      rawJudge: judge == MeasureJudge.unknown ? _str(m['judge']) : null,
    );
  }

  /// The app judges the learning measure: the goal's items past Learning, which the learner
  /// reads as "grown".
  static const Measure learningByApp = Measure(
      kind: MeasureKind.learning,
      judge: MeasureJudge.app,
      description: 'Its words and grammar grown');

  /// The learner judges the real-world measure: the milestone, all 3 success questions "yes".
  static const Measure milestoneByLearner = Measure(
      kind: MeasureKind.realWorld,
      judge: MeasureJudge.learner,
      description: 'The milestone, with all 3 success questions answered yes');

  final MeasureKind kind;
  final MeasureJudge judge;
  final String description;

  /// The wire names of an unknown kind or judge, written back unchanged.
  final String? rawKind;
  final String? rawJudge;

  Map<String, dynamic> toMap() => {
        'kind': rawKind ?? kind.name,
        'judge': rawJudge ?? judge.name,
        'description': description,
      };
}

/// The big goal, for example coffee with Takako-san.
class BigGoal {
  const BigGoal({
    required this.id,
    required this.why,
    required this.endState,
    required this.startDay,
    required this.dueDay,
    required this.checkInWeekday,
    required this.ifThen,
    this.status = GoalStatus.active,
    this.rawStatus,
    this.practiceDaysPerWeek,
    this.sizeEstimate,
    this.supportsGoalId,
  });

  factory BigGoal.fromMap(Map<String, dynamic> m) {
    final status = GoalStatus.fromWire(m['status']);
    final ifThen = _map(m['ifThen']);
    return BigGoal(
      practiceDaysPerWeek: _intOrNull(m['practiceDaysPerWeek']),
      sizeEstimate: _intOrNull(m['sizeEstimate']),
      supportsGoalId: _idOrNull(m['supportsGoalId']),
      id: _str(m['id']),
      why: _str(m['why']),
      endState: _str(m['endState']),
      startDay: _int(m['startDay']),
      dueDay: _int(m['dueDay']),
      checkInWeekday: _int(m['checkInWeekday'], DateTime.sunday),
      ifThen: ifThen != null
          ? IfThen.fromMap(ifThen)
          : const IfThen(cue: '', action: ''),
      status: status,
      rawStatus: status == GoalStatus.unknown ? _str(m['status']) : null,
    );
  }

  final String id;

  /// The learner's own reason (check C1).
  final String why;

  /// The observable result (check C3), due on [dueDay].
  final String endState;

  /// The local day the goal began. Items Mastered before it do not count for it.
  final int startDay;
  final int dueDay;

  /// The weekly check-in day, [DateTime.monday] to [DateTime.sunday] (check C7).
  final int checkInWeekday;

  /// Required on a big goal (check C6).
  final IfThen ifThen;
  final GoalStatus status;

  /// The wire name of an unknown status, written back unchanged.
  final String? rawStatus;

  /// The pace the learner set: days a week of practice, or null when the goal has none (plan
  /// 2026-12-09 starter tree, Task 6, O1). A goal an older build wrote has none. The stored key
  /// was `lessonsPerWeek` before plan 2026-12-16, Task 14, and is read with no fallback:
  /// tool/migrate_practice_days.mjs moves a stored goal to the new key.
  final int? practiceDaysPerWeek;

  /// About how many new words and grammar the learner expects the goal to take, or null.
  final int? sizeEstimate;

  /// The id of the big goal this goal supports, or null when it supports none (plan
  /// 2026-12-11 onboarding, Task 10, #394). A goal an older build wrote has none.
  final String? supportsGoalId;

  /// A copy with the fields given. [supportsGoalId] left out keeps the link, and null clears
  /// it.
  BigGoal copyWith({
    String? why,
    String? endState,
    int? dueDay,
    int? checkInWeekday,
    IfThen? ifThen,
    GoalStatus? status,
    Object? supportsGoalId = _unset,
  }) =>
      BigGoal(
        id: id,
        why: why ?? this.why,
        endState: endState ?? this.endState,
        startDay: startDay,
        dueDay: dueDay ?? this.dueDay,
        checkInWeekday: checkInWeekday ?? this.checkInWeekday,
        ifThen: ifThen ?? this.ifThen,
        status: status ?? this.status,
        rawStatus: status == null ? rawStatus : null,
        practiceDaysPerWeek: practiceDaysPerWeek,
        sizeEstimate: sizeEstimate,
        supportsGoalId: identical(supportsGoalId, _unset)
            ? this.supportsGoalId
            : supportsGoalId as String?,
      );

  /// The wire map. A null pace field or a null [supportsGoalId] is left out, so a goal with
  /// neither writes the same keys an older build wrote.
  Map<String, dynamic> toMap() => {
        'id': id,
        'why': why,
        'endState': endState,
        'startDay': startDay,
        'dueDay': dueDay,
        'checkInWeekday': checkInWeekday,
        'ifThen': ifThen.toMap(),
        'status': rawStatus ?? status.name,
        if (practiceDaysPerWeek != null)
          'practiceDaysPerWeek': practiceDaysPerWeek,
        if (sizeEstimate != null) 'sizeEstimate': sizeEstimate,
        if (supportsGoalId != null) 'supportsGoalId': supportsGoalId,
      };
}

/// The goal in [goals] that [goal] supports, or null when it names none, names itself or names
/// a goal not in [goals].
BigGoal? supportedGoalOf(BigGoal goal, Iterable<BigGoal> goals) {
  final id = goal.supportsGoalId;
  if (id == null || id == goal.id) return null;
  return goals.where((g) => g.id == id).firstOrNull;
}

/// Whether [goalId] supporting [targetId] would close a cycle: [targetId] is [goalId], or
/// [goalId] sits up [targetId]'s chain of supported goals. A cycle already in [goals] (a broken
/// save) ends the walk, so it never loops.
bool supportWouldCycle(
    String goalId, String targetId, Iterable<BigGoal> goals) {
  final byId = {for (final g in goals) g.id: g};
  final seen = <String>{};
  String? at = targetId;
  while (at != null && seen.add(at)) {
    if (at == goalId) return true;
    at = byId[at]?.supportsGoalId;
  }
  return false;
}

/// The goals in [goals] that goal [goalId] may support, due first (ties by id): every other
/// goal, less any that would close a cycle ([supportWouldCycle]). Null [goalId] is a new goal,
/// which no goal supports yet, so it may support any goal.
List<BigGoal> supportChoices(String? goalId, Iterable<BigGoal> goals) => [
      for (final g in goals)
        if (goalId == null || !supportWouldCycle(goalId, g.id, goals)) g
    ]..sort((a, b) {
        final byDue = a.dueDay.compareTo(b.dueDay);
        return byDue != 0 ? byDue : a.id.compareTo(b.id);
      });

/// A small goal: one goal skill under a big goal.
class SmallGoal {
  const SmallGoal({
    required this.id,
    required this.bigGoalId,
    required this.canDo,
    required this.itemIds,
    required this.startDay,
    required this.endDay,
    required this.milestoneDay,
    required this.keyPhrase,
    required this.successQuestions,
    this.gate = const [],
    this.roots = const {},
    this.ifThen,
    this.measures = const [Measure.learningByApp, Measure.milestoneByLearner],
    this.status = GoalStatus.active,
    this.doneDay,
    this.rawStatus,
    this.unknownRoots = const [],
  });

  factory SmallGoal.fromMap(Map<String, dynamic> m) {
    final status = GoalStatus.fromWire(m['status']);
    final roots = <CoreSkill>{};
    final unknownRoots = <String>[];
    for (final name in _strings(m['roots'])) {
      final skill = CoreSkill.fromWire(name);
      skill == null ? unknownRoots.add(name) : roots.add(skill);
    }
    final ifThen = _map(m['ifThen']);
    final measures = m['measures'];
    return SmallGoal(
      id: _str(m['id']),
      bigGoalId: _str(m['bigGoalId']),
      canDo: _str(m['canDo']),
      itemIds: _strings(m['itemIds']),
      gate: _strings(m['gate']),
      roots: roots,
      unknownRoots: unknownRoots,
      startDay: _int(m['startDay']),
      endDay: _int(m['endDay']),
      milestoneDay: _int(m['milestoneDay']),
      keyPhrase: _str(m['keyPhrase']),
      successQuestions: _strings(m['successQuestions']),
      ifThen: ifThen != null ? IfThen.fromMap(ifThen) : null,
      measures: measures is List
          ? [
              for (final e in measures)
                if (_map(e) case final row?) Measure.fromMap(row)
            ]
          : const [Measure.learningByApp, Measure.milestoneByLearner],
      status: status,
      rawStatus: status == GoalStatus.unknown ? _str(m['status']) : null,
      doneDay: _intOrNull(m['doneDay']),
    );
  }

  final String id;

  /// The big goal this skill serves.
  final String bigGoalId;

  /// "I can [action] about [topic] with [person], [condition]."
  final String canDo;

  /// The tools: the item ids of its words and grammar.
  final List<String> itemIds;

  /// The ids of the small goals that must be done before this one opens.
  final List<String> gate;

  /// The core skills this goal skill builds.
  final Set<CoreSkill> roots;

  /// Root names this build does not know, written back unchanged.
  final List<String> unknownRoots;

  final int startDay;

  /// The end day. For an exam, the exam date (D11).
  final int endDay;

  /// The dated real-world milestone (check C5).
  final int milestoneDay;

  /// The line the learner plans to say. The celebration quotes it.
  final String keyPhrase;

  /// [kSuccessQuestionCount] yes or no "Did I…?" questions.
  final List<String> successQuestions;

  /// Optional on a small goal.
  final IfThen? ifThen;
  final List<Measure> measures;
  final GoalStatus status;

  /// The local day the learner marked the skill done, or null.
  final int? doneDay;

  /// The wire name of an unknown status, written back unchanged.
  final String? rawStatus;

  bool get isDone => doneDay != null;

  SmallGoal copyWith({
    String? canDo,
    List<String>? itemIds,
    List<String>? gate,
    int? endDay,
    int? milestoneDay,
    String? keyPhrase,
    List<String>? successQuestions,
    IfThen? ifThen,
    List<Measure>? measures,
    GoalStatus? status,
    int? doneDay,
  }) =>
      SmallGoal(
        id: id,
        bigGoalId: bigGoalId,
        canDo: canDo ?? this.canDo,
        itemIds: itemIds ?? this.itemIds,
        gate: gate ?? this.gate,
        roots: roots,
        unknownRoots: unknownRoots,
        startDay: startDay,
        endDay: endDay ?? this.endDay,
        milestoneDay: milestoneDay ?? this.milestoneDay,
        keyPhrase: keyPhrase ?? this.keyPhrase,
        successQuestions: successQuestions ?? this.successQuestions,
        ifThen: ifThen ?? this.ifThen,
        measures: measures ?? this.measures,
        status: status ?? this.status,
        rawStatus: status == null ? rawStatus : null,
        doneDay: doneDay ?? this.doneDay,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'bigGoalId': bigGoalId,
        'canDo': canDo,
        'itemIds': [...itemIds],
        'gate': [...gate],
        'roots': [
          for (final s in CoreSkill.values)
            if (roots.contains(s)) s.name,
          ...unknownRoots,
        ],
        'startDay': startDay,
        'endDay': endDay,
        'milestoneDay': milestoneDay,
        'keyPhrase': keyPhrase,
        'successQuestions': [...successQuestions],
        if (ifThen != null) 'ifThen': ifThen!.toMap(),
        'measures': [for (final m in measures) m.toMap()],
        'status': rawStatus ?? status.name,
        if (doneDay != null) 'doneDay': doneDay,
      };
}

/// The completion self-assessment of one small goal. Every answer is one tap.
class SelfAssessment {
  const SelfAssessment({
    required this.smallGoalId,
    required this.day,
    required this.answers,
    required this.help,
    required this.english,
    required this.feeling,
    this.rawAnswers,
    this.rawHelp,
    this.rawEnglish,
  });

  factory SelfAssessment.fromMap(Map<String, dynamic> m) {
    final names = _strings(m['answers']);
    final answers = [for (final n in names) SuccessAnswer.fromWire(n)];
    final help = HelpLevel.fromWire(m['help']);
    final english = EnglishLevel.fromWire(m['english']);
    return SelfAssessment(
      smallGoalId: _str(m['smallGoalId']),
      day: _int(m['day']),
      answers: answers,
      help: help,
      english: english,
      feeling: _str(m['feeling']),
      rawAnswers: answers.contains(SuccessAnswer.unknown) ? names : null,
      rawHelp: help == HelpLevel.unknown ? _str(m['help']) : null,
      rawEnglish: english == EnglishLevel.unknown ? _str(m['english']) : null,
    );
  }

  final String smallGoalId;
  final int day;

  /// One answer per success question, in order.
  final List<SuccessAnswer> answers;
  final HelpLevel help;
  final EnglishLevel english;

  /// One feeling word, from the starter list or the learner's own.
  final String feeling;

  /// Wire names kept when a value is unknown, written back unchanged.
  final List<String>? rawAnswers;
  final String? rawHelp;
  final String? rawEnglish;

  Map<String, dynamic> toMap() => {
        'smallGoalId': smallGoalId,
        'day': day,
        'answers': rawAnswers ?? [for (final a in answers) a.name],
        'help': rawHelp ?? help.name,
        'english': rawEnglish ?? english.name,
        'feeling': feeling,
      };
}

/// The skill name in a goal line: the can-do with its closing period trimmed. A can-do is a
/// full sentence, and the model has no short skill name (PIN-5). Pure.
String skillNameOf(String canDo) {
  final s = canDo.trim();
  return s.endsWith('.') ? s.substring(0, s.length - 1).trimRight() : s;
}

/// The gate skills of [goal] that are not done yet. A gate id that names no small goal in
/// [goals] stays shut.
List<String> openGates(SmallGoal goal, Iterable<SmallGoal> goals) {
  final done = {
    for (final g in goals)
      if (g.isDone) g.id
  };
  return [
    for (final id in goal.gate)
      if (!done.contains(id)) id
  ];
}

/// The words the lessons merged into another word of their sheet, each id to its partner's id
/// (`mergedWordsOf`, lesson_builder.dart). No lesson teaches a merged-away id.
typedef MergedWords = Map<String, String>;

/// The state of the skill or goal item [itemId] in [mastery]: the one alias lookup (#673). A
/// merged-away id in [mergedWords] reads its partner's state, so a word grows for both ids at
/// once. Any other id reads its own. Null is an item not met. Nothing stored changes. Pure.
///
/// Every reader that judges a skill or goal item's state reads it here (PIN-7). A function
/// that takes a `leftLearning` test expects one built over it (`leftLearningIn`,
/// goal_tree_widget.dart). [S] is the `MasteryState` of mastery_rule.dart, which this model
/// does not import.
S? goalItemState<S>(
        String itemId, Map<String, S> mastery, MergedWords mergedWords) =>
    mastery[mergedWords[itemId] ?? itemId];

/// How many of [goal]'s items have left Learning: the length of its bar on the tree.
int itemsPastLearning(SmallGoal goal,
        {required bool Function(String itemId) leftLearning}) =>
    goal.itemIds.where(leftLearning).length;

/// The status of [goal] among [goals]. [leftLearning] says whether an item has left Learning
/// (waiting for a surprise check, or Mastered), read through [goalItemState]. An item the
/// learner has not met is still in Learning for this purpose.
SkillStatus skillStatus(
  SmallGoal goal,
  Iterable<SmallGoal> goals, {
  required bool Function(String itemId) leftLearning,
}) {
  if (goal.isDone) return SkillStatus.done;
  if (openGates(goal, goals).isNotEmpty) return SkillStatus.locked;
  return goal.itemIds.every(leftLearning)
      ? SkillStatus.ready
      : SkillStatus.growing;
}

/// What a point is: an item (word, kanji or pattern) or a can-do.
enum PointKind { item, canDo }

/// One point: one thing proven, on the local day it counted.
class Point {
  const Point({required this.unit, required this.day, required this.kind});

  /// The item id, or `can-do:<small goal id>` for a can-do.
  final String unit;
  final int day;
  final PointKind kind;

  @override
  bool operator ==(Object other) =>
      other is Point &&
      other.unit == unit &&
      other.day == day &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(unit, day, kind);

  @override
  String toString() => 'Point($unit day $day ${kind.name})';
}

/// The unit id of the can-do of small goal [smallGoalId].
String canDoUnit(String smallGoalId) => 'can-do:$smallGoalId';

/// The points [big] earned through its small goals in [smallGoals]. [masteredOn] maps an item
/// id to the local day it first reached Mastered.
///
/// An item counts on the day it reached Mastered, and only if that day is not before
/// [BigGoal.startDay]: an item known before the goal began does not count for it. A can-do counts
/// on the day its skill was done. Each unit counts once, in the order the small goals list them.
List<Point> pointsForGoal(
  BigGoal big,
  Iterable<SmallGoal> smallGoals, {
  required Map<String, int> masteredOn,
}) {
  final points = <String, Point>{};
  for (final s in smallGoals) {
    if (s.bigGoalId != big.id) continue;
    for (final id in s.itemIds) {
      final day = masteredOn[id];
      if (day == null || day < big.startDay) continue;
      points.putIfAbsent(
          id, () => Point(unit: id, day: day, kind: PointKind.item));
    }
    final done = s.doneDay;
    if (done != null) {
      final unit = canDoUnit(s.id);
      points.putIfAbsent(
          unit, () => Point(unit: unit, day: done, kind: PointKind.canDo));
    }
  }
  return points.values.toList();
}

/// The items of [big]'s small goals still waiting for Mastered: not Mastered, and not known
/// before the goal began. Each once, in the order the small goals list them.
List<String> waitingUnits(
  BigGoal big,
  Iterable<SmallGoal> smallGoals, {
  required Map<String, int> masteredOn,
}) {
  final waiting = <String>{};
  for (final s in smallGoals) {
    if (s.bigGoalId != big.id) continue;
    for (final id in s.itemIds) {
      if (!masteredOn.containsKey(id)) waiting.add(id);
    }
  }
  return waiting.toList();
}

/// Every point earned across [bigGoals]: a unit that sits in two goals counts once, on the
/// earliest day it counted for any of them.
List<Point> pointsAcrossGoals(
  Iterable<BigGoal> bigGoals,
  Iterable<SmallGoal> smallGoals, {
  required Map<String, int> masteredOn,
}) {
  final points = <String, Point>{};
  for (final big in bigGoals) {
    for (final p in pointsForGoal(big, smallGoals, masteredOn: masteredOn)) {
      final seen = points[p.unit];
      if (seen == null || p.day < seen.day) points[p.unit] = p;
    }
  }
  return points.values.toList();
}
