// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The onboarding goal steps (plan 2026-12-11-onboarding, Task 15, D1, D4, D5, End states 5 and
// 6). They follow the level step (onboarding_widget.dart) and come in this order:
//   * north star: the big goal, why it matters, and when. It saves a big goal that supports
//     none ([kOnboardingNorthStarId]);
//   * goal: a first goal on the way to it, when, and how many days a week. It saves a big goal
//     that supports the north star ([BigGoal.supportsGoalId], Task 10), with the north star's
//     reason and the pace ([kOnboardingFirstGoalId]);
//   * habit: "Your habit", "After I …, I will …" (D5). It saves the habit in `ifThen` on the
//     first goal and on the north star. The cue keeps its "I", so an older build's "If …, then
//     I will …" reads as a sentence ([habitIfThen]);
//   * tree: the learner picks a shape, and the step runs the starter tree ([proposeStarterTree])
//     over the account's course, which holds the material the learner chose. Save goes through
//     the starter tree screen's save path: [starterSmallGoals], then one batch
//     ([GoalStore.saveSmallGoals]). A first goal that already has open skills shows its tree as
//     saved and saves nothing again.
// Then the onboarding moves to the first day step ([kOnboardingStepFirstDay], Task 16).
//
// Each goal has a fixed id, so a step saved twice (a Back, a restart, a second device) updates
// the same goal, and a step that opens again fills in what the learner saved. A skill of the
// tree saves as `onboarding-<skill key>` ([onboardingSkillId]) for the same reason. Each step
// saves its goals first, then the next step to the onboarding document. A failed goal save
// keeps the step on screen, saves no step, and says why.
//
// Plain words (D4): no line here says kana or names a test level. A can-do the
// starter tree writes with the word for the Japanese letters reads "Japanese letters" here
// ([onboardingPlain]).

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/big_goal_widget.dart' show QrChoice;
import '/quiet_room/goals/goal_checks.dart' show kDefaultPracticeDaysPerWeek;
import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_setup_widget.dart' show dayLabel;
import '/quiet_room/goals/goal_source.dart'
    show GoalSnapshot, GoalSource, sharedGoalSource;
import '/quiet_room/goals/goal_store.dart';
import '/quiet_room/goals/goal_tree_widget.dart' show leftLearning;
import '/quiet_room/goals/starter_tree.dart';
import '/quiet_room/goals/starter_tree_widget.dart'
    show openSkillsOfGoal, starterSmallGoals;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'material_step.dart' show OnboardingChoiceCard, kTryAgainLabel;
import 'onboarding_state.dart';
import 'onboarding_widget.dart';

/// The step after the north star: the first goal.
const String kOnboardingStepGoal = 'goal';

/// The step after the first goal: the habit.
const String kOnboardingStepHabit = 'habit';

/// The step after the habit: the starter tree.
const String kOnboardingStepTree = 'tree';

/// The step after the tree: the first practice (Task 16).
const String kOnboardingStepFirstDay = 'firstDay';

/// The north star's goal id.
const String kOnboardingNorthStarId = 'onboarding-north-star';

/// The first goal's id. It supports the north star.
const String kOnboardingFirstGoalId = 'onboarding-first-goal';

const String kNorthStarTitle = 'Your big goal';
const String kFirstGoalTitle = 'A first goal on the way';
const String kHabitLabel = 'Your habit';
const String kTreeTitle = 'Your tree';
const String kGoalStepNextLabel = 'Next';
const String kTreeSaveLabel = 'Save my tree';
const String kTreeOtherShapeLabel = 'Pick another shape';
const String kTreeContinueLabel = 'Continue';

/// Shown when the goal step opens before a north star is saved.
const String kNoNorthStarLine = 'Set your big goal first.';

/// Shown when the habit or tree step opens before a first goal is saved.
const String kNoFirstGoalLine = 'Set your first goal first.';

/// Shown when the first goal already has its tree.
const String kTreeSavedLine =
    'Your tree is saved. You can change it later on the Goals tab.';

/// Shown when the shape proposes no skill.
const String kTreeEmptyLine =
    'This shape has nothing to add for what you study. Pick another shape.';

/// The reason a failed goal save carries to the crash reporter.
const String kGoalStepSaveFailedReason = 'onboarding: goal step save failed';

/// The reason a failed goal load carries to the crash reporter.
const String kGoalStepLoadFailedReason = 'onboarding: goal step load failed';

/// The north star's due dates, in weeks from today.
const List<(int, String)> kNorthStarDueWeeks = [
  (26, 'In 6 months'),
  (52, 'In a year'),
  (104, 'In 2 years'),
];

/// The first goal's due dates, in weeks from today.
const List<(int, String)> kFirstGoalDueWeeks = [
  (4, 'In a month'),
  (8, 'In 2 months'),
  (12, 'In 3 months'),
];

/// The practice days a week the goal step offers.
const List<int> kOnboardingPaces = [3, 5, 7];

/// What each shape builds, in plain words (D4).
String onboardingTemplateLine(StarterTemplate t) => switch (t) {
      StarterTemplate.talkWithAPerson =>
        'Topics to chat about first, then a story, then advice.',
      StarterTemplate.readABook =>
        'Read the words and grammar of each lesson in order.',
      StarterTemplate.passAnExam =>
        'The words and grammar of the later lessons, and listening.',
      StarterTemplate.everydayTalk =>
        'The words of each lesson, each said out loud.',
    };

/// [text] in plain words (D4): the word for the Japanese letters reads "Japanese letters".
String onboardingPlain(String text) => text.replaceAll(
    RegExp(r'\bkana\b', caseSensitive: false), 'Japanese letters');

/// The small goal id of a skill the tree step saves.
String onboardingSkillId(StarterSkill skill) => 'onboarding-${skill.key}';

String _trimEnd(String text) {
  var t = text.trim();
  while (t.endsWith('.')) {
    t = t.substring(0, t.length - 1).trim();
  }
  return t;
}

String _dropLead(String text, String lead) =>
    text.toLowerCase().startsWith(lead) ? text.substring(lead.length) : text;

/// The habit "After I [after], I will [will]" as the if-then a big goal saves (D5). The cue
/// keeps its "I", so the if-then's own sentence reads "If I …, then I will …". An "After I" or
/// "I" the learner typed is not doubled, nor an "I will". Pure.
IfThen habitIfThen({required String after, required String will}) {
  final a = _dropLead(_dropLead(_trimEnd(after), 'after '), 'i ').trim();
  final w = _dropLead(_trimEnd(will), 'i will ').trim();
  return IfThen(cue: a.isEmpty ? '' : 'I $a', action: w);
}

/// The "After I" part of [ifThen]: its cue without the leading "I". Pure.
String habitAfterOf(IfThen ifThen) => _dropLead(ifThen.cue.trim(), 'i ');

/// [ifThen] as the habit reads: "After I …, I will …." (D5). Pure.
String habitSentence(IfThen ifThen) =>
    'After I ${habitAfterOf(ifThen)}, I will ${ifThen.action}.';

/// [state] at [step], with the other fields kept.
OnboardingState onboardingAt(OnboardingState state, String step) =>
    OnboardingState(
      step: step,
      material: state.material,
      sampleId: state.sampleId,
      level: state.level,
      done: state.done,
    );

/// What the goal steps read and write.
class OnboardingGoalDeps {
  const OnboardingGoalDeps({
    required this.goals,
    required this.catalog,
    required this.jpStore,
    this.clock = const SystemClock(),
  });

  /// The account's goals. A save needs the goal store of a signed-in account.
  final GoalSource goals;

  /// The account's course, with the material the learner chose.
  final Future<ItemCatalog> Function() catalog;

  /// The study store, for the items that have left Learning.
  final Future<JpStore> Function() jpStore;
  final Clock clock;

  /// The goal store to save to. Throws when [goals] is not one, as when no one is signed in.
  GoalStore get store {
    final g = goals;
    if (g is! GoalStore) throw StateError('Sign in to save a goal.');
    return g;
  }
}

/// The goal steps by step name, for [OnboardingWidget.laterSteps]. [deps] is read each time a
/// step opens.
Map<String, OnboardingStepBuilder> onboardingGoalSteps(
        OnboardingGoalDeps Function() deps) =>
    {
      kOnboardingStepNorthStar: (context, state, save) => NorthStarStep(
          key: const ValueKey('onboarding-north-star'),
          deps: deps(),
          state: state,
          save: save),
      kOnboardingStepGoal: (context, state, save) => FirstGoalStep(
          key: const ValueKey('onboarding-goal'),
          deps: deps(),
          state: state,
          save: save),
      kOnboardingStepHabit: (context, state, save) => HabitStep(
          key: const ValueKey('onboarding-habit'),
          deps: deps(),
          state: state,
          save: save),
      kOnboardingStepTree: (context, state, save) => TreeStep(
          key: const ValueKey('onboarding-tree'),
          deps: deps(),
          state: state,
          save: save),
    };

/// The goal steps of the signed-in account: its goal source ([sharedGoalSource]), course and
/// study store. Firebase is reached only when a step opens.
Map<String, OnboardingStepBuilder> firebaseOnboardingGoalSteps() =>
    onboardingGoalSteps(() => OnboardingGoalDeps(
          goals: sharedGoalSource(),
          catalog: ItemCatalog.load,
          jpStore: () => sharedJpStore(),
        ));

/// One goal step: its goals, its next step and its save.
abstract class _GoalStep extends StatefulWidget {
  const _GoalStep(
      {super.key, required this.deps, required this.state, required this.save});

  final OnboardingGoalDeps deps;
  final OnboardingState state;

  /// Saves the next onboarding state and shows its step.
  final Future<bool> Function(OnboardingState next) save;
}

abstract class _GoalStepState<W extends _GoalStep> extends State<W> {
  GoalSnapshot? _goals;
  bool _loadFailed = false;
  bool _busy = false;
  bool _saveFailed = false;

  int get today => widget.deps.clock.today();

  BigGoal? goal(String id) =>
      _goals?.bigGoals.where((g) => g.id == id).firstOrNull;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final goals = await widget.deps.goals.load();
      await loaded(goals);
      if (!mounted) return;
      setState(() => _goals = goals);
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalStepLoadFailedReason);
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Fills in the step from the saved goals, before it shows.
  Future<void> loaded(GoalSnapshot goals);

  /// Runs [write], then saves [step] as the next step. A failed [write] saves no step.
  Future<void> advance(Future<void> Function() write, String step) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      await write();
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalStepSaveFailedReason);
      if (mounted) {
        setState(() {
          _busy = false;
          _saveFailed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    await widget.save(onboardingAt(widget.state, step));
    if (mounted) setState(() => _busy = false);
  }

  /// Saves [step] with no goal write.
  Future<void> moveTo(String step) => advance(() async {}, step);

  Widget body(QuietRoomTokens t);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    if (_loadFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(kOnboardingLoadFailedLine, style: qrText(t, color: t.clay600)),
          const SizedBox(height: QuietRoomMetrics.space12),
          QrSecondaryButton(
            label: kTryAgainLabel,
            onPressed: () {
              setState(() => _loadFailed = false);
              _load();
            },
          ),
        ],
      );
    }
    if (_goals == null) return const SizedBox(height: QuietRoomMetrics.space48);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body(t),
        if (_saveFailed) ...[
          const SizedBox(height: QuietRoomMetrics.space16),
          Text(kOnboardingSaveFailedLine, style: qrText(t, color: t.clay600)),
        ],
      ],
    );
  }

  Widget field(TextEditingController c, String key, String label,
          {String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space12),
        child: TextField(
          key: ValueKey(key),
          controller: c,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Widget label(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(
            top: QuietRoomMetrics.space8, bottom: QuietRoomMetrics.space8),
        child: Text(text,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
      );

  Widget back(String step) => Align(
        alignment: Alignment.centerLeft,
        child: QrQuietLink(
          label: kOnboardingBackLabel,
          onPressed: _busy ? null : () => moveTo(step),
        ),
      );

  /// A step that cannot open yet: [line], and Back to [step].
  Widget missing(QuietRoomTokens t, String line, String step) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line, style: qrText(t, size: 16)),
          const SizedBox(height: QuietRoomMetrics.space16),
          back(step),
        ],
      );
}

/// The north star step: the big goal, why it matters, and when.
class NorthStarStep extends _GoalStep {
  const NorthStarStep(
      {super.key,
      required super.deps,
      required super.state,
      required super.save});

  @override
  State<NorthStarStep> createState() => _NorthStarStepState();
}

class _NorthStarStepState extends _GoalStepState<NorthStarStep> {
  final _goal = TextEditingController();
  final _why = TextEditingController();
  int? _dueDay;

  @override
  void dispose() {
    _goal.dispose();
    _why.dispose();
    super.dispose();
  }

  @override
  Future<void> loaded(GoalSnapshot goals) async {
    final star =
        goals.bigGoals.where((g) => g.id == kOnboardingNorthStarId).firstOrNull;
    if (star == null) return;
    _goal.text = star.endState;
    _why.text = star.why;
    _dueDay = star.dueDay;
  }

  bool get _ready =>
      _goal.text.trim().isNotEmpty &&
      _why.text.trim().isNotEmpty &&
      _dueDay != null;

  Future<void> _next() => advance(() {
        final old = goal(kOnboardingNorthStarId);
        final endState = _goal.text.trim();
        final why = _why.text.trim();
        final star = old == null
            ? BigGoal(
                id: kOnboardingNorthStarId,
                why: why,
                endState: endState,
                startDay: today,
                dueDay: _dueDay!,
                checkInWeekday: DateTime.sunday,
                ifThen: const IfThen(cue: '', action: ''),
              )
            : old.copyWith(why: why, endState: endState, dueDay: _dueDay);
        return widget.deps.store.saveBigGoal(star);
      }, kOnboardingStepGoal);

  @override
  Widget body(QuietRoomTokens t) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrHeading(kNorthStarTitle),
          const SizedBox(height: QuietRoomMetrics.space8),
          Text(
            'The big thing you want to do in Japanese. Every goal you set '
            'will lead to it.',
            style: qrText(t, color: t.inkMuted),
          ),
          const SizedBox(height: QuietRoomMetrics.space24),
          field(_goal, 'north-star-goal', 'What do you want to do?',
              hint: 'A long talk with a friend in Japanese'),
          field(_why, 'north-star-why', 'Why does it matter to you?',
              hint: 'I want to know my friend better'),
          label(t, 'By when?'),
          Wrap(
            spacing: QuietRoomMetrics.space8,
            runSpacing: QuietRoomMetrics.space8,
            children: [
              for (final (weeks, text) in kNorthStarDueWeeks)
                QrChoice(
                  key: ValueKey('north-star-due-$weeks'),
                  label: text,
                  selected: _dueDay == today + weeks * 7,
                  onSelected: () => setState(() => _dueDay = today + weeks * 7),
                ),
            ],
          ),
          const SizedBox(height: QuietRoomMetrics.space32),
          QrPrimaryButton(
            label: kGoalStepNextLabel,
            onPressed: _ready && !_busy ? _next : null,
          ),
          const SizedBox(height: QuietRoomMetrics.space16),
          back(kOnboardingStepLevel),
        ],
      );
}

/// The goal step: a first goal that supports the north star, when, and the pace.
class FirstGoalStep extends _GoalStep {
  const FirstGoalStep(
      {super.key,
      required super.deps,
      required super.state,
      required super.save});

  @override
  State<FirstGoalStep> createState() => _FirstGoalStepState();
}

class _FirstGoalStepState extends _GoalStepState<FirstGoalStep> {
  final _goal = TextEditingController();
  int? _dueDay;
  int _pace = kDefaultPracticeDaysPerWeek;

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  @override
  Future<void> loaded(GoalSnapshot goals) async {
    final first =
        goals.bigGoals.where((g) => g.id == kOnboardingFirstGoalId).firstOrNull;
    if (first == null) return;
    _goal.text = first.endState;
    _dueDay = first.dueDay;
    _pace = first.practiceDaysPerWeek ?? kDefaultPracticeDaysPerWeek;
  }

  bool get _ready => _goal.text.trim().isNotEmpty && _dueDay != null;

  Future<void> _next(BigGoal star) => advance(() {
        final old = goal(kOnboardingFirstGoalId);
        final first = BigGoal(
          id: kOnboardingFirstGoalId,
          why: star.why,
          endState: _goal.text.trim(),
          startDay: old?.startDay ?? today,
          dueDay: _dueDay!,
          checkInWeekday: old?.checkInWeekday ?? star.checkInWeekday,
          ifThen: old?.ifThen ?? star.ifThen,
          status: old?.status ?? GoalStatus.active,
          rawStatus: old?.rawStatus,
          practiceDaysPerWeek: _pace,
          sizeEstimate: old?.sizeEstimate,
          supportsGoalId: star.id,
        );
        return widget.deps.store.saveBigGoal(first);
      }, kOnboardingStepHabit);

  @override
  Widget body(QuietRoomTokens t) {
    final star = goal(kOnboardingNorthStarId);
    if (star == null) {
      return missing(t, kNoNorthStarLine, kOnboardingStepNorthStar);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrHeading(kFirstGoalTitle),
        const SizedBox(height: QuietRoomMetrics.space8),
        Text('It leads to: ${star.endState}',
            style: qrText(t, color: t.inkMuted)),
        const SizedBox(height: QuietRoomMetrics.space24),
        field(_goal, 'first-goal', 'What is a first step you can reach?',
            hint: 'Order a coffee in Japanese'),
        label(t, 'By when?'),
        Wrap(
          spacing: QuietRoomMetrics.space8,
          runSpacing: QuietRoomMetrics.space8,
          children: [
            for (final (weeks, text) in kFirstGoalDueWeeks)
              QrChoice(
                key: ValueKey('first-goal-due-$weeks'),
                label: text,
                selected: _dueDay == today + weeks * 7,
                onSelected: () => setState(() => _dueDay = today + weeks * 7),
              ),
          ],
        ),
        label(t, 'How many days a week will you practice?'),
        Wrap(
          spacing: QuietRoomMetrics.space8,
          runSpacing: QuietRoomMetrics.space8,
          children: [
            for (final pace in kOnboardingPaces)
              QrChoice(
                key: ValueKey('first-goal-pace-$pace'),
                label: '$pace days',
                selected: _pace == pace,
                onSelected: () => setState(() => _pace = pace),
              ),
          ],
        ),
        const SizedBox(height: QuietRoomMetrics.space32),
        QrPrimaryButton(
          label: kGoalStepNextLabel,
          onPressed: _ready && !_busy ? () => _next(star) : null,
        ),
        const SizedBox(height: QuietRoomMetrics.space16),
        back(kOnboardingStepNorthStar),
      ],
    );
  }
}

/// The habit step: "After I …, I will …" (D5).
class HabitStep extends _GoalStep {
  const HabitStep(
      {super.key,
      required super.deps,
      required super.state,
      required super.save});

  @override
  State<HabitStep> createState() => _HabitStepState();
}

class _HabitStepState extends _GoalStepState<HabitStep> {
  final _after = TextEditingController();
  final _will = TextEditingController();

  @override
  void dispose() {
    _after.dispose();
    _will.dispose();
    super.dispose();
  }

  @override
  Future<void> loaded(GoalSnapshot goals) async {
    final first =
        goals.bigGoals.where((g) => g.id == kOnboardingFirstGoalId).firstOrNull;
    if (first == null) return;
    _after.text = habitAfterOf(first.ifThen);
    _will.text = first.ifThen.action;
  }

  IfThen get _habit => habitIfThen(after: _after.text, will: _will.text);

  bool get _ready => _habit.cue.isNotEmpty && _habit.action.isNotEmpty;

  Future<void> _next(BigGoal first) => advance(() async {
        final habit = _habit;
        await widget.deps.store.saveBigGoal(first.copyWith(ifThen: habit));
        final star = goal(kOnboardingNorthStarId);
        if (star != null) {
          await widget.deps.store.saveBigGoal(star.copyWith(ifThen: habit));
        }
      }, kOnboardingStepTree);

  @override
  Widget body(QuietRoomTokens t) {
    final first = goal(kOnboardingFirstGoalId);
    if (first == null) {
      return missing(t, kNoFirstGoalLine, kOnboardingStepGoal);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrHeading(kHabitLabel),
        const SizedBox(height: QuietRoomMetrics.space8),
        Text(
          'Tie your study to something you already do each day.',
          style: qrText(t, color: t.inkMuted),
        ),
        const SizedBox(height: QuietRoomMetrics.space24),
        field(_after, 'habit-after', 'After I …', hint: 'finish dinner'),
        field(_will, 'habit-will', 'I will …', hint: 'do one lesson'),
        if (_ready) ...[
          const SizedBox(height: QuietRoomMetrics.space8),
          Text(habitSentence(_habit), style: qrText(t, size: 16)),
        ],
        const SizedBox(height: QuietRoomMetrics.space32),
        QrPrimaryButton(
          label: kGoalStepNextLabel,
          onPressed: _ready && !_busy ? () => _next(first) : null,
        ),
        const SizedBox(height: QuietRoomMetrics.space16),
        back(kOnboardingStepGoal),
      ],
    );
  }
}

/// The tree step: a shape, the starter tree it proposes, and Save.
class TreeStep extends _GoalStep {
  const TreeStep(
      {super.key,
      required super.deps,
      required super.state,
      required super.save});

  @override
  State<TreeStep> createState() => _TreeStepState();
}

class _TreeStepState extends _GoalStepState<TreeStep> {
  ItemCatalog? _catalog;
  Map<String, MasteryState> _mastery = const {};

  /// The first goal's open skills. With any, the tree is saved already.
  List<SmallGoal> _open = const [];

  StarterTemplate? _template;
  StarterProposal? _proposal;

  @override
  Future<void> loaded(GoalSnapshot goals) async {
    final first =
        goals.bigGoals.where((g) => g.id == kOnboardingFirstGoalId).firstOrNull;
    if (first == null) return;
    _open = openSkillsOfGoal(first, goals.smallGoals);
    if (_open.isNotEmpty) return;
    _catalog = await widget.deps.catalog();
    _mastery = await (await widget.deps.jpStore()).allMastery();
  }

  void _pick(BigGoal first, StarterTemplate? template) {
    final catalog = _catalog;
    setState(() {
      _template = template;
      _proposal = template == null || catalog == null
          ? null
          : proposeStarterTree(
              big: first,
              template: template,
              catalog: catalog,
              today: today,
              practiceDaysPerWeek:
                  first.practiceDaysPerWeek ?? kDefaultPracticeDaysPerWeek,
              leftLearning: (id) => leftLearning(_mastery[id]),
              openSkills: _open,
            );
    });
  }

  /// Saves the tree as the starter tree screen saves it: [starterSmallGoals], one batch.
  /// Once the batch saves, the step shows the saved tree. If the step save after it fails,
  /// a retry then only moves the step and never saves a second shape on the first goal.
  Future<void> _save(BigGoal first, List<StarterSkill> skills) =>
      advance(() async {
        final goals = starterSmallGoals(
          skills,
          big: first,
          idOf: onboardingSkillId,
          catalog: _catalog,
          openIds: {for (final s in _open) s.id},
        );
        await widget.deps.store.saveSmallGoals(goals);
        if (mounted) {
          setState(() => _open = goals);
        } else {
          _open = goals;
        }
      }, kOnboardingStepFirstDay);

  @override
  Widget body(QuietRoomTokens t) {
    final first = goal(kOnboardingFirstGoalId);
    if (first == null) {
      return missing(t, kNoFirstGoalLine, kOnboardingStepGoal);
    }
    final head = <Widget>[
      const QrHeading(kTreeTitle),
      const SizedBox(height: QuietRoomMetrics.space8),
      Text('The skills that lead to: ${first.endState}',
          style: qrText(t, color: t.inkMuted)),
      const SizedBox(height: QuietRoomMetrics.space24),
    ];
    if (_open.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...head,
          Text(kTreeSavedLine, style: qrText(t, size: 16)),
          const SizedBox(height: QuietRoomMetrics.space32),
          QrPrimaryButton(
            label: kTreeContinueLabel,
            onPressed: _busy ? null : () => moveTo(kOnboardingStepFirstDay),
          ),
        ],
      );
    }
    final template = _template;
    final proposal = _proposal;
    if (template == null || proposal == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...head,
          Text('Pick the shape of your tree.', style: qrText(t, size: 16)),
          const SizedBox(height: QuietRoomMetrics.space16),
          for (final s in StarterTemplate.values) ...[
            OnboardingChoiceCard(
              key: ValueKey('tree-template-${s.id}'),
              title: s.label,
              line: onboardingTemplateLine(s),
              onTap: _busy ? null : () => _pick(first, s),
            ),
            const SizedBox(height: QuietRoomMetrics.space12),
          ],
          const SizedBox(height: QuietRoomMetrics.space4),
          back(kOnboardingStepHabit),
        ],
      );
    }
    final skills = proposal.skills;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...head,
        Text(template.label,
            style: qrText(t,
                size: 16, weight: FontWeight.w600, color: t.inkStrong)),
        const SizedBox(height: QuietRoomMetrics.space12),
        if (skills.isEmpty)
          Text(kTreeEmptyLine, style: qrText(t, color: t.inkMuted))
        else
          for (final (i, s) in skills.indexed) ...[
            _skill(t, i, s),
            const SizedBox(height: QuietRoomMetrics.space8),
          ],
        if (proposal.leftOut > 0) ...[
          const SizedBox(height: QuietRoomMetrics.space8),
          Text(
            proposal.leftOut == 1
                ? 'Your due date leaves 1 skill for later.'
                : 'Your due date leaves ${proposal.leftOut} skills for later.',
            style: qrText(t, color: t.inkMuted),
          ),
        ],
        const SizedBox(height: QuietRoomMetrics.space24),
        if (skills.isNotEmpty)
          QrPrimaryButton(
            label: kTreeSaveLabel,
            onPressed: _busy ? null : () => _save(first, skills),
          ),
        const SizedBox(height: QuietRoomMetrics.space16),
        Align(
          alignment: Alignment.centerLeft,
          child: QrQuietLink(
            label: kTreeOtherShapeLabel,
            onPressed: _busy ? null : () => _pick(first, null),
          ),
        ),
      ],
    );
  }

  Widget _skill(QuietRoomTokens t, int index, StarterSkill s) => Container(
        key: ValueKey('tree-skill-${s.key}'),
        padding: const EdgeInsets.all(QuietRoomMetrics.space12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusMd),
          border: Border.all(
              color: t.border, width: QuietRoomMetrics.strokeHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(onboardingPlain(s.draft.canDo),
                style: qrText(t, size: 15, color: t.ink)),
            const SizedBox(height: QuietRoomMetrics.space4),
            Text(
              s.waitsFor != null
                  ? 'Opens later'
                  : '${dayLabel(s.startDay)} to ${dayLabel(s.draft.endDay)}',
              style: qrText(t, size: 13, color: t.inkMuted),
            ),
          ],
        ),
      );
}
