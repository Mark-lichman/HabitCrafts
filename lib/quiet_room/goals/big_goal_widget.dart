// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Setting and keeping up a big goal (plan 2026-11-30, Task 24, End state 18; spec
// docs/learning-and-mastery-pathways.md, "Good goals").
//
// Setup. The learner picks one of two paths:
//   * the guided path, WOOP ([kWoopSteps]): Wish (the end state), Outcome (the why), Obstacle
//     (the if-then's cue) and Plan (the if-then's action), one question per step;
//   * free text: every field on one form.
// Both end on the same form: the end state, the why, the due date, the if-then, the weekly
// check-in day, the days a week of practice and the new words and grammar the goal will take.
// Under it the rule checks C2, C4, C5 and C7 (goal_checks.dart) each say pass, ask or fail,
// never a score. C4 checks that the weeks to the due date and the days a week of practice fit
// the target. The weekly time is counted in practice days, never in minutes. The why, the end
// state, the due date and the if-then are required, so Save stays off until they are filled;
// only a fail among the rule checks also stops it. The AI checks (C1, C3, C6) run on save only
// when their flag is on (D13). An AI fail stops that save only.
//
// "This supports…" (plan 2026-12-11 onboarding, Task 10, #394): when the account holds other
// big goals, the form offers each one ([supportChoices], goal_model.dart), and the new goal saves
// the one picked as [BigGoal.supportsGoalId]. A new goal is supported by no goal yet, so no
// choice closes a cycle. The goals load beside the form, and a failed read offers no link.
//
// Upkeep. With a goal id the screen shows that goal and lets the learner pause it, drop it or
// take it up again at any time. The words treat this as a normal choice. An active or paused
// goal can also be marked complete at any time (Task 17): its study state is left as it is, so an
// item still in Learning stays there and can join a new goal, and then-and-now
// (self_assessment_widget.dart) opens. A complete goal offers then-and-now and no other change.
// A goal with a status a later build wrote offers no change. The upkeep draws How much English
// across the goal's "I did it" answers as a small trend chart, oldest first ([EnglishTrendChart],
// design update plan 2026-12-06, Task 12), never a gate.
//
// A save goes to the signed-in account's goal store (goal_store.dart), like the small goal
// setup (goal_setup_widget.dart). The save keeps the days a week of practice and the size
// estimate on the big goal ([BigGoal.practiceDaysPerWeek], [BigGoal.sizeEstimate]; plan
// 2026-12-09 starter tree, Task 6, O1), and the upkeep shows them when the goal has them.
//
// Quiet Room style (plan 2026-12-09, Task 6, End state 6): every button is a shared Quiet Room
// control (quiet_room_controls.dart), "Pick a date" opens the Quiet Room day picker
// ([showQrDayPicker]), not the stock date picker, and each choice chip is a [QrChoice] drawn
// from the Quiet Room tokens, never the theme's blue.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import 'all_goals_widget.dart' show goalStatusLabel;
import 'goal_checks.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart' show dayLabel;
import 'goal_source.dart';
import 'goal_store.dart';
import 'goal_tree_widget.dart' show GoalTreeWidget, kGoalMissingLine;
import 'self_assessment_widget.dart'
    show
        ThenAndNowWidget,
        assessmentsOf,
        englishLabel,
        englishTrend,
        englishTrendLine,
        kThenAndNowTitle;

/// How much English as a small trend chart: one dot per "I did it" answer, oldest on the left,
/// joined by a line. A lot sits at the top, None at the bottom. Screen readers hear the trend in
/// words ([englishTrendLine]).
class EnglishTrendChart extends StatelessWidget {
  const EnglishTrendChart({super.key, required this.trend});

  /// The answers, oldest first ([englishTrend]).
  final List<EnglishLevel> trend;

  /// The levels the chart draws, top row first.
  static const List<EnglishLevel> rows = [
    EnglishLevel.aLot,
    EnglishLevel.aLittle,
    EnglishLevel.none,
  ];

  /// The chart's height at text scale 1.
  static const double minHeight = 72;

  /// The least gap between two labels.
  static const double labelGap = 8;

  /// The height of the tallest row label in [style] under [scaler], laid out the way the
  /// label's [Text] lays it out. The app does not clamp the text scale, so this grows with it.
  static double labelHeight(TextStyle style, TextScaler scaler) {
    var tallest = 0.0;
    for (final r in rows) {
      final painter = TextPainter(
          text: TextSpan(text: englishLabel(r), style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler)
        ..layout();
      tallest = math.max(tallest, painter.height);
      painter.dispose();
    }
    return tallest;
  }

  /// The chart's height for labels [label] tall: [minHeight], or more when the labels and the
  /// gaps between them need it.
  static double heightFor(double label) =>
      math.max(minHeight, rows.length * label + (rows.length - 1) * labelGap);

  /// The height of a row's middle line, top row first, in a box [height] tall with labels
  /// [label] tall. Each row is as tall as a label, so the dots sit level with the labels beside
  /// them.
  static double rowY(int row, double height, double label) {
    final step = (height - label) / (rows.length - 1);
    return label / 2 + row * step;
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final style = qrText(t, size: 11, color: t.inkMuted);
    final label = labelHeight(DefaultTextStyle.of(context).style.merge(style),
        MediaQuery.textScalerOf(context));
    return Semantics(
      container: true,
      label: englishTrendLine(trend),
      child: ExcludeSemantics(
        child: SizedBox(
          height: heightFor(label),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final r in rows) Text(englishLabel(r), style: style),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CustomPaint(
                painter: _EnglishTrendPainter(
                    trend: trend,
                    label: label,
                    line: t.inkStrong,
                    grid: t.border,
                    dot: t.inkStrong),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _EnglishTrendPainter extends CustomPainter {
  _EnglishTrendPainter(
      {required this.trend,
      required this.label,
      required this.line,
      required this.grid,
      required this.dot});

  final List<EnglishLevel> trend;

  /// The height of one row label ([EnglishTrendChart.labelHeight]).
  final double label;
  final Color line;
  final Color grid;
  final Color dot;

  double _rowY(int row, double height) =>
      EnglishTrendChart.rowY(row, height, label);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var r = 0; r < EnglishTrendChart.rows.length; r++) {
      final y = _rowY(r, size.height);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    const pad = 6.0;
    final points = [
      for (var i = 0; i < trend.length; i++)
        Offset(
          trend.length == 1
              ? size.width / 2
              : pad + i * (size.width - 2 * pad) / (trend.length - 1),
          _rowY(EnglishTrendChart.rows.indexOf(trend[i]), size.height),
        ),
    ];
    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    if (points.length > 1) {
      canvas.drawPath(Path()..addPolygon(points, false), linePaint);
    }
    final dotPaint = Paint()..color = dot;
    for (final p in points) {
      canvas.drawCircle(p, 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_EnglishTrendPainter old) =>
      old.label != label ||
      old.line != line ||
      old.grid != grid ||
      old.dot != dot ||
      old.trend.length != trend.length ||
      [for (var i = 0; i < trend.length; i++) old.trend[i] != trend[i]]
          .any((d) => d);
}

/// One choice in a row of choices (a due date, a check-in day, practice days a week), drawn
/// from the Quiet Room tokens. A chosen one fills with the tinted surface and a focus border, and a
/// screen reader hears it as selected. It is at least [QuietRoomMetrics.targetMin] tall.
class QrChoice extends StatelessWidget {
  const QrChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final radius = BorderRadius.circular(QuietRoomMetrics.radiusFull);
    // excludeSemantics drops the InkWell's own tap action, so the Semantics carries it.
    return Semantics(
      button: true,
      enabled: true,
      selected: selected,
      label: label,
      onTap: onSelected,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onSelected,
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? t.surfaceTinted : t.surface,
              borderRadius: radius,
              border: Border.all(
                  color: selected ? t.borderFocus : t.borderControl,
                  width: QuietRoomMetrics.strokeControl),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                  minWidth: QuietRoomMetrics.targetMin,
                  minHeight: QuietRoomMetrics.targetMin),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: QuietRoomMetrics.space16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label,
                        style: qrText(t,
                            size: 14,
                            weight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected ? t.inkStrong : t.ink)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pace line of the upkeep: days a week of practice and the size estimate, either one
/// alone, or null when [goal] has neither.
String? paceLine(BigGoal goal) {
  final days = goal.practiceDaysPerWeek;
  final size = goal.sizeEstimate;
  final parts = [
    if (days != null) '$days ${days == 1 ? 'day' : 'days'} a week of practice',
    if (size != null) 'about $size new words and grammar',
  ];
  if (parts.isEmpty) return null;
  final line = parts.join(', ');
  return '${line[0].toUpperCase()}${line.substring(1)}.';
}

/// The setup screen's title.
const String kBigGoalTitle = 'Set a big goal';

/// Shown once a new big goal is saved.
const String kBigGoalSavedLine = 'Saved. Your big goal is set.';

/// Shown while the if-then is not filled in.
const String kIfThenRequiredLine = 'A big goal needs an if-then.';

/// Shown over the pause and drop buttons.
const String kPauseDropLine =
    'You can pause or drop a goal at any time. It is a normal choice, and you '
    'can take it up again later.';

/// Shown over "Mark the whole goal complete" (Task 17).
const String kCompleteLine =
    'You can mark the whole goal complete at any time. Items still in '
    'Learning stay there, and can join a new goal.';

/// The heading over the goals a new big goal can support (plan 2026-12-11 onboarding, Task 10).
const String kSupportsHeading = 'This supports…';

/// The choice that links the new goal to no other goal.
const String kSupportsNoneLabel = 'No other goal';

/// The due date choices, in weeks from today.
const List<int> kDueWeeks = [12, 26, 52];

const Object _keep = Object();

/// A big goal being set. The text fields live in the screen's controllers while it shows.
class BigGoalDraft {
  const BigGoalDraft({
    this.why = '',
    this.endState = '',
    this.dueDay,
    this.checkInWeekday = DateTime.sunday,
    this.cue = '',
    this.action = '',
    this.practiceDaysPerWeek = kDefaultPracticeDaysPerWeek,
    this.target,
    this.supportsGoalId,
  });

  /// The learner's own reason (C1).
  final String why;

  /// The observable result (C3).
  final String endState;

  /// Null until the learner picks it. Every goal gets a due date when it is made.
  final int? dueDay;
  final int checkInWeekday;

  /// The if-then: "If [cue], then I will [action]." Required on a big goal.
  final String cue;
  final String action;

  /// The weekly time, in days a week of practice (C4, C5).
  final int practiceDaysPerWeek;

  /// The new words and grammar the learner expects the goal to take (C4), or null.
  final int? target;

  /// The goal this one supports ("This supports…", plan 2026-12-11 onboarding, Task 10), or
  /// null for none.
  final String? supportsGoalId;

  bool get hasIfThen => cue.trim().isNotEmpty && action.trim().isNotEmpty;

  /// Every field a save needs is filled: the why, the end state, the due date and the if-then.
  bool get complete =>
      why.trim().isNotEmpty &&
      endState.trim().isNotEmpty &&
      dueDay != null &&
      hasIfThen;

  BigGoalDraft copyWith({
    String? why,
    String? endState,
    Object? dueDay = _keep,
    int? checkInWeekday,
    String? cue,
    String? action,
    int? practiceDaysPerWeek,
    Object? target = _keep,
    Object? supportsGoalId = _keep,
  }) =>
      BigGoalDraft(
        why: why ?? this.why,
        endState: endState ?? this.endState,
        dueDay: identical(dueDay, _keep) ? this.dueDay : dueDay as int?,
        checkInWeekday: checkInWeekday ?? this.checkInWeekday,
        cue: cue ?? this.cue,
        action: action ?? this.action,
        practiceDaysPerWeek: practiceDaysPerWeek ?? this.practiceDaysPerWeek,
        target: identical(target, _keep) ? this.target : target as int?,
        supportsGoalId: identical(supportsGoalId, _keep)
            ? this.supportsGoalId
            : supportsGoalId as String?,
      );
}

/// The active big goal [draft] makes, with [id], set on [today]. The draft must be
/// [BigGoalDraft.complete]. The goal keeps the draft's days a week of practice, its target as
/// the size estimate, and the goal it supports.
BigGoal buildBigGoal(BigGoalDraft draft,
        {required String id, required int today}) =>
    BigGoal(
      id: id,
      why: draft.why.trim(),
      endState: draft.endState.trim(),
      startDay: today,
      dueDay: draft.dueDay ?? today,
      checkInWeekday: draft.checkInWeekday,
      ifThen: IfThen(cue: draft.cue.trim(), action: draft.action.trim()),
      practiceDaysPerWeek: draft.practiceDaysPerWeek,
      sizeEstimate: draft.target,
      supportsGoalId: draft.supportsGoalId,
    );

/// One step of the guided path: its name, its question, and the draft field it fills.
class WoopStep {
  const WoopStep({
    required this.name,
    required this.question,
    required this.hint,
    required this.read,
    required this.write,
  });

  final String name;
  final String question;
  final String hint;
  final String Function(BigGoalDraft draft) read;
  final BigGoalDraft Function(BigGoalDraft draft, String text) write;
}

String _readWish(BigGoalDraft d) => d.endState;
BigGoalDraft _writeWish(BigGoalDraft d, String t) => d.copyWith(endState: t);
String _readOutcome(BigGoalDraft d) => d.why;
BigGoalDraft _writeOutcome(BigGoalDraft d, String t) => d.copyWith(why: t);
String _readObstacle(BigGoalDraft d) => d.cue;
BigGoalDraft _writeObstacle(BigGoalDraft d, String t) => d.copyWith(cue: t);
String _readPlan(BigGoalDraft d) => d.action;
BigGoalDraft _writePlan(BigGoalDraft d, String t) => d.copyWith(action: t);

/// The guided path: Wish, Outcome, Obstacle, Plan.
const List<WoopStep> kWoopSteps = [
  WoopStep(
    name: 'Wish',
    question:
        'What do you wish to do in Japanese? Make it a challenge you can reach.',
    hint: 'A 30-minute coffee with Takako-san in Japanese',
    read: _readWish,
    write: _writeWish,
  ),
  WoopStep(
    name: 'Outcome',
    question:
        'What is the best thing about reaching it? Why does it matter to you?',
    hint: 'I can really talk with my friend',
    read: _readOutcome,
    write: _writeOutcome,
  ),
  WoopStep(
    name: 'Obstacle',
    question: 'What in you could get in the way?',
    hint: 'I feel too tired to start',
    read: _readObstacle,
    write: _writeObstacle,
  ),
  WoopStep(
    name: 'Plan',
    question: 'When that happens, what will you do?',
    hint: 'do the lesson on the train home',
    read: _readPlan,
    write: _writePlan,
  ),
];

const List<String> _dayShort = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun'
];

/// Saves a big goal to the account.
typedef BigGoalSaver = Future<void> Function(BigGoal goal);

enum _Mode { choose, guided, form, upkeep }

/// The big goal screen: setup with no [goalId], upkeep of that goal with one.
class BigGoalWidget extends StatefulWidget {
  const BigGoalWidget({
    super.key,
    this.goalId,
    this.goals,
    this.store,
    this.save,
    this.clock = const SystemClock(),
    this.newId,
    this.aiChecker,
    this.aiChecksOn = kAiGoalChecksOn,
  });

  static String routeName = 'quietRoomBigGoal';
  static String routePath = '/quietRoomBigGoal';

  /// The goal to keep up. Null or empty sets a new big goal.
  final String? goalId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Handed to then-and-now after the goal is marked complete. Null uses the app's one shared
  /// store there.
  final JpStore? store;

  /// Null saves to the account's goal store.
  final BigGoalSaver? save;
  final Clock clock;

  /// Makes the new goal's id. Null uses the clock.
  final String Function()? newId;

  /// The AI checks (C1, C3, C6). They run only when [aiChecksOn] (D13).
  final AiGoalChecker? aiChecker;
  final bool aiChecksOn;

  @override
  State<BigGoalWidget> createState() => _BigGoalWidgetState();
}

class _BigGoalWidgetState extends State<BigGoalWidget> {
  _Mode _mode = _Mode.choose;
  bool _loaded = false;
  Object? _error;
  GoalSource? _source;

  /// The goal being kept up, or null when it is not on the account.
  BigGoal? _goal;

  /// How much English across the goal's "I did it" answers, oldest first (Task 17).
  List<EnglishLevel> _trend = const [];

  BigGoalDraft _draft = const BigGoalDraft();
  int _step = 0;
  bool _guided = false;
  bool _saving = false;
  bool _saved = false;
  Object? _saveError;
  List<GoalCheck> _ai = const [];

  /// The account's goals the new goal may support ([supportChoices]). Empty until they load,
  /// or when the account holds none.
  List<BigGoal> _choices = const [];

  final _woop = TextEditingController();
  final _endState = TextEditingController();
  final _why = TextEditingController();
  final _cue = TextEditingController();
  final _action = TextEditingController();
  final _target = TextEditingController();

  int _loads = 0;

  int get _today => widget.clock.today();

  bool get _upkeep => widget.goalId != null && widget.goalId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(BigGoalWidget old) {
    super.didUpdateWidget(old);
    if (old.goalId != widget.goalId || old.goals != widget.goals) _reset();
  }

  void _reset() {
    _loaded = false;
    _error = null;
    _goal = null;
    if (_upkeep) {
      _mode = _Mode.upkeep;
      _load();
    } else {
      _mode = _Mode.choose;
      _loaded = true;
      _loadChoices();
    }
  }

  /// Loads the goals a new goal may support, for "This supports…". Setup does not wait on it: a
  /// failed read is reported and offers no link.
  Future<void> _loadChoices() async {
    final load = ++_loads;
    try {
      final goals = await (widget.goals ?? sharedGoalSource()).load();
      if (mounted && load == _loads) {
        setState(() => _choices = supportChoices(null, goals.bigGoals));
      }
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the goals a big goal can support');
    }
  }

  @override
  void dispose() {
    for (final c in [_woop, _endState, _why, _cue, _action, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = widget.goals ?? sharedGoalSource();
      final goals = await source.load();
      final goal =
          goals.bigGoals.where((b) => b.id == widget.goalId).firstOrNull;
      final trend = goal == null
          ? const <EnglishLevel>[]
          : englishTrend(goal, goals.smallGoals, await assessmentsOf(source));
      if (mounted && load == _loads) {
        setState(() {
          _source = source;
          _goal = goal;
          _trend = trend;
          _loaded = true;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading a big goal');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  // ---- setup ----

  void _startGuided() {
    setState(() {
      _guided = true;
      _step = 0;
      _woop.text = kWoopSteps[0].read(_draft);
      _mode = _Mode.guided;
    });
  }

  void _startFree() {
    _fillForm();
    setState(() {
      _guided = false;
      _mode = _Mode.form;
    });
  }

  void _fillForm() {
    _endState.text = _draft.endState;
    _why.text = _draft.why;
    _cue.text = _draft.cue;
    _action.text = _draft.action;
  }

  void _next() {
    final step = kWoopSteps[_step];
    _draft = step.write(_draft, _woop.text.trim());
    setState(() {
      if (_step + 1 < kWoopSteps.length) {
        _step++;
        _woop.text = kWoopSteps[_step].read(_draft);
      } else {
        _fillForm();
        _mode = _Mode.form;
      }
    });
  }

  void _back() {
    _draft = kWoopSteps[_step].write(_draft, _woop.text.trim());
    setState(() {
      if (_step == 0) {
        _mode = _Mode.choose;
      } else {
        _step--;
        _woop.text = kWoopSteps[_step].read(_draft);
      }
    });
  }

  /// The draft with the text the learner typed.
  BigGoalDraft get _current {
    final target = int.tryParse(_target.text.trim());
    return _draft.copyWith(
      endState: _endState.text,
      why: _why.text,
      cue: _cue.text,
      action: _action.text,
      target: target != null && target > 0 ? target : null,
    );
  }

  List<GoalCheck> _checks(BigGoalDraft d) => bigGoalRuleChecks(
        endState: d.endState,
        today: _today,
        dueDay: d.dueDay,
        practiceDaysPerWeek: d.practiceDaysPerWeek,
        target: d.target,
        checkInWeekday: d.checkInWeekday,
      );

  Future<void> _pickDue() async {
    final d = _current;
    final today = _today;
    final first = today + 1;
    final last = today + 3 * 366;
    final picked = await showQrDayPicker(
      context,
      initial: (d.dueDay ?? today + kDueWeeks.first * 7).clamp(first, last),
      first: first,
      last: last,
      today: today,
      title: 'Due date',
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _current.copyWith(dueDay: picked));
  }

  Future<void> _defaultSave(BigGoal goal) async {
    final source = _source ?? widget.goals;
    final store = source is GoalStore ? source : sharedGoalSource();
    if (store is! GoalStore) {
      throw StateError('Sign in to save a goal.');
    }
    await store.saveBigGoal(goal);
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = _current;
    final supports = draft.supportsGoalId;
    final goal = buildBigGoal(
      // A link to a goal no longer offered is dropped, never saved.
      supports == null || _choices.any((g) => g.id == supports)
          ? draft
          : draft.copyWith(supportsGoalId: null),
      id: widget.newId?.call() ??
          'big-${widget.clock.now().microsecondsSinceEpoch}',
      today: _today,
    );
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final ai = await aiBigGoalChecks(goal,
          checker: widget.aiChecker, on: widget.aiChecksOn);
      if (!mounted) return;
      if (ai.isNotEmpty) setState(() => _ai = ai);
      if (anyFailed(ai)) {
        setState(() => _saving = false);
        return;
      }
      await (widget.save ?? _defaultSave)(goal);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      popOrGo(
          context,
          Uri(
              path: GoalTreeWidget.routePath,
              queryParameters: {'goal': goal.id}).toString());
    } catch (e, s) {
      reportCaught(e, s, reason: 'while saving a big goal');
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
    }
  }

  // ---- upkeep ----

  Future<void> _setStatus(BigGoal goal, GoalStatus status) async {
    if (_saving) return;
    final changed = goal.copyWith(status: status);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await (widget.save ?? _defaultSave)(changed);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _goal = changed;
      });
    } catch (e, s) {
      reportCaught(e, s, reason: 'while changing a big goal status');
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = e;
        });
      }
    }
  }

  /// Marks the whole goal complete, then opens then-and-now. Its items keep their study state:
  /// one still in Learning stays there and can join a new goal.
  Future<void> _complete(BigGoal goal) async {
    await _setStatus(goal, GoalStatus.complete);
    if (!mounted || _goal?.status != GoalStatus.complete) return;
    await _openThenAndNow(goal);
  }

  Future<void> _openThenAndNow(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ThenAndNowWidget(
          goalId: goal.id, goals: _source, store: widget.store),
    ));
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open the goal:'));
    }
    final t = QuietRoomTokens.of(context);
    final children = switch (_mode) {
      _Mode.choose => _choose(t),
      _Mode.guided => _guidedStep(t),
      _Mode.form => _form(t),
      _Mode.upkeep => _upkeepView(t),
    };
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: children,
      ),
    );
  }

  Widget _heading(QuietRoomTokens t, String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text,
            style: qrText(t,
                size: 13, weight: FontWeight.w600, color: t.inkMuted)),
      );

  Widget _field(TextEditingController c, String key, String label,
          {String? hint, TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: c,
          keyboardType: keyboard,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  List<Widget> _choose(QuietRoomTokens t) => [
        Text(kBigGoalTitle, style: qrTitle(t, size: 26)),
        const SizedBox(height: 6),
        Text(
            'A big goal is what you want to do in Japanese, by a date you pick. '
            'Small goals lead to it.',
            style: qrText(t, size: 14, color: t.inkMuted)),
        const SizedBox(height: 20),
        QrPrimaryButton(
          key: const ValueKey('big-guided'),
          onPressed: _startGuided,
          label: 'Guide me: wish, outcome, obstacle, plan',
        ),
        const SizedBox(height: 10),
        QrSecondaryButton(
          key: const ValueKey('big-free'),
          onPressed: _startFree,
          label: 'Write it myself',
        ),
      ];

  List<Widget> _guidedStep(QuietRoomTokens t) {
    final step = kWoopSteps[_step];
    return [
      Text('Step ${_step + 1} of ${kWoopSteps.length}',
          style: qrText(t, size: 13, color: t.inkMuted)),
      const SizedBox(height: 4),
      Text(step.name, style: qrTitle(t, size: 26)),
      const SizedBox(height: 8),
      Text(step.question, style: qrText(t, size: 15, color: t.inkStrong)),
      const SizedBox(height: 12),
      _field(_woop, 'big-woop-field', 'Your answer', hint: step.hint),
      const SizedBox(height: 8),
      Row(children: [
        QrSecondaryButton(
          key: const ValueKey('big-back'),
          onPressed: _back,
          label: 'Back',
        ),
        const Spacer(),
        QrPrimaryButton(
          key: const ValueKey('big-next'),
          onPressed: _woop.text.trim().isEmpty ? null : _next,
          label: _step + 1 < kWoopSteps.length ? 'Next' : 'Review',
        ),
      ]),
    ];
  }

  List<Widget> _form(QuietRoomTokens t) {
    final d = _current;
    final today = _today;
    final rules = _checks(d);
    final checks = [...rules, ..._ai];
    // Only a rule check gates Save. The AI results describe the draft at the last save, and
    // _save runs the AI checks again on the edited draft.
    final ready = d.complete && !anyFailed(rules) && !_saving && !_saved;
    final due = d.dueDay;
    return [
      Text(kBigGoalTitle, style: qrTitle(t, size: 26)),
      _heading(t, _guided ? 'Wish: the end state' : 'End state'),
      _field(_endState, 'big-end-state', 'What you will do in Japanese',
          hint: kWoopSteps[0].hint),
      _heading(t, _guided ? 'Outcome: why it matters' : 'Why'),
      _field(_why, 'big-why', 'Why it matters to you',
          hint: kWoopSteps[1].hint),
      if (_choices.isNotEmpty) ...[
        _heading(t, kSupportsHeading),
        Wrap(spacing: 6, runSpacing: 6, children: [
          QrChoice(
            key: const ValueKey('big-supports-none'),
            label: kSupportsNoneLabel,
            selected: d.supportsGoalId == null,
            onSelected: () =>
                setState(() => _draft = d.copyWith(supportsGoalId: null)),
          ),
          for (final g in _choices)
            QrChoice(
              key: ValueKey('big-supports-${g.id}'),
              label: g.endState,
              selected: d.supportsGoalId == g.id,
              onSelected: () =>
                  setState(() => _draft = d.copyWith(supportsGoalId: g.id)),
            ),
        ]),
      ],
      _heading(t, 'Due date'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final w in kDueWeeks)
          QrChoice(
            key: ValueKey('big-due-$w'),
            label: '$w weeks',
            selected: due == today + w * 7,
            onSelected: () =>
                setState(() => _draft = d.copyWith(dueDay: today + w * 7)),
          ),
        QrSecondaryButton(
          key: const ValueKey('big-due-pick'),
          label: 'Pick a date',
          onPressed: _pickDue,
        ),
      ]),
      const SizedBox(height: 6),
      Text(due == null ? 'No due date yet.' : 'Due ${dayLabel(due)}.',
          key: const ValueKey('big-due'),
          style: qrText(t, size: 14, color: t.ink)),
      _heading(t, _guided ? 'Obstacle and plan: your if-then' : 'If-then'),
      _field(_cue, 'big-if', 'If', hint: kWoopSteps[2].hint),
      _field(_action, 'big-then', 'Then I will', hint: kWoopSteps[3].hint),
      if (!d.hasIfThen)
        Text(kIfThenRequiredLine,
            key: const ValueKey('big-if-then-required'),
            style: qrText(t, size: 13, color: t.amber700)),
      _heading(t, 'Weekly check-in day'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var day = DateTime.monday; day <= DateTime.sunday; day++)
          QrChoice(
            key: ValueKey('big-checkin-$day'),
            label: _dayShort[day - 1],
            selected: d.checkInWeekday == day,
            onSelected: () =>
                setState(() => _draft = d.copyWith(checkInWeekday: day)),
          ),
      ]),
      _heading(t, 'Days a week of practice'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (var n = kMinPracticeDaysPerWeek; n <= kMaxPracticeDaysPerWeek; n++)
          QrChoice(
            key: ValueKey('big-practice-days-$n'),
            label: '$n',
            selected: d.practiceDaysPerWeek == n,
            onSelected: () =>
                setState(() => _draft = d.copyWith(practiceDaysPerWeek: n)),
          ),
      ]),
      _heading(t, 'New words and grammar it will take'),
      _field(_target, 'big-target', 'About how many',
          keyboard: TextInputType.number),
      _heading(t, 'Checks'),
      for (final c in checks)
        Padding(
          key: ValueKey('big-check-${c.id}'),
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
              '${checkName(c.id)}: ${outcomeWord(c.outcome)}. ${c.message}',
              style: qrText(t,
                  size: 14,
                  color: c.outcome == CheckOutcome.fail
                      ? t.clay600
                      : c.outcome == CheckOutcome.ask
                          ? t.amber700
                          : t.ink)),
        ),
      if (!d.complete)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              'Fill in the end state, the why, the due date and the if-then.',
              style: qrText(t, size: 13, color: t.inkMuted)),
        ),
      const SizedBox(height: 12),
      QrPrimaryButton(
        key: const ValueKey('big-save'),
        onPressed: ready ? _save : null,
        label: _saving ? 'Saving…' : 'Save',
      ),
      if (_saved)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(kBigGoalSavedLine,
              style: qrText(t, size: 14, color: t.sage600)),
        ),
      if (_saveError != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Could not save the goal: $_saveError',
              style: qrText(t, size: 14, color: t.clay600)),
        ),
    ];
  }

  List<Widget> _upkeepView(QuietRoomTokens t) {
    final goal = _goal;
    if (goal == null) {
      return [
        Text(kGoalMissingLine, style: qrText(t, size: 15, color: t.inkMuted)),
      ];
    }
    final status = goal.status;
    final label =
        status == GoalStatus.active ? 'Active' : goalStatusLabel(status);
    final canPause = status == GoalStatus.active;
    final canDrop = status == GoalStatus.active || status == GoalStatus.paused;
    final canResume =
        status == GoalStatus.paused || status == GoalStatus.dropped;
    final canComplete = canDrop;
    final checkIn = goal.checkInWeekday;
    final pace = paceLine(goal);
    return [
      Text(goal.endState, style: qrTitle(t, size: 24)),
      if (label != null) ...[
        const SizedBox(height: 6),
        Text(label,
            key: const ValueKey('big-status'),
            style: qrText(t, size: 14, weight: FontWeight.w600, color: t.ink)),
      ],
      _heading(t, 'Why'),
      Text(goal.why, style: qrText(t, size: 15, color: t.inkStrong)),
      _heading(t, 'Due'),
      Text(dayLabel(goal.dueDay), style: qrText(t, size: 15, color: t.ink)),
      _heading(t, 'If-then'),
      Text(goal.ifThen.sentence, style: qrText(t, size: 15, color: t.ink)),
      if (checkIn >= DateTime.monday && checkIn <= DateTime.sunday) ...[
        _heading(t, 'Weekly check-in'),
        Text(checkBigCheckIn(checkIn).message,
            style: qrText(t, size: 15, color: t.ink)),
      ],
      if (pace != null) ...[
        _heading(t, 'Pace'),
        Text(pace,
            key: const ValueKey('big-pace'),
            style: qrText(t, size: 15, color: t.ink)),
      ],
      if (canPause || canDrop || canResume) ...[
        const SizedBox(height: 20),
        Text(kPauseDropLine, style: qrText(t, size: 14, color: t.inkMuted)),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          if (canPause)
            QrSecondaryButton(
              key: const ValueKey('big-pause'),
              onPressed:
                  _saving ? null : () => _setStatus(goal, GoalStatus.paused),
              label: 'Pause',
            ),
          if (canResume)
            QrPrimaryButton(
              key: const ValueKey('big-resume'),
              onPressed:
                  _saving ? null : () => _setStatus(goal, GoalStatus.active),
              label: 'Take it up again',
            ),
          if (canDrop)
            QrSecondaryButton(
              key: const ValueKey('big-drop'),
              onPressed:
                  _saving ? null : () => _setStatus(goal, GoalStatus.dropped),
              label: 'Drop',
            ),
        ]),
      ],
      if (_trend.isNotEmpty) ...[
        _heading(t, 'How much English'),
        EnglishTrendChart(
            key: const ValueKey('big-english-trend'), trend: _trend),
      ],
      if (canComplete) ...[
        const SizedBox(height: 20),
        Text(kCompleteLine, style: qrText(t, size: 14, color: t.inkMuted)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: QrPrimaryButton(
            key: const ValueKey('big-complete'),
            onPressed: _saving ? null : () => _complete(goal),
            label: 'Mark the whole goal complete',
          ),
        ),
      ],
      if (status == GoalStatus.complete) ...[
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: QrSecondaryButton(
            key: const ValueKey('big-then-now'),
            onPressed: () => _openThenAndNow(goal),
            label: kThenAndNowTitle,
          ),
        ),
      ],
      if (_saveError != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Could not save the goal: $_saveError',
              style: qrText(t, size: 14, color: t.clay600)),
        ),
    ];
  }
}
