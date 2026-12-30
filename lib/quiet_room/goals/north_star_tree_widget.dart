// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Big tree (plan 2026-12-11 onboarding, Task 10, #394, D8; plan 2026-12-26 two trees and design
// gaps, Task 2.2, #639, PIN-20; boards 21 and BigTree of the Target Design canvas). A big goal
// may support another big goal ([BigGoal.supportsGoalId], goal_model.dart). The goal at the top
// of a chain of such links is a north star. The page is titled [kNorthStarTitle] and draws:
//   * each north star: a gold node with the goal's end state, at the top;
//   * its trunk: a line from the north star down past its branches, drawn by the shared trunk
//     ([TreeTrunk], tree_trunk.dart, plan 2026-12-26, Task 1.1);
//   * a branch per supporting goal: its end state, its skills done ("1 of 2 skills done") and
//     its status when it is not active. A goal that supports a supporting goal hangs under that
//     goal as a branch of its own, one level in;
//   * every goal on no chain as a branch of its own trunk ([looseGoalsOf]), active first, then
//     due first;
//   * "See all goals", which opens All goals, and [kAddGoalOrSkillLine], which opens the big
//     goal setup, or with an active goal offers a new goal or a skill for the main goal.
// Tapping the north star or a branch opens that goal's Little tree (goal_tree_widget.dart).
//
// The page is the Goals tab (quiet_room_nav_bar.dart): nav.dart builds it for
// `/quietRoomGoalTree` with no goal named. It is the Big tree in every case, with no goal, with
// no link and with a north star, so it never hands the tab to a goal's Little tree. It listens
// to the live goals (`listenToGoals`, goal_source.dart), so a goal saved on another device
// shows.
//
// [northStarsOf] is the pure read of the chains. A link to a goal not on the account, or to the
// goal itself, is no link. A cycle a broken save left on the account draws each goal once.

import 'dart:async';

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/tree/tree_trunk.dart';
import 'all_goals_widget.dart' show AllGoalsWidget, goalStatusLabel;
import 'big_goal_widget.dart' show BigGoalWidget;
import 'goal_model.dart';
import 'goal_setup_widget.dart' show GoalSetupWidget;
import 'goal_source.dart';
import 'goal_tree_widget.dart' show GoalTreeWidget, kNoGoalLine, mainGoalOf;

/// The Big tree's title, on the Goals tab (board BigTree, #639).
const String kNorthStarTitle = 'Your goals';

/// The add action at the foot of the Big tree, in every case (board BigTree, #639).
const String kAddGoalOrSkillLine = '+ Add a goal or a skill';

/// The two choices the add action offers when a goal is active.
const String kAddAGoalLine = 'A new goal';
const String kAddASkillLine = 'A skill for your main goal';

/// One goal on the north star tree, with the goals that support it.
class NorthStarNode {
  const NorthStarNode({
    required this.goal,
    required this.supporters,
    required this.skills,
    required this.done,
  });

  final BigGoal goal;

  /// The goals that support [goal], due first (ties by id).
  final List<NorthStarNode> supporters;

  /// The goal's skills (small goals), and how many of them are done.
  final int skills;
  final int done;

  /// This node and every node under it, this one first.
  Iterable<NorthStarNode> get all sync* {
    yield this;
    for (final s in supporters) {
      yield* s.all;
    }
  }
}

/// "1 of 2 skills done".
String skillsDoneLine(NorthStarNode node) =>
    '${node.done} of ${node.skills} skills done';

int _byDue(BigGoal a, BigGoal b) {
  final byDue = a.dueDay.compareTo(b.dueDay);
  return byDue != 0 ? byDue : a.id.compareTo(b.id);
}

/// The north stars of [goals]: each goal at the top of a chain of supported goals, with every
/// goal under it. Active first, then due first (ties by id). Empty when no goal supports
/// another. Each goal shows once, even in a cycle a broken save left. Pure.
List<NorthStarNode> northStarsOf(GoalSnapshot goals) {
  final big = goals.bigGoals;
  BigGoal top(BigGoal g) {
    final seen = {g.id};
    var at = g;
    while (true) {
      final up = supportedGoalOf(at, big);
      if (up == null || !seen.add(up.id)) return at;
      at = up;
    }
  }

  final tops = <String, BigGoal>{};
  for (final g in big) {
    if (supportedGoalOf(g, big) == null) continue;
    final t = top(g);
    tops[t.id] = t;
  }
  final roots = tops.values.toList()
    ..sort((a, b) {
      final aActive = a.status == GoalStatus.active ? 0 : 1;
      final bActive = b.status == GoalStatus.active ? 0 : 1;
      return aActive != bActive ? aActive - bActive : _byDue(a, b);
    });

  final placed = <String>{};
  NorthStarNode node(BigGoal g) {
    final children = [
      for (final c in big)
        if (supportedGoalOf(c, big)?.id == g.id) c
    ]..sort(_byDue);
    final skills = [
      for (final s in goals.smallGoals)
        if (s.bigGoalId == g.id) s
    ];
    return NorthStarNode(
      goal: g,
      supporters: [
        for (final c in children)
          if (placed.add(c.id)) node(c)
      ],
      skills: skills.length,
      done: skills.where((s) => s.isDone).length,
    );
  }

  return [
    for (final r in roots)
      if (placed.add(r.id)) node(r)
  ];
}

/// The goals of [goals] on no chain of [stars] ([northStarsOf]), each a node with no
/// supporters: active first, then due first (ties by id). Pure.
List<NorthStarNode> looseGoalsOf(
    GoalSnapshot goals, Iterable<NorthStarNode> stars) {
  final placed = {
    for (final s in stars)
      for (final n in s.all) n.goal.id
  };
  final loose = [
    for (final g in goals.bigGoals)
      if (!placed.contains(g.id)) g
  ]..sort((a, b) {
      final aActive = a.status == GoalStatus.active ? 0 : 1;
      final bActive = b.status == GoalStatus.active ? 0 : 1;
      return aActive != bActive ? aActive - bActive : _byDue(a, b);
    });
  return [
    for (final g in loose)
      () {
        final skills = [
          for (final s in goals.smallGoals)
            if (s.bigGoalId == g.id) s
        ];
        return NorthStarNode(
          goal: g,
          supporters: const [],
          skills: skills.length,
          done: skills.where((s) => s.isDone).length,
        );
      }(),
  ];
}

/// The Goals tab: the Big tree, with every goal on it.
class NorthStarTreeWidget extends StatefulWidget {
  const NorthStarTreeWidget({super.key, this.goals, this.store, this.catalog});

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Handed to each goal's tree. Null uses the app's one shared store there.
  final JpStore? store;

  /// Handed to each goal's tree. Null loads the shipped catalog there.
  final ItemCatalog? catalog;

  @override
  State<NorthStarTreeWidget> createState() => _NorthStarTreeWidgetState();
}

class _NorthStarTreeWidgetState extends State<NorthStarTreeWidget> {
  GoalSource? _source;
  List<NorthStarNode> _stars = const [];

  /// The goals on no chain ([looseGoalsOf]).
  List<NorthStarNode> _loose = const [];

  /// The main goal ([mainGoalOf]), which the add action's skill choice adds to.
  BigGoal? _main;
  bool _loaded = false;
  Object? _error;

  /// Bumped per load, so a late load is dropped.
  int _loads = 0;

  /// Reloads the page when a goal changes on this or another device.
  StreamSubscription<GoalSnapshot>? _live;

  @override
  void initState() {
    super.initState();
    _load();
    _listen();
  }

  @override
  void didUpdateWidget(NorthStarTreeWidget old) {
    super.didUpdateWidget(old);
    if (old.goals != widget.goals) {
      _source = null;
      _loaded = false;
      _error = null;
      _load();
      _listen();
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  /// Listens to the source [_load] resolved. With none, [_load] has already reported why.
  void _listen() {
    _live?.cancel();
    _live = null;
    final source = _source;
    if (source == null) return;
    _live = listenToGoals(source, () {
      if (mounted) _load();
    }, reason: 'on the north star tree');
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final source = _source ??= widget.goals ?? sharedGoalSource();
      final goals = await source.load();
      if (mounted && load == _loads) {
        setState(() {
          _stars = northStarsOf(goals);
          _loose = looseGoalsOf(goals, _stars);
          _main = mainGoalOf(goals.bigGoals);
          _loaded = true;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the north star tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// Opens [goal]'s tree (goal_tree_widget.dart).
  Future<void> _open(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GoalTreeWidget(
        goalId: goal.id,
        goals: _source,
        store: widget.store,
        catalog: widget.catalog,
      ),
    ));
    if (mounted) await _load();
  }

  Future<void> _openAllGoals() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AllGoalsWidget(
          goals: _source, store: widget.store, catalog: widget.catalog),
    ));
    if (mounted) await _load();
  }

  /// Opens [screen] over the Big tree, then loads the goals again.
  Future<void> _push(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load();
  }

  /// [kAddGoalOrSkillLine]: with no active goal it opens the big goal setup. With one, it asks
  /// whether to add a new goal or a skill for the main goal (the small goal setup).
  Future<void> _add() async {
    final main = _main;
    final newGoal = BigGoalWidget(goals: _source, store: widget.store);
    if (main == null) return _push(newGoal);
    final pick = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              QrSecondaryButton(
                key: const ValueKey('north-add-goal'),
                label: kAddAGoalLine,
                onPressed: () => Navigator.of(sheet).pop(false),
              ),
              const SizedBox(height: 10),
              QrSecondaryButton(
                key: const ValueKey('north-add-skill'),
                label: kAddASkillLine,
                onPressed: () => Navigator.of(sheet).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || pick == null) return;
    await _push(pick
        ? GoalSetupWidget(
            bigGoalId: main.id,
            goals: _source,
            store: widget.store,
            catalog: widget.catalog)
        : newGoal);
  }

  // The Big tree is the Goals tab page in every case (#639): it never hands the tab to a goal's
  // Little tree.
  @override
  Widget build(BuildContext context) =>
      QuietRoomNavFrame(current: QuietRoomTab.goals, child: _screen(context));

  Widget _screen(BuildContext context) {
    final back = Navigator.canPop(context);
    if (!_loaded) {
      return QrStudyScaffold(
          showBack: back,
          child: qrLoadingOr(context, _error, 'Could not open your goals:'));
    }
    final t = QuietRoomTokens.of(context);
    return QrStudyScaffold(
      showBack: back,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          const QrHeading(kNorthStarTitle, size: 24),
          const SizedBox(height: 12),
          for (final star in _stars) ...[
            _star(t, star),
            const SizedBox(height: 20),
          ],
          // The goals on no chain, each a branch of one trunk.
          if (_loose.isNotEmpty) ...[
            TreeTrunk(
              trunkKey: const ValueKey('north-loose-trunk'),
              width: _trunkWidth,
              left: _trunkInset,
              bottom: 12,
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Column(
                  key: const ValueKey('north-loose'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final g in _loose) _branch(t, g)],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_stars.isEmpty && _loose.isEmpty)
            Text(kNoGoalLine,
                key: const ValueKey('north-no-goal'),
                style: qrText(t, size: 15, color: t.inkMuted))
          else
            Align(
              alignment: Alignment.centerLeft,
              child: QrQuietLink(
                key: const ValueKey('north-all-goals'),
                label: 'See all goals',
                onPressed: _openAllGoals,
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: QrSecondaryButton(
              key: const ValueKey('north-add'),
              label: kAddGoalOrSkillLine,
              onPressed: () => unawaited(_add()),
            ),
          ),
        ],
      ),
    );
  }

  /// One north star: its node, then the trunk with a branch per supporting goal.
  Widget _star(QuietRoomTokens t, NorthStarNode star) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('north-star-${star.goal.id}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _open(star.goal),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.goldSurface,
                border: Border.all(color: t.gold400, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                Icon(Icons.star_rounded, color: t.gold500, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(star.goal.endState,
                          style: qrText(t,
                              size: 17,
                              weight: FontWeight.w600,
                              color: t.inkStrong)),
                      const SizedBox(height: 4),
                      Text(_detail(star),
                          style: qrText(t, size: 13, color: t.inkMuted)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
          _supporters(t, star, key: const ValueKey('north-trunk')),
        ],
      );

  /// The goals that support [node], each a branch off a trunk line.
  Widget _supporters(QuietRoomTokens t, NorthStarNode node, {Key? key}) =>
      TreeTrunk(
        trunkKey: key,
        width: _trunkWidth,
        left: _trunkInset,
        bottom: 12,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Column(
            key: ValueKey('north-supporters-${node.goal.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              for (final s in node.supporters) _branch(t, s),
            ],
          ),
        ),
      );

  /// The trunk's width here, thinner than the goal tree's.
  static const double _trunkWidth = 3;

  /// A branch's twig length.
  static const double _branchLength = 14;

  /// The trunk's inset from the left edge, kept apart from the twig length.
  static const double _trunkInset = 14;

  /// The line under a goal's end state: its skills done, and its status when not active.
  static String _detail(NorthStarNode node) {
    final status = goalStatusLabel(node.goal.status);
    final done = skillsDoneLine(node);
    return status == null ? done : '$done · $status';
  }

  Widget _branch(QuietRoomTokens t, NorthStarNode node) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              // The branch leaves the trunk.
              const TreeTwig(length: _branchLength),
              Expanded(
                child: InkWell(
                  key: ValueKey('north-branch-${node.goal.id}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _open(node.goal),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.surface,
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(node.goal.endState,
                            style: qrText(t,
                                size: 15,
                                weight: FontWeight.w600,
                                color: node.goal.status == GoalStatus.active
                                    ? t.inkStrong
                                    : t.inkMuted)),
                        const SizedBox(height: 4),
                        Text(_detail(node),
                            style: qrText(t, size: 13, color: t.inkMuted)),
                      ],
                    ),
                  ),
                ),
              ),
            ]),
          ),
          if (node.supporters.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: _supporters(t, node),
            ),
        ],
      );
}
