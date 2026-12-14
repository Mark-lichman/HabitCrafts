// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The goal tree (plan 2026-11-30, Task 15, End state 16; spec
// docs/learning-and-mastery-pathways.md, "Completion self-assessment" rules and "Good goals"
// rules). One big goal drawn as a tree, in the style of board 22 (plan 2026-12-11 onboarding,
// Task 11, D8):
//   * the milestone node: the goal's due day ([milestoneLine]) and its crown, its skills done,
//     "2 of 7 skills done", under the goal's end state;
//   * the trunk: a line down the middle from the milestone node to the roots row;
//   * the goal skills (small goals) as pills in gate order ([inGateOrder]), two to a row
//     ([pairsOf]), one each side of the trunk. Each pill holds its can-do, one bar of its items
//     past Learning ("2 of 3 past Learning"), what it adds, and its status. A locked skill's pill
//     is dashed, with its gate caption under it: "Opens after: I can order." A gate id that
//     names no skill stays shut and shows the id;
//   * the roots row: the core skills some skill on the tree adds to ([addsOf]), in [CoreSkill]
//     order, each with its colour dot (operator ruling 4A, 2026-12-13, Task 24). Kanji shows
//     only once an item kind adds to it, and no item kind does yet. Until the item kinds load,
//     the row lists the core skills the skills name, less Kanji.
// A goal that supports another ([BigGoal.supportsGoalId]) links up to the north star tree
// (north_star_tree_widget.dart, Task 10) with "Up to your north star".
// The quest tree board (MTQuestTree, plan 2026-12-06 design update, Task 6) draws each node:
//   * what it adds ([addsLine]): "adds 3 Grammar, 1 Conversation", each core skill with its
//     colour dot ([SkillDot], progress_marks.dart). The points rules (goal_model.dart) count
//     each item once and 1 Conversation for the can-do. A word counts toward Words and any
//     other item toward Grammar, as the small goal setup names the roots (`rootsOf`). In a
//     listening skill (Listening in its roots) each item counts toward Listening as well, so one
//     item adds to two core skills (#398, operator ruling 5B, 2026-12-13, Task 24);
//   * a done node: its day, the feeling picked in its latest "I did it" ([doneLine]), and the
//     "you said" tag of the self-reported can-do point;
//   * a ready node: a gold outline and an inline "I did it", which opens the self-assessment
//     (self_assessment_widget.dart);
//   * a status mark from the progress marks: a filled check when done, a ring while open, a
//     dashed ring while locked.
// Tapping a branch opens the skill detail (skill_detail_widget.dart): each item as Mastered,
// waiting or learning. On an active goal, "+ New small goal" at the bottom opens the small goal
// setup (goal_setup_widget.dart, Task 16). "Pause or drop" ("Take it up again or drop" on a
// paused goal, "Take it up again" on a dropped one) opens the goal's upkeep
// (big_goal_widget.dart, Task 24).
//
// The item kinds come from the course catalog. With no catalog passed, the tree shows first
// and loads the shipped catalog after, like the skill detail. Until it loads, or if it fails, no
// node says what it adds. The feelings come from the goal store's self-assessments; a source
// that is not a goal store has none, and a failed read shows no feeling.
//
// An item has left Learning when it waits for a surprise check or is Mastered ([leftLearning]).
// An item with no state yet, or a New one, is still in Learning, as in the goal model
// (`skillStatus`, goal_model.dart). No check date is shown anywhere on the tree.
//
// [goalTreeOf] is the pure read the screen shows. The screen loads the goals from [GoalSource]
// (the app's goal source by default, `sharedGoalSource`, goal_source.dart) and the item states from
// the study store. With no goal id it shows the main goal ([mainGoalOf]): the active goal due
// first. It listens to the live goals (`listenToGoals`, goal_source.dart, plan 2026-12-09, Task
// 2) and reloads when a goal or a self-assessment changes, so a skill saved on the web shows on
// an open phone.
//
// The tree is the Goals tab (plan 2026-12-06 design update, Task 1): it shows the shared Quiet
// Room nav bar ([QuietRoomNavBar]) in every state. With no goal named and no big goal at all,
// it says so and offers "Set your first goal", which opens the big goal setup. With big goals
// but none active, "See all goals" opens All goals. So the tab is never blank.
//
// Only the main goal's tree marks the Goals tab current: no goal named, or the main goal
// named while no goal supports another. A tree for any other goal (a paused goal, a second
// goal, a goal not on the account) marks no tab current, so its Goals tab takes a tap and opens
// the Goals tab page: the north star tree when any goal supports another, else the main goal's
// tree (Phase 1 ruling, End state 1; onboarding plan Task 10). With a north star, a named goal's
// tree is never the Goals tab page, so even the main goal's named tree marks no tab current
// and its Goals tab opens the north star tree (operator ruling 2A, 2026-12-13, Task 23).
//
// [shortTermGoalOf] is the goal Today's MAIN QUEST card shows: the active goal due first among
// those no active goal supports. Today opens its tree by name (operator ruling 1, Task 23).
//
// The tree wears the shared Quiet Room controls (quiet_room_controls.dart, plan 2026-12-09, Task
// 5): the goal's end state is a Quiet Room heading, "Pause or drop" is a quiet link, "I did it"
// and "Set your first goal" are primary buttons, "+ New small goal" and "See all goals" are
// secondary buttons. The tree shows a back arrow only when a screen sits below it
// (Navigator.canPop): a tree pushed from All goals has one, the router's Goals tab page has none
// (operator ruling, Checkpoint 2, 2026-12-10).
//
// An active goal offers "Build a starter tree" (starter_tree_widget.dart, plan 2026-12-09, Task
// 8): a primary button on a goal with no skills, a quiet link on a goal with skills.

import 'dart:async';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/progress_marks.dart' show MarkDot, MarkKind, SkillDot;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import 'all_goals_widget.dart' show AllGoalsWidget;
import 'big_goal_widget.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart';
import 'goal_source.dart';
import 'north_star_tree_widget.dart' show NorthStarTreeWidget;
import 'self_assessment_widget.dart'
    show SelfAssessmentWidget, assessmentsOf, kYouSaidTag;
import 'skill_detail_widget.dart';
import 'starter_tree_widget.dart' show StarterTreeWidget, kBuildStarterTreeLine;

/// Shown when the account holds no goal to draw.
const String kNoGoalLine = 'No goal yet.';

/// The call to action with no big goal, on the Goals tab and on Today's MAIN QUEST card.
const String kSetFirstGoalLine = 'Set your first goal';

/// Shown on the Goals tab when the account holds goals but none is active.
const String kNoActiveGoalLine = 'No goal is active.';

/// Shown when the goal the link names is not on the account.
const String kGoalMissingLine = 'This goal is not on your account.';

/// The button at the bottom of an active goal's tree that opens the small goal setup.
const String kNewSmallGoalLine = '+ New small goal';

/// The inline button on a ready skill that opens its self-assessment.
const String kIDidItLine = 'I did it';

/// The link on the tree of a goal that supports another, up to the north star tree.
const String kUpToNorthStarLine = 'Up to your north star';

/// Whether an item in [state] has left Learning: waiting for a surprise check, or Mastered. A
/// cached old-rule Shaky item reads as Mastered. No state yet is still Learning.
bool leftLearning(MasteryState? state) => switch (state?.status) {
      MasteryStatus.waiting ||
      MasteryStatus.mastered ||
      MasteryStatus.shaky =>
        true,
      _ => false,
    };

/// One branch of the tree: a goal skill, its status, its bar, its open gate, what it adds and,
/// once done, its latest self-assessment.
class SkillBranch {
  const SkillBranch({
    required this.skill,
    required this.status,
    required this.past,
    required this.gate,
    this.adds,
    this.assessment,
  });

  final SmallGoal skill;
  final SkillStatus status;

  /// The skill's items that have left Learning: the length of its bar.
  final int past;

  /// The can-do of each gate skill not done yet (the id when no skill has it). Empty unless
  /// [status] is [SkillStatus.locked].
  final List<String> gate;

  /// The points the skill adds per core skill, in [CoreSkill] order ([addsOf]). Null when no
  /// item kinds were known.
  final Map<CoreSkill, int>? adds;

  /// The latest "I did it" of a done skill (the highest day). Null unless [status] is
  /// [SkillStatus.done], or when the account holds none.
  final SelfAssessment? assessment;

  /// The skill's items: the full length of its bar.
  int get total => skill.itemIds.length;
}

/// The core skills one item of [kind] in [skill] counts toward: Words for a word and Grammar for
/// any other kind. In a listening skill (one whose roots hold Listening) the item counts toward
/// Listening too (#398, operator ruling 5B, 2026-12-13), so one item adds to two core skills.
/// Pure.
List<CoreSkill> itemCoresOf(SmallGoal skill, ItemKind kind) => [
      kind == ItemKind.word ? CoreSkill.words : CoreSkill.grammar,
      if (skill.roots.contains(CoreSkill.listening)) CoreSkill.listening,
    ];

/// The points [skill] adds per core skill, in [CoreSkill] order: one per item for each core
/// skill it counts toward ([itemCoresOf]), and 1 Conversation for its can-do. A word counts
/// toward Words and any other kind ([kindOf]) toward Grammar. In a listening skill each item
/// counts toward Listening as well. An item listed twice counts once. An item with no known
/// kind adds nothing. Pure.
Map<CoreSkill, int> addsOf(
    SmallGoal skill, ItemKind? Function(String itemId) kindOf) {
  final counts = <CoreSkill, int>{};
  for (final id in skill.itemIds.toSet()) {
    final kind = kindOf(id);
    if (kind == null) continue;
    for (final core in itemCoresOf(skill, kind)) {
      counts[core] = (counts[core] ?? 0) + 1;
    }
  }
  counts[CoreSkill.conversation] = (counts[CoreSkill.conversation] ?? 0) + 1;
  return {
    for (final c in CoreSkill.values)
      if (counts[c] case final n?) c: n
  };
}

/// One big goal as a tree.
class GoalTree {
  const GoalTree(
      {required this.goal, required this.branches, required this.roots});

  final BigGoal goal;

  /// The goal's skills in gate order ([inGateOrder]).
  final List<SkillBranch> branches;

  /// The core skills some skill adds to, in [CoreSkill] order (see [goalTreeOf]).
  final List<CoreSkill> roots;

  /// The skills marked done: the crown.
  int get done => branches.where((b) => b.status == SkillStatus.done).length;
}

/// The tree of [goal] over every small goal in [smallGoals] and the item states [mastery].
/// [kindOf] names each item's kind for what a node adds; null leaves [SkillBranch.adds] null.
/// [assessments] give each done skill its latest "I did it". Pure.
GoalTree goalTreeOf(BigGoal goal, Iterable<SmallGoal> smallGoals,
    Map<String, MasteryState> mastery,
    {ItemKind? Function(String itemId)? kindOf,
    Iterable<SelfAssessment> assessments = const []}) {
  final all = smallGoals.toList();
  final byId = {for (final s in all) s.id: s};
  final latest = <String, SelfAssessment>{};
  for (final a in assessments) {
    final seen = latest[a.smallGoalId];
    if (seen == null || a.day > seen.day) latest[a.smallGoalId] = a;
  }
  bool left(String id) => leftLearning(mastery[id]);
  final skills = inGateOrder([
    for (final s in all)
      if (s.bigGoalId == goal.id) s
  ]);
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
          adds: kindOf == null ? null : addsOf(s, kindOf),
          assessment: status == SkillStatus.done ? latest[s.id] : null,
        );
      }(),
  ];
  // The roots row lists the core skills some skill adds to (operator ruling 4A, 2026-12-13).
  // Until the item kinds are known it lists the core skills the skills name, less any no item
  // kind can add to (Kanji: no item kind is a kanji).
  final roots = kindOf == null
      ? {
          for (final s in skills) ...s.roots,
        }.where(_anItemCanAddTo)
      : {
          for (final b in branches)
            for (final e in b.adds!.entries)
              if (e.value > 0) e.key
        };
  return GoalTree(
    goal: goal,
    branches: branches,
    roots: [
      for (final r in CoreSkill.values)
        if (roots.contains(r)) r
    ],
  );
}

/// Whether any skill can add to [core] ([addsOf]): Kanji is out, since no item kind is a kanji.
bool _anItemCanAddTo(CoreSkill core) => core != CoreSkill.kanji;

/// [skills] in gate order: each skill after the skills its gate names, and otherwise end day
/// first (ties by id). A gate id that names none of [skills] orders nothing. A gate cycle a
/// broken save left takes the first remaining skill by end day, so each skill shows once.
/// Pure.
List<SmallGoal> inGateOrder(Iterable<SmallGoal> skills) {
  final left = skills.toList()
    ..sort((a, b) {
      final byEnd = a.endDay.compareTo(b.endDay);
      return byEnd != 0 ? byEnd : a.id.compareTo(b.id);
    });
  final ids = {for (final s in left) s.id};
  final placed = <String>{};
  final out = <SmallGoal>[];
  while (left.isNotEmpty) {
    final free = left.indexWhere(
        (s) => s.gate.every((g) => !ids.contains(g) || placed.contains(g)));
    final next = left.removeAt(free < 0 ? 0 : free);
    placed.add(next.id);
    out.add(next);
  }
  return out;
}

/// [xs] two to a row, in order. The last row holds one when [xs] is odd. Pure.
List<List<T>> pairsOf<T>(List<T> xs) => [
      for (var i = 0; i < xs.length; i += 2)
        xs.sublist(i, i + 2 > xs.length ? xs.length : i + 2)
    ];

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

/// The short-term goal among [bigGoals]: the goal in progress that Today's MAIN QUEST card
/// shows (operator ruling 1, 2026-12-13). Among the active goals that no other active goal
/// supports ([BigGoal.supportsGoalId]), the one due first (ties by id). A north star that an
/// active goal supports gives way to that goal. With no link every active goal qualifies, so it
/// is [mainGoalOf]. If a cycle a broken save left rules out every active goal, it falls back to
/// [mainGoalOf]. Null when no goal is active. Pure.
BigGoal? shortTermGoalOf(Iterable<BigGoal> bigGoals) {
  final active = [
    for (final b in bigGoals)
      if (b.status == GoalStatus.active) b
  ];
  final supported = {
    for (final b in active) supportedGoalOf(b, active)?.id,
  };
  return mainGoalOf([
        for (final b in active)
          if (!supported.contains(b.id)) b
      ]) ??
      mainGoalOf(active);
}

/// The crown: "2 of 7 skills done".
String crownLine(GoalTree tree) =>
    '${tree.done} of ${tree.branches.length} skills done';

/// The milestone node's day: "Due Fri, Jan 9", the goal's due day.
String milestoneLine(GoalTree tree) => 'Due ${dayLabel(tree.goal.dueDay)}';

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

/// What a node adds: "adds 3 Grammar, 1 Conversation". Null when no item kinds were known.
String? addsLine(SkillBranch b) => switch (b.adds) {
      final adds? => 'adds ${[
          for (final e in adds.entries) '${e.value} ${coreSkillName(e.key)}'
        ].join(', ')}',
      null => null,
    };

/// A done node's line: "Done Thu, Dec 4 · felt proud", or "Done Thu, Dec 4" with no feeling
/// on record. Null for a skill not done.
String? doneLine(SkillBranch b) {
  final day = b.skill.doneDay;
  if (b.status != SkillStatus.done || day == null) return null;
  final feeling = b.assessment?.feeling.trim() ?? '';
  return feeling.isEmpty
      ? 'Done ${dayLabel(day)}'
      : 'Done ${dayLabel(day)} · felt $feeling';
}

/// The status words in a skill's pill. A growing skill has none: its bar says it. A locked
/// skill has none: its gate caption ([gateLine]) sits under the pill. A done skill shows
/// [doneLine].
String? statusLine(SkillBranch b) => switch (b.status) {
      SkillStatus.locked => null,
      SkillStatus.growing => null,
      SkillStatus.ready => 'Every item has left Learning',
      SkillStatus.done => doneLine(b),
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
  ItemCatalog? _catalog;
  GoalTree? _tree;

  /// What the tree was drawn from, kept so the catalog's late load can redraw it.
  BigGoal? _goal;
  List<SmallGoal> _smallGoals = const [];
  Map<String, MasteryState> _mastery = const {};
  List<SelfAssessment> _assessments = const [];

  /// Whether the account holds any big goal, active or not.
  bool _anyGoal = false;

  /// Whether this tree marks the Goals tab current: no goal named, or the main goal named while
  /// no goal supports another.
  bool _isMain = false;

  /// Whether the goal shown supports another goal on the account, so its tree links up to the
  /// north star tree.
  bool _supportsAnother = false;
  bool _loaded = false;
  Object? _error;

  /// Bumped per load, so a load for a goal no longer shown is dropped.
  int _loads = 0;

  /// Reloads the tree when a goal changes on this or another device (plan 2026-12-09, Task 2).
  StreamSubscription<GoalSnapshot>? _live;

  static bool _noGoalNamed(String? id) => id == null || id.isEmpty;

  @override
  void initState() {
    super.initState();
    _isMain = _noGoalNamed(widget.goalId);
    _load();
    _listen();
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  /// Listens to the source [_load] resolved, inside its try. With none, [_load] has already
  /// reported why, so a source failure never throws out of the widget lifecycle.
  void _listen() {
    _live?.cancel();
    _live = null;
    final source = _source;
    if (source == null) return;
    _live = listenToGoals(source, () {
      if (mounted) _load();
    }, reason: 'on the goal tree');
  }

  @override
  void didUpdateWidget(GoalTreeWidget old) {
    super.didUpdateWidget(old);
    if (old.goalId != widget.goalId ||
        old.goals != widget.goals ||
        old.store != widget.store ||
        old.catalog != widget.catalog) {
      _source = null;
      _store = null;
      _catalog = null;
      _tree = null;
      _isMain = _noGoalNamed(widget.goalId);
      _loaded = false;
      _error = null;
      _load();
      if (old.goals != widget.goals) _listen();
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
      final main = mainGoalOf(goals.bigGoals);
      final goal = _noGoalNamed(id)
          ? main
          : goals.bigGoals.where((b) => b.id == id).firstOrNull;
      final assessments =
          goal == null ? const <SelfAssessment>[] : await _feelings(source);
      if (mounted && load == _loads) {
        setState(() {
          _catalog ??= widget.catalog;
          _goal = goal;
          _smallGoals = goals.smallGoals;
          _mastery = mastery;
          _assessments = assessments;
          _tree = _draw();
          _anyGoal = goals.bigGoals.isNotEmpty;
          _supportsAnother =
              goal != null && supportedGoalOf(goal, goals.bigGoals) != null;
          // Operator ruling 2A (2026-12-13): with a north star the Goals tab page is the north
          // star tree, so a named goal's tree is not that page.
          _isMain = _noGoalNamed(id) ||
              (main != null &&
                  main.id == id &&
                  !goals.bigGoals
                      .any((b) => supportedGoalOf(b, goals.bigGoals) != null));
          _loaded = true;
        });
      }
      // A later load (a live goal change, or a screen that returned) took over: it loads the
      // catalog if one is needed.
      if (!mounted || load != _loads) return;
      final anyItem = goals.smallGoals
          .any((s) => s.bigGoalId == goal?.id && s.itemIds.isNotEmpty);
      if (goal != null && anyItem && _catalog == null) {
        await _loadCatalog(load);
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// The tree of the loaded goal, or null with none.
  GoalTree? _draw() {
    final goal = _goal;
    final catalog = _catalog;
    return goal == null
        ? null
        : goalTreeOf(goal, _smallGoals, _mastery,
            kindOf: catalog == null ? null : (id) => catalog.byId(id)?.kind,
            assessments: _assessments);
  }

  /// The account's self-assessments, for the feeling on each done node. A failed read shows no
  /// feeling and still draws the tree.
  Future<List<SelfAssessment>> _feelings(GoalSource source) async {
    try {
      return await assessmentsOf(source);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree feelings');
      return const [];
    }
  }

  /// Loads the shipped catalog for what each node adds, after the tree shows. Until it loads, or
  /// if it fails, no node says what it adds.
  Future<void> _loadCatalog(int load) async {
    try {
      final catalog = await ItemCatalog.load();
      if (mounted && load == _loads) {
        setState(() {
          _catalog = catalog;
          _tree = _draw();
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree catalog');
    }
  }

  Future<void> _openSkill(SkillBranch b) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SkillDetailWidget(
        skillId: b.skill.id,
        goals: _source,
        store: _store,
        catalog: _catalog,
      ),
    ));
    if (mounted) await _load();
  }

  /// Opens "I did it" for a ready skill (self_assessment_widget.dart).
  Future<void> _openIDidIt(SkillBranch b) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SelfAssessmentWidget(
        skillId: b.skill.id,
        goals: _source,
        store: _store,
        catalog: _catalog,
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
        catalog: _catalog,
      ),
    ));
    if (mounted) await _load();
  }

  /// Opens the starter tree for [goal] (starter_tree_widget.dart, plan 2026-12-09, Task 8).
  Future<void> _openStarterTree(BigGoal goal) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => StarterTreeWidget(
        bigGoalId: goal.id,
        goals: _source,
        store: _store,
        catalog: _catalog ?? widget.catalog,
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

  /// Opens the north star tree (north_star_tree_widget.dart, plan 2026-12-11 onboarding, Task
  /// 10), the level above a goal that supports another.
  Future<void> _openNorthStar() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NorthStarTreeWidget(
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
  Widget build(BuildContext context) => QuietRoomNavFrame(
      current: _isMain ? QuietRoomTab.goals : null, child: _screen(context));

  Widget _screen(BuildContext context) {
    // A back arrow shows when a screen sits below this one to go back to (Navigator.canPop):
    // a tree pushed from All goals has one, the router's tab page has none (operator ruling,
    // Checkpoint 2, 2026-12-10). The nav bar moves between tabs either way.
    final back = Navigator.canPop(context);
    if (!_loaded) {
      return QrStudyScaffold(
          showBack: back,
          child: qrLoadingOr(context, _error, 'Could not open the goal:'));
    }
    final t = QuietRoomTokens.of(context);
    final tree = _tree;
    if (tree == null) {
      final id = widget.goalId;
      final none = id == null || id.isEmpty;
      return QrStudyScaffold(
        showBack: back,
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
                QrSecondaryButton(
                  key: const ValueKey('tree-all-goals'),
                  label: 'See all goals',
                  onPressed: _openAllGoals,
                ),
              ],
              if (none && !_anyGoal) ...[
                const SizedBox(height: 14),
                QrPrimaryButton(
                  key: const ValueKey('tree-set-first-goal'),
                  label: kSetFirstGoalLine,
                  onPressed: _setFirstGoal,
                ),
              ],
            ],
          ),
        ),
      );
    }
    return QrStudyScaffold(
      showBack: back,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        children: [
          QrHeading(tree.goal.endState, size: 24),
          if (_supportsAnother)
            Align(
              alignment: Alignment.centerLeft,
              child: QrQuietLink(
                key: const ValueKey('tree-up'),
                label: kUpToNorthStarLine,
                onPressed: _openNorthStar,
              ),
            ),
          if (_upkeepLabel(tree.goal.status) case final label?)
            Align(
              alignment: Alignment.centerLeft,
              child: QrQuietLink(
                key: const ValueKey('tree-upkeep'),
                label: label,
                onPressed: () => _openUpkeep(tree.goal),
              ),
            ),
          const SizedBox(height: 12),
          // The trunk runs down the middle from the milestone node past every pair of skill
          // pills to the roots row.
          Stack(children: [
            Positioned.fill(
              child: Center(
                child: SizedBox(
                  key: const ValueKey('tree-trunk'),
                  width: _trunkWidth,
                  height: double.infinity,
                  child: ColoredBox(color: t.brand300),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _milestone(t, tree),
                const SizedBox(height: 16),
                for (final pair in pairsOf(tree.branches)) _pair(t, pair),
                _roots(t, tree),
              ],
            ),
          ]),
          if (tree.goal.status == GoalStatus.active) ...[
            const SizedBox(height: 16),
            // A goal with no skills offers a starter tree as its call to action. A goal with
            // skills keeps it as a quiet link.
            Align(
              alignment: Alignment.centerLeft,
              child: tree.branches.isEmpty
                  ? QrPrimaryButton(
                      key: const ValueKey('tree-starter'),
                      label: kBuildStarterTreeLine,
                      onPressed: () => _openStarterTree(tree.goal),
                    )
                  : QrQuietLink(
                      key: const ValueKey('tree-starter'),
                      label: kBuildStarterTreeLine,
                      onPressed: () => _openStarterTree(tree.goal),
                    ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: QrSecondaryButton(
                key: const ValueKey('tree-add-small'),
                label: kNewSmallGoalLine,
                onPressed: () => _addSmall(tree.goal),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The trunk's width, and the stub that joins a pill to it.
  static const double _trunkWidth = 4;
  static const double _stub = 10;

  /// The pill's corner radius: a capsule.
  static const double _pillRadius = 24;

  /// The milestone node at the top of the trunk: the goal's due day and its crown, "1 of 3
  /// skills done".
  Widget _milestone(QuietRoomTokens t, GoalTree tree) => Center(
        child: Container(
          key: const ValueKey('tree-milestone'),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: t.goldSurface,
            border: Border.all(color: t.gold400, width: 2),
            borderRadius: BorderRadius.circular(_pillRadius),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.flag_rounded, size: 18, color: t.gold500),
              const SizedBox(width: 6),
              Text(milestoneLine(tree),
                  style: qrText(t, size: 13, color: t.inkMuted)),
            ]),
            const SizedBox(height: 2),
            KeyedSubtree(
              key: const ValueKey('tree-crown'),
              child: Text(crownLine(tree),
                  textAlign: TextAlign.center,
                  style: qrText(t,
                      size: 15, weight: FontWeight.w600, color: t.inkStrong)),
            ),
          ]),
        ),
      );

  /// One row of the tree: two skill pills, one each side of the trunk, or one on the left.
  Widget _pair(QuietRoomTokens t, List<SkillBranch> pair) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _branch(t, pair.first, left: true)),
            const SizedBox(width: _trunkWidth),
            Expanded(
                child: pair.length > 1
                    ? _branch(t, pair[1], left: false)
                    : const SizedBox.shrink()),
          ],
        ),
      );

  /// The node's status mark, from the progress marks: a filled check when done, a gold ring
  /// when ready, a ring while growing, a dashed ring while locked.
  Widget _mark(QuietRoomTokens t, SkillBranch b) => switch (b.status) {
        SkillStatus.done => MarkDot(
            kind: MarkKind.filled,
            // The hero pair holds in both palettes.
            color: t.heroFill,
            size: 20,
            child: Icon(Icons.check, size: 12, color: t.heroInk)),
        SkillStatus.ready =>
          MarkDot(kind: MarkKind.ring, color: t.gold500, size: 20),
        SkillStatus.growing =>
          MarkDot(kind: MarkKind.ring, color: t.sage600, size: 20),
        SkillStatus.locked =>
          MarkDot(kind: MarkKind.dashed, color: t.borderControl, size: 20),
      };

  Widget _adds(QuietRoomTokens t, SkillBranch b) {
    final line = addsLine(b);
    final adds = b.adds;
    if (line == null || adds == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        for (final s in adds.keys) ...[
          SkillDot(skill: s),
          const SizedBox(width: 3),
        ],
        const SizedBox(width: 3),
        Flexible(
            child: Text(line, style: qrText(t, size: 13, color: t.inkMuted))),
      ]),
    );
  }

  /// One skill as a pill joined to the trunk by a stub, [left] or right of it. A locked skill's
  /// pill is dashed, with its gate caption under it.
  Widget _branch(QuietRoomTokens t, SkillBranch b, {required bool left}) {
    final locked = b.status == SkillStatus.locked;
    final ready = b.status == SkillStatus.ready;
    final done = b.status == SkillStatus.done;
    final status = statusLine(b);
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Semantics(
                label: switch (b.status) {
                  SkillStatus.done => 'Done',
                  SkillStatus.ready => 'Ready',
                  SkillStatus.growing => 'Growing',
                  SkillStatus.locked => 'Locked',
                },
                child: ExcludeSemantics(child: _mark(t, b))),
            const SizedBox(width: 8),
            Expanded(
              child: Text(b.skill.canDo,
                  style: qrText(t,
                      size: 15,
                      weight: FontWeight.w600,
                      color: locked ? t.inkMuted : t.inkStrong)),
            ),
          ]),
          const SizedBox(height: 8),
          SkillBar(
              key: ValueKey('tree-bar-${b.skill.id}'),
              past: b.past,
              total: b.total),
          const SizedBox(height: 4),
          Text(pastLine(b), style: qrText(t, size: 13, color: t.inkMuted)),
          _adds(t, b),
          if (status != null) ...[
            const SizedBox(height: 4),
            Text(status,
                style: qrText(t, size: 13, color: done ? t.sage700 : t.ink)),
          ],
          if (done) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: ValueKey('tree-you-said-${b.skill.id}'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: t.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(kYouSaidTag,
                    style: qrText(t, size: 12, color: t.inkMuted)),
              ),
            ),
          ],
          if (ready) ...[
            const SizedBox(height: 10),
            QrPrimaryButton(
              key: ValueKey('tree-did-it-${b.skill.id}'),
              label: kIDidItLine,
              onPressed: () => _openIDidIt(b),
            ),
          ],
        ],
      ),
    );
    final card = locked
        ? CustomPaint(
            key: ValueKey('tree-card-${b.skill.id}'),
            painter: DashedBorderPainter(
                color: t.borderControl, radius: _pillRadius),
            child: body)
        : DecoratedBox(
            key: ValueKey('tree-card-${b.skill.id}'),
            decoration: BoxDecoration(
              color: ready ? t.goldSurface : t.surface,
              border: ready
                  ? Border.all(color: t.gold500, width: 2)
                  : Border.all(color: t.border),
              borderRadius: BorderRadius.circular(_pillRadius),
            ),
            child: body);
    // The stub that joins the pill to the trunk, on the trunk's side.
    final stub = Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Container(width: _stub, height: 3, color: t.brand300),
    );
    return InkWell(
      key: ValueKey('tree-branch-${b.skill.id}'),
      borderRadius: BorderRadius.circular(_pillRadius),
      onTap: () => _openSkill(b),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!left) stub,
              Expanded(child: card),
              if (left) stub,
            ],
          ),
          if (locked)
            Padding(
              key: ValueKey('tree-gate-${b.skill.id}'),
              padding: EdgeInsets.fromLTRB(
                  left ? 14 : _stub + 14, 4, left ? _stub + 14 : 14, 0),
              child: Text(gateLine(b),
                  style: qrText(t, size: 12, color: t.inkMuted)
                      .copyWith(fontStyle: FontStyle.italic)),
            ),
        ],
      ),
    );
  }

  /// The roots row at the foot of the trunk: the core skills some skill adds to
  /// ([GoalTree.roots]), each with its colour dot.
  Widget _roots(QuietRoomTokens t, GoalTree tree) => Container(
        key: const ValueKey('tree-roots'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surfaceTinted,
          borderRadius: BorderRadius.circular(_pillRadius),
        ),
        child: Column(
          children: [
            Text('Roots', style: qrText(t, size: 13, color: t.inkMuted)),
            const SizedBox(height: 6),
            if (tree.roots.isEmpty)
              Text('No core skill named yet',
                  style: qrText(t, size: 13, color: t.inkMuted)),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final r in tree.roots)
                  Container(
                    key: ValueKey('tree-root-${r.name}'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(_pillRadius),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SkillDot(skill: r),
                      const SizedBox(width: 6),
                      Text(coreSkillName(r),
                          style: qrText(t, size: 13, color: t.ink)),
                    ]),
                  ),
              ],
            ),
          ],
        ),
      );
}
