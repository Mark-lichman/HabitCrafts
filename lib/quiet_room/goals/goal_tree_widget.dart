// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The goal tree (plan 2026-11-30, Task 15, End state 16; spec
// docs/learning-and-mastery-pathways.md, "Completion self-assessment" rules and "Good goals"
// rules). One big goal drawn as a tree:
//   * the crown: the goal's end state and its skills done, "2 of 7 skills done";
//   * the trunk: a line from the crown down to the roots;
//   * a branch per goal skill (small goal): its can-do, one bar of its items past Learning
//     ("2 of 3 past Learning"), and its status. A locked skill is drawn dashed and names its
//     gate: "Opens after: I can order." A gate id that names no skill stays shut and shows the
//     id;
//   * the roots: the core skills the goal's skills build.
// Tapping a branch opens the skill detail (skill_detail_widget.dart): each item as Mastered,
// waiting or learning. On an active goal, "Add a small goal" opens the small goal setup
// (goal_setup_widget.dart, Task 16). "Pause or drop" ("Take it up again or drop" on a paused
// goal, "Take it up again" on a dropped one) opens the goal's upkeep (big_goal_widget.dart,
// Task 24).
//
// An item has left Learning when it waits for a surprise check or is Mastered ([leftLearning]).
// An item with no state yet, or a New one, is still in Learning, as in the goal model
// (`skillStatus`, goal_model.dart). No check date is shown anywhere on the tree.
//
// [goalTreeOf] is the pure read the screen shows. The screen loads the goals from [GoalSource]
// (the app's goal source by default, `sharedGoalSource`, goal_source.dart) and the item states from
// the study store. With no goal id it shows the main goal ([mainGoalOf]): the active goal due
// first.
//
// The tree is the Goals tab (plan 2026-12-06 design update, Task 1): it shows the shared Quiet
// Room nav bar ([QuietRoomNavBar]) in every state. With no goal named and no big goal at all,
// it says so and offers "Set your first goal", which opens the big goal setup. With big goals
// but none active, "See all goals" opens All goals. So the tab is never blank.

import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import 'all_goals_widget.dart' show AllGoalsWidget;
import 'big_goal_widget.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart';
import 'goal_source.dart';
import 'skill_detail_widget.dart';

/// Shown when the account holds no goal to draw.
const String kNoGoalLine = 'No goal yet.';

/// The call to action with no big goal, on the Goals tab and on Today's MAIN QUEST card.
const String kSetFirstGoalLine = 'Set your first goal';

/// Shown on the Goals tab when the account holds goals but none is active.
const String kNoActiveGoalLine = 'No goal is active.';

/// Shown when the goal the link names is not on the account.
const String kGoalMissingLine = 'This goal is not on your account.';

/// Whether an item in [state] has left Learning: waiting for a surprise check, or Mastered. A
/// cached old-rule Shaky item reads as Mastered. No state yet is still Learning.
bool leftLearning(MasteryState? state) => switch (state?.status) {
      MasteryStatus.waiting ||
      MasteryStatus.mastered ||
      MasteryStatus.shaky =>
        true,
      _ => false,
    };

/// One branch of the tree: a goal skill, its status, its bar and its open gate.
class SkillBranch {
  const SkillBranch({
    required this.skill,
    required this.status,
    required this.past,
    required this.gate,
  });

  final SmallGoal skill;
  final SkillStatus status;

  /// The skill's items that have left Learning: the length of its bar.
  final int past;

  /// The can-do of each gate skill not done yet (the id when no skill has it). Empty unless
  /// [status] is [SkillStatus.locked].
  final List<String> gate;

  /// The skill's items: the full length of its bar.
  int get total => skill.itemIds.length;
}

/// One big goal as a tree.
class GoalTree {
  const GoalTree(
      {required this.goal, required this.branches, required this.roots});

  final BigGoal goal;

  /// The goal's skills, end day first (ties by id).
  final List<SkillBranch> branches;

  /// The core skills the goal's skills build, in [CoreSkill] order.
  final List<CoreSkill> roots;

  /// The skills marked done: the crown.
  int get done => branches.where((b) => b.status == SkillStatus.done).length;
}

/// The tree of [goal] over every small goal in [smallGoals] and the item states [mastery].
/// Pure.
GoalTree goalTreeOf(BigGoal goal, Iterable<SmallGoal> smallGoals,
    Map<String, MasteryState> mastery) {
  final all = smallGoals.toList();
  final byId = {for (final s in all) s.id: s};
  bool left(String id) => leftLearning(mastery[id]);
  final skills = [
    for (final s in all)
      if (s.bigGoalId == goal.id) s
  ]..sort((a, b) {
      final byEnd = a.endDay.compareTo(b.endDay);
      return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
    });
  final branches = [
    for (final s in skills)
      () {
        final status = skillStatus(s, all, leftLearning: left);
        return SkillBranch(
          skill: s,
          status: status,
          past: itemsPastLearning(s, leftLearning: left),
          gate: status == SkillStatus.locked
              ? [for (final id in openGates(s, all)) byId[id]?.canDo ?? id]
              : const [],
        );
      }(),
  ];
  final roots = {for (final s in skills) ...s.roots};
  return GoalTree(
    goal: goal,
    branches: branches,
    roots: [
      for (final r in CoreSkill.values)
        if (roots.contains(r)) r
    ],
  );
}

/// The main goal among [bigGoals]: the active goal due first (ties by id), or null when no
/// goal is active.
BigGoal? mainGoalOf(Iterable<BigGoal> bigGoals) {
  final active = [
    for (final b in bigGoals)
      if (b.status == GoalStatus.active) b
  ]..sort((a, b) {
      final byDue = a.dueDay.compareTo(b.dueDay);
      return byDue != 0 ? byDue : a.id.compareTo(b.id);
    });
  return active.isEmpty ? null : active.first;
}

/// The crown: "2 of 7 skills done".
String crownLine(GoalTree tree) =>
    '${tree.done} of ${tree.branches.length} skills done';

/// The bar's words: "2 of 3 past Learning".
String pastLine(SkillBranch b) => '${b.past} of ${b.total} past Learning';

/// What a locked skill waits for: "Opens after: I can order."
String gateLine(SkillBranch b) => 'Opens after: ${b.gate.join(', ')}';

/// The name of a core skill on the roots.
String coreSkillName(CoreSkill s) => switch (s) {
      CoreSkill.words => 'Words',
      CoreSkill.kanji => 'Kanji',
      CoreSkill.grammar => 'Grammar',
      CoreSkill.listening => 'Listening',
      CoreSkill.conversation => 'Conversation',
    };

/// The status words under a branch. A growing skill has none: its bar says it.
String? statusLine(SkillBranch b) => switch (b.status) {
      SkillStatus.locked => gateLine(b),
      SkillStatus.growing => null,
      SkillStatus.ready => 'Every item has left Learning',
      SkillStatus.done => 'Done',
    };

/// Draws a dashed rounded border: the outline of a locked skill.
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter(
      {required this.color, this.radius = 12, this.dash = 6, this.gap = 4});

  final Color color;
  final double radius;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final outline = Path()
      ..addRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final PathMetric m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.dash != dash ||
      old.gap != gap;
}

/// One bar: [past] of [total] filled.
class SkillBar extends StatelessWidget {
  const SkillBar({super.key, required this.past, required this.total});

  final int past;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: t.canvasSunken),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: total == 0 ? 0 : (past / total).clamp(0.0, 1.0),
            child: ColoredBox(color: t.sage500),
          ),
        ]),
      ),
    );
  }
}

/// The goal tree screen. [goalId] null or empty shows the main goal.
class GoalTreeWidget extends StatefulWidget {
  const GoalTreeWidget(
      {super.key, this.goalId, this.goals, this.store, this.catalog});

  static String routeName = 'quietRoomGoalTree';
  static String routePath = '/quietRoomGoalTree';

  final String? goalId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Handed to the skill detail. Null loads the shipped catalog there.
  final ItemCatalog? catalog;

  @override
  State<GoalTreeWidget> createState() => _GoalTreeWidgetState();
}

class _GoalTreeWidgetState extends State<GoalTreeWidget> {
  GoalSource? _source;
  JpStore? _store;
  GoalTree? _tree;

  /// Whether the account holds any big goal, active or not.
  bool _anyGoal = false;
  bool _loaded = false;
  Object? _error;

  /// Bumped per load, so a load for a goal no longer shown is dropped.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GoalTreeWidget old) {
    super.didUpdateWidget(old);
    if (old.goalId != widget.goalId ||
        old.goals != widget.goals ||
        old.store != widget.store) {
      _source = null;
      _store = null;
      _tree = null;
      _loaded = false;
      _error = null;
      _load();
    }
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = _source ??= widget.goals ?? sharedGoalSource();
      final store = _store ??= widget.store ?? await sharedJpStore();
      final goals = await source.load();
      final mastery = await store.allMastery();
      final id = widget.goalId;
      final goal = id == null || id.isEmpty
          ? mainGoalOf(goals.bigGoals)
          : goals.bigGoals.where((b) => b.id == id).firstOrNull;
      if (mounted && load == _loads) {
        setState(() {
          _tree =
              goal == null ? null : goalTreeOf(goal, goals.smallGoals, mastery);
          _anyGoal = goals.bigGoals.isNotEmpty;
          _loaded = true;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  Future<void> _openSkill(SkillBranch b) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SkillDetailWidget(
        skillId: b.skill.id,
        goals: _source,
        store: _store,
        catalog: widget.catalog,
      ),
    ));
    if (mounted) await _load();
  }

  /// Opens the small goal setup for [goal] (goal_setup_widget.dart, Task 16).
  Future<void> _addSmall(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GoalSetupWidget(
        bigGoalId: goal.id,
        goals: _source,
        store: _store,
        catalog: widget.catalog,
      ),
    ));
    if (mounted) await _load();
  }

  /// The words of the button that opens the goal's upkeep, or null when its status offers no
  /// change (complete, or a status a later build wrote).
  static String? _upkeepLabel(GoalStatus s) => switch (s) {
        GoalStatus.active => 'Pause or drop',
        GoalStatus.paused => 'Take it up again or drop',
        GoalStatus.dropped => 'Take it up again',
        GoalStatus.complete || GoalStatus.unknown => null,
      };

  /// Opens pause, drop or take up again for [goal] (big_goal_widget.dart, Task 24).
  Future<void> _openUpkeep(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BigGoalWidget(goalId: goal.id, goals: _source),
    ));
    if (mounted) await _load();
  }

  /// Opens All goals, where a paused or dropped goal can be taken up again.
  Future<void> _openAllGoals() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AllGoalsWidget(
          goals: _source, store: _store, catalog: widget.catalog),
    ));
    if (mounted) await _load();
  }

  /// Opens the big goal setup for a first goal (big_goal_widget.dart, Task 24).
  Future<void> _setFirstGoal() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BigGoalWidget(goals: _source),
    ));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) =>
      QuietRoomNavFrame(current: QuietRoomTab.goals, child: _screen(context));

  Widget _screen(BuildContext context) {
    if (!_loaded) {
      return QrStudyScaffold(
          child: qrLoadingOr(context, _error, 'Could not open the goal:'));
    }
    final t = QuietRoomTokens.of(context);
    final tree = _tree;
    if (tree == null) {
      final id = widget.goalId;
      final none = id == null || id.isEmpty;
      return QrStudyScaffold(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  !none
                      ? kGoalMissingLine
                      : (_anyGoal ? kNoActiveGoalLine : kNoGoalLine),
                  style: qrText(t, size: 15, color: t.inkMuted)),
              if (none && _anyGoal) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  key: const ValueKey('tree-all-goals'),
                  onPressed: _openAllGoals,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, QuietRoomMetrics.targetMin),
                  ),
                  child: const Text('See all goals'),
                ),
              ],
              if (none && !_anyGoal) ...[
                const SizedBox(height: 14),
                FilledButton(
                  key: const ValueKey('tree-set-first-goal'),
                  onPressed: _setFirstGoal,
                  style: FilledButton.styleFrom(
                    backgroundColor: t.brand600,
                    foregroundColor: t.onBrand,
                    minimumSize: const Size(0, QuietRoomMetrics.targetMin),
                  ),
                  child: const Text(kSetFirstGoalLine),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return QrStudyScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          Text(tree.goal.endState, style: qrTitle(t, size: 24)),
          if (tree.goal.status == GoalStatus.active)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('tree-add-small'),
                onPressed: () => _addSmall(tree.goal),
                child: const Text('Add a small goal'),
              ),
            ),
          if (_upkeepLabel(tree.goal.status) case final label?)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('tree-upkeep'),
                onPressed: () => _openUpkeep(tree.goal),
                child: Text(label),
              ),
            ),
          const SizedBox(height: 12),
          _crown(t, tree),
          // The trunk runs from the crown past every branch to the roots.
          Stack(children: [
            Positioned(
              left: 14,
              top: 0,
              bottom: 0,
              child: Container(
                  key: const ValueKey('tree-trunk'),
                  width: 4,
                  color: t.brand300),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  for (final b in tree.branches) _branch(t, b),
                  _roots(t, tree),
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _crown(QuietRoomTokens t, GoalTree tree) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('tree-crown'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: t.goldSurface,
            border: Border.all(color: t.gold400),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(crownLine(tree),
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.inkStrong)),
        ),
      );

  Widget _branch(QuietRoomTokens t, SkillBranch b) {
    final locked = b.status == SkillStatus.locked;
    final status = statusLine(b);
    final body = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.skill.canDo,
              style: qrText(t,
                  size: 15,
                  weight: FontWeight.w600,
                  color: locked ? t.inkMuted : t.inkStrong)),
          const SizedBox(height: 8),
          SkillBar(
              key: ValueKey('tree-bar-${b.skill.id}'),
              past: b.past,
              total: b.total),
          const SizedBox(height: 4),
          Text(pastLine(b), style: qrText(t, size: 13, color: t.inkMuted)),
          if (status != null) ...[
            const SizedBox(height: 4),
            Text(status,
                style: qrText(t,
                    size: 13,
                    color: b.status == SkillStatus.done ? t.sage700 : t.ink)),
          ],
        ],
      ),
    );
    final card = locked
        ? CustomPaint(
            painter: DashedBorderPainter(color: t.borderControl), child: body)
        : DecoratedBox(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: body);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: ValueKey('tree-branch-${b.skill.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openSkill(b),
        child: Row(
          children: [
            // The branch leaves the trunk.
            Container(width: 14, height: 3, color: t.brand300),
            Expanded(child: card),
          ],
        ),
      ),
    );
  }

  Widget _roots(QuietRoomTokens t, GoalTree tree) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Container(width: 14, height: 3, color: t.brand300),
            Expanded(
              child: Container(
                key: const ValueKey('tree-roots'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceTinted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Roots',
                        style: qrText(t, size: 13, color: t.inkMuted)),
                    const SizedBox(height: 6),
                    if (tree.roots.isEmpty)
                      Text('No core skill named yet',
                          style: qrText(t, size: 13, color: t.inkMuted)),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final r in tree.roots)
                          Container(
                            key: ValueKey('tree-root-${r.name}'),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(coreSkillName(r),
                                style: qrText(t, size: 13, color: t.ink)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
