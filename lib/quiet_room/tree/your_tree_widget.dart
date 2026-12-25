// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Your tree (plan 2026-12-16-lessons-and-learning-tree, Task 11, D5, D13, End state 7),
// drawn from board LTSheets as redrawn under D21 (plan 2026-12-16-sheet-upload-and-extraction,
// Task 13, #490, #493). The tree grows upward along one trunk:
// * the goal as the crown at the top: the main goal's end state (`mainGoalOf`), or the title
//   alone with no goal. Under it, an "i" opens the note on the five stage names (plan
//   2026-12-19-navigation-and-journeys, Task 14, PIN-16, tree_term_info.dart), with its link to
//   How your tree grows;
// * a dashed gap for each small goal with no sheet: no sheet on the tree is linked to it and
//   no item of it is on any sheet's lessons (the OPM, SD5). The gap offers Add a sheet. The
//   links are the goal ids the learner picked in the goal offer after Looks right, read from
//   the sheets' materials (plan 2026-12-16-sheet-upload-and-extraction, Task 5, D4, PIN-4,
//   goal_linking_widget.dart);
// * one limb per sheet, the newest sheet nearest the crown. Each limb holds its lessons as
//   leaf clusters on twigs that alternate left and right of the trunk, oldest at the bottom,
//   over a sheet band with the sheet's name and its date: the day its first lesson ended, from
//   the `lesson_done` events. The band names each goal its sheet is linked to. A cluster
//   shows its state's leaf icon, its twig's tick fill (D5, [LessonPill]) and a status line,
//   and reads one label with no bare percent (#490). The lesson just done (the latest
//   `lesson_done` event) wears a gold halo. When it ended today, the next lesson of its sheet
//   reads "suggested tomorrow" while it is not started. A tap on a cluster opens that
//   lesson's sheet lesson page ([openSheetLessonPage], plan 2026-12-19-navigation-and-journeys,
//   Task 5, PIN-1), whose Start lesson opens the session;
// * under the trunk, a legend of the four cluster states ([ClusterState]);
// * with no sheet, Add a sheet. While `kSheetUploadReady` is true it opens the sheet upload
//   (plan 2026-12-16-sheet-upload-and-extraction, Task 4, D7, PIN-7, sheet_job_widget.dart).
//   While it is false (an eval miss keeps it off, D20) it opens the next-update sheet
//   (material_step.dart, [showNextUpdateSheet]). An account with no course and no material
//   sees this empty tree, not an error (Task 12, #426 finding 4);
// * while upload is on, a row for each sheet that waits for the learner's check, whose Check
//   it opens the review (sheet_review_widget.dart). After Looks right the tree loads again,
//   and the sheet's lessons show on its own limb (D3, PIN-3): the course's lessons include
//   a sheet only once it is ready (`withReadySheets` in lesson_builder.dart);
// * while upload is on, a row for each sheet the extraction could not read (`failed`), with
//   the job view's failed line and Try again (plan 2026-12-19-navigation-and-journeys,
//   Task 18, #565). Try again starts the extraction once more (`SheetUploader.retry`), then
//   the tree loads again. A retry that does not start keeps the row and says so;
// * each limb with a course lesson number carries that sheet's Studied switch, with a
//   preview line and a confirm (Task 12, D14, `SheetStudiedSwitch` in studied_toggle.dart).
//
// Every fill and state comes from the tree model (learning_tree.dart), which reads the fold.
// [clusterStateOf] only names the model's pill states for the board's legend.
//
// [YourTreeView] only draws. [YourTree] reads the course's lessons, the study record, the
// goals and the goal links, and draws the view: Library hosts it (Task 12). [YourTreeWidget]
// is the route, `/quietRoomYourTree`. A return from a lesson's page rereads the record, so the
// cluster shows its new fill and the halo moves to it. The return is a pop of the page: its
// back control.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrStudyScaffold, qrText;
import '/components/pages/quiet_room_mastery/jp_event.dart'
    show JpEvent, JpEventKind, compareEvents, resolveLessonsDone;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/components/pages/quiet_room_mastery/studied_toggle.dart'
    show SheetStudiedSwitch;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart' show CourseNoMaterial;
import '/quiet_room/course_source_firebase.dart'
    show kSheetReadTimeout, signedInUid;
import '/quiet_room/goals/goal_model.dart';
import '/quiet_room/goals/goal_source.dart';
import '/quiet_room/goals/goal_tree_widget.dart'
    show DashedBorderPainter, mainGoalOf;
import '/quiet_room/lesson_label.dart';
import '/quiet_room/onboarding/material_step.dart'
    show kSheetUploadReady, showNextUpdateSheet;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/sheets/goal_linking_widget.dart'
    show SheetGoalLinks, kGoalLinksReadReason;
import '/quiet_room/sheets/sheet_job_widget.dart'
    show
        kSheetFailedLine,
        kSheetRetryFailedLine,
        kSheetRetryFailedReason,
        kSheetTryAgainLabel,
        openSheetUpload;
import '/quiet_room/sheets/sheet_review_widget.dart';
import '/quiet_room/sheets/sheet_upload.dart' show SheetUploader;
import '../lessons/lesson_builder.dart'
    show courseItemLookup, courseLessonSheets, lookupWithOwnSheets;
import '../lessons/lesson_end_widget.dart'
    show pillTicksLine, stageIcon, stageName;
import '../lessons/lesson_model.dart';
import '../lessons/sheet_lesson_page.dart' show openSheetLessonPage;
import 'learning_tree.dart';
import 'tree_term_info.dart' show TreeTerm, TreeTermInfoButton;

/// The screen's title, and the crown's words with no goal.
const String kYourTreeTitle = 'Your tree';

/// The button on an empty tree.
const String kAddASheet = 'Add a sheet';

/// The button on a goal gap: Add a sheet, for that goal.
const String kGapAddSheet = 'Add a sheet for this goal';

/// The line on an empty tree, over [kAddASheet].
const String kEmptyTreeLine =
    'Your tree grows from your study sheets. Add one to start it.';

/// The line on a gap: a goal with no sheet.
const String kGapLine = 'No sheet for this goal yet.';

/// The words before a goal a sheet's limb is linked to.
const String kBranchGoalPrefix = 'For: ';

/// The line before the reason when the tree does not load.
const String kTreeNotLoaded = 'Could not load your tree:';

/// The row of a sheet that waits for the learner's check, and its button.
const String kSheetWaitingLine =
    'A sheet is read and waits for your check. It joins your lessons after Looks right.';
const String kSheetWaitingCheck = 'Check it';

/// The date line of a sheet band before any lesson of the sheet ended.
const String kSheetNotStarted = 'Not started yet';

/// The status detail of a lesson not started: a tap opens it.
const String kClusterOpen = 'open';

/// The status detail of the lesson after the one just done today, while it is not started.
const String kClusterSuggestedTomorrow = 'suggested tomorrow';

/// The status detail of a ready lesson: every item left Learning.
const String kClusterReadyLine = 'ready for checks';

/// The status detail of the lesson just done, after its state's own line.
const String kClusterJustDone = 'just done';

/// The widest a leaf cluster grows on a wide screen.
const double kClusterMaxWidth = 220;

/// The room between the trunk and a cluster, which the twig spans.
const double kTwigGap = 36;

/// The title of [sheet]'s limb: its title, else its lesson label, else its id.
String sheetBranchTitle(LessonSheet sheet) {
  if (sheet.title.isNotEmpty) return sheet.title;
  final n = sheet.number;
  return n == null ? sheet.id : lessonLabel(n);
}

/// The small goals Your tree shows: the active ones of active big goals. A paused, dropped
/// or done goal shows no pill and no gap. A locked goal still shows, as its gap waits too.
List<SmallGoal> treeGoalsOf(GoalSnapshot goals) {
  final activeBig = {
    for (final b in goals.bigGoals)
      if (b.status == GoalStatus.active) b.id
  };
  return [
    for (final s in goals.smallGoals)
      if (s.status == GoalStatus.active &&
          !s.isDone &&
          activeBig.contains(s.bigGoalId))
        s
  ];
}

/// The four states a lesson's leaf cluster shows, with the board's legend (#493).
enum ClusterState {
  /// No item met and the first run not ended: a dashed cluster.
  notStarted,

  /// Some item is still in Learning.
  growing,

  /// Every item has left Learning.
  ready,

  /// Every item is Mastered.
  done,
}

/// The legend's name of [state].
String clusterStateName(ClusterState state) => switch (state) {
      ClusterState.notStarted => 'Not started',
      ClusterState.growing => 'Growing',
      ClusterState.ready => 'Ready',
      ClusterState.done => 'Done',
    };

/// The cluster state of [pill]: the model's ready and done, and its growing split by whether
/// anything has started. Not started holds no tick, no item past Seed and no ended first run.
ClusterState clusterStateOf(LessonPill pill) => switch (pill.status) {
      SkillStatus.done => ClusterState.done,
      SkillStatus.ready => ClusterState.ready,
      SkillStatus.locked || SkillStatus.growing => pill.firstRunDone ||
              pill.ticks > 0 ||
              pill.items.any((i) => i.stage != ItemStage.seed)
          ? ClusterState.growing
          : ClusterState.notStarted,
    };

/// The status line of [pill]'s cluster: its state's name, then a detail. [justDone] marks the
/// lesson just done. [suggested] marks the lesson after it, while not started.
String clusterStatusLine(LessonPill pill,
    {bool justDone = false, bool suggested = false}) {
  final state = clusterStateOf(pill);
  final detail = switch (state) {
    ClusterState.notStarted =>
      suggested ? kClusterSuggestedTomorrow : kClusterOpen,
    ClusterState.growing => pillTicksLine(pill),
    ClusterState.ready => kClusterReadyLine,
    ClusterState.done => stageName(ItemStage.blossom),
  };
  final line = '${clusterStateName(state)} · $detail';
  return justDone ? '$line · $kClusterJustDone' : line;
}

/// The one label a screen reader hears for [pill]'s cluster: "Lesson 1, 27 of 110 ticks,
/// Growing", with no bare percent before it (#490). [justDone] and [suggested] add the
/// status line's cues, under the same rule as [clusterStatusLine].
String clusterSemanticsLabel(LessonPill pill,
    {bool justDone = false, bool suggested = false}) {
  final state = clusterStateOf(pill);
  final label = 'Lesson ${pill.lesson.number}, ${pillTicksLine(pill)}, '
      '${clusterStateName(state)}';
  final withSuggested = suggested && state == ClusterState.notStarted
      ? '$label, $kClusterSuggestedTomorrow'
      : label;
  return justDone ? '$withSuggested, $kClusterJustDone' : withSuggested;
}

/// What the `lesson_done` events tell Your tree: when each lesson's first run ended, and the
/// lesson just done.
class TreeLessonDates {
  const TreeLessonDates(
      {this.firstDone = const {}, this.justDone, this.justDoneAt});

  /// The earliest end of each lesson, by lesson id.
  final Map<String, DateTime> firstDone;

  /// The lesson of the latest `lesson_done` event, or null before the first.
  final String? justDone;

  /// The time of the latest `lesson_done` event.
  final DateTime? justDoneAt;

  static const TreeLessonDates none = TreeLessonDates();

  /// The date of [sheet]: the earliest end of any of its lessons, or null before the first.
  DateTime? sheetDate(LessonSheet sheet) {
    DateTime? first;
    for (final l in sheet.lessons) {
      final at = firstDone[l.id];
      if (at != null && (first == null || at.isBefore(first))) first = at;
    }
    return first;
  }

  /// The lesson after [justDone] on its sheet when [justDone] ended on [today], else null.
  String? suggestedAfter(Iterable<LessonSheet> sheets, int today) {
    final done = justDone, at = justDoneAt;
    if (done == null || at == null || localDay(at) != today) return null;
    for (final s in sheets) {
      final i = s.lessons.indexWhere((l) => l.id == done);
      if (i < 0) continue;
      return i + 1 < s.lessons.length ? s.lessons[i + 1].id : null;
    }
    return null;
  }
}

/// The [TreeLessonDates] of [events]. An event with no lesson id is skipped. Pure.
TreeLessonDates treeLessonDatesOf(Iterable<JpEvent> events) {
  final sorted = [
    for (final e in events)
      if (e.kind == JpEventKind.lessonDone &&
          e.body['lessonId'] is String &&
          (e.body['lessonId'] as String).isNotEmpty)
        e
  ]..sort(compareEvents);
  final first = <String, DateTime>{};
  for (final e in sorted) {
    first.putIfAbsent(e.body['lessonId'] as String, () => e.atUtc);
  }
  final last = sorted.isEmpty ? null : sorted.last;
  return TreeLessonDates(
      firstDone: first,
      justDone: last?.body['lessonId'] as String?,
      justDoneAt: last?.atUtc);
}

/// The band's date of a sheet: "Dec 18" in local time, or [kSheetNotStarted].
String sheetDateLine(DateTime? date) => date == null
    ? kSheetNotStarted
    : DateFormat('MMM d').format(date.toLocal());

/// Draws [tree]: the crown, the gaps, the limbs with their leaf clusters on one trunk, and the
/// legend. See the file comment.
class YourTreeView extends StatelessWidget {
  const YourTreeView({
    super.key,
    required this.tree,
    required this.onOpenLesson,
    required this.onAddSheet,
    this.goal,
    this.sheetControls,
    this.waiting = const [],
    this.onReview,
    this.failed = const [],
    this.onRetry,
    this.retrying = const {},
    this.retryFailed = const {},
    this.dates = TreeLessonDates.none,
    this.suggested,
  });

  final LearningTree tree;

  /// The ids of the sheets that wait for the learner's check, each shown as a row.
  final List<String> waiting;

  /// Opens a waiting sheet's review. Null shows no waiting row.
  final ValueChanged<String>? onReview;

  /// The ids of the sheets the extraction could not read, each shown as a row with
  /// Try again (#565).
  final List<String> failed;

  /// Starts a failed sheet's extraction again. Null shows its row with Try again off.
  final ValueChanged<String>? onRetry;

  /// The failed sheets whose Try again runs: their button is off.
  final Set<String> retrying;

  /// The failed sheets whose last Try again did not start: their rows say so.
  final Set<String> retryFailed;

  /// The controls a sheet's limb shows in its band, such as its Studied switch, or null for
  /// none. Null shows none on any limb.
  final Widget? Function(LessonSheet sheet)? sheetControls;

  /// The goal the crown names; null shows [kYourTreeTitle] alone.
  final BigGoal? goal;

  /// Opens a lesson's sheet lesson page: a tap on its cluster.
  final ValueChanged<Lesson> onOpenLesson;

  /// Add a sheet, on an empty tree and on each goal gap.
  final VoidCallback onAddSheet;

  /// The sheets' dates and the lesson just done.
  final TreeLessonDates dates;

  /// The lesson suggested for tomorrow ([TreeLessonDates.suggestedAfter]), or null.
  final String? suggested;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final trunk = !tree.isEmpty;
    return ListView(
      key: const ValueKey('your-tree'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _crown(t),
        if (!trunk) const SizedBox(height: QuietRoomMetrics.space16),
        if (onReview != null)
          for (final id in waiting)
            _WaitingRow(sheetId: id, onCheck: () => onReview!(id)),
        for (final id in failed)
          _FailedRow(
            sheetId: id,
            onRetry: onRetry == null || retrying.contains(id)
                ? null
                : () => onRetry!(id),
            retryFailed: retryFailed.contains(id),
          ),
        for (final g in tree.gaps)
          _OnTrunk(
            trunk: trunk,
            child: _GapRow(gap: g, onAddSheet: onAddSheet),
          ),
        if (tree.isEmpty) ...[
          Text(kEmptyTreeLine,
              key: const ValueKey('your-tree-empty'),
              style: qrText(t, size: 15, color: t.ink)),
          const SizedBox(height: QuietRoomMetrics.space16),
          QrPrimaryButton(label: kAddASheet, onPressed: onAddSheet),
        ],
        // The newest sheet sits nearest the crown, so the first sheet is the trunk's base.
        for (final b in tree.branches.reversed)
          _Limb(
            branch: b,
            dates: dates,
            suggested: suggested,
            onOpenLesson: onOpenLesson,
            controls: sheetControls?.call(b.sheet),
          ),
        if (trunk) ...[
          const SizedBox(height: QuietRoomMetrics.space8),
          const _Legend(),
        ],
      ],
    );
  }

  Widget _crown(QuietRoomTokens t) => _OnTrunk(
        trunk: !tree.isEmpty,
        top: false,
        child: Center(
          child: Container(
            key: const ValueKey('tree-crown'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: t.sage100,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                Icon(stageIcon(ItemStage.blossom), size: 40, color: t.sage600),
                const SizedBox(height: 4),
                QrHeading(goal?.endState ?? kYourTreeTitle, size: 22),
                // The stage names are tree words, so their "i" sits under the title (PIN-16).
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (goal != null)
                    Text(kYourTreeTitle,
                        style: qrText(t, size: 13, color: t.inkMuted)),
                  const TreeTermInfoButton(term: TreeTerm.stages),
                ]),
              ],
            ),
          ),
        ),
      );
}

/// The trunk's color, and its twigs'.
Color _barkOf(QuietRoomTokens t) => t.clay600;

/// [child] over a run of the trunk, which passes behind it at its center. [top] false starts
/// the trunk at the child's middle, under the crown. With [trunk] false it draws no trunk.
class _OnTrunk extends StatelessWidget {
  const _OnTrunk({required this.child, this.trunk = true, this.top = true});

  final Widget child;
  final bool trunk;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final padded = Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space12),
      child: child,
    );
    if (!trunk) return padded;
    return CustomPaint(
      painter:
          _TrunkPainter(color: _barkOf(QuietRoomTokens.of(context)), top: top),
      child: padded,
    );
  }
}

/// The trunk: a line down the center, from the top or from the middle.
class _TrunkPainter extends CustomPainter {
  const _TrunkPainter({required this.color, required this.top});

  final Color color;
  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 6;
    final x = size.width / 2;
    canvas.drawLine(
        Offset(x, top ? 0 : size.height / 2), Offset(x, size.height), paint);
  }

  @override
  bool shouldRepaint(_TrunkPainter old) => old.color != color || old.top != top;
}

/// A twig from the trunk's center to one side, at the middle of its row.
class _TwigPainter extends CustomPainter {
  const _TwigPainter({required this.color, required this.left});

  final Color color;
  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final x = size.width / 2, y = size.height / 2;
    canvas.drawLine(Offset(x, y),
        Offset(left ? x - kTwigGap / 2 : x + kTwigGap / 2, y), paint);
  }

  @override
  bool shouldRepaint(_TwigPainter old) =>
      old.color != color || old.left != left;
}

/// One sheet as a limb: its lessons as leaf clusters on twigs, oldest at the bottom, over the
/// sheet band.
class _Limb extends StatelessWidget {
  const _Limb({
    required this.branch,
    required this.dates,
    required this.suggested,
    required this.onOpenLesson,
    this.controls,
  });

  final SheetBranch branch;
  final TreeLessonDates dates;
  final String? suggested;
  final ValueChanged<Lesson> onOpenLesson;

  /// Shown in the sheet band, such as its Studied switch.
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    final sheet = branch.sheet;
    final pills = branch.pills;
    return Column(
      key: ValueKey('tree-branch ${sheet.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The sheet's first lesson sits on the left, and the twigs alternate up the limb.
        for (var i = pills.length - 1; i >= 0; i--)
          _OnTrunk(
            child: _Twig(
              left: i.isEven,
              child: _LeafCluster(
                pill: pills[i],
                justDone: dates.justDone == pills[i].lesson.id,
                suggested: suggested == pills[i].lesson.id,
                onTap: () => onOpenLesson(pills[i].lesson),
              ),
            ),
          ),
        _OnTrunk(
          child: _SheetBand(
            branch: branch,
            date: dates.sheetDate(sheet),
            controls: controls,
          ),
        ),
      ],
    );
  }
}

/// One twig: [child] on the [left] or the right of the trunk, joined to it.
class _Twig extends StatelessWidget {
  const _Twig({required this.left, required this.child});

  final bool left;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final cluster = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: kClusterMaxWidth),
      child: child,
    );
    return CustomPaint(
      painter: _TwigPainter(color: _barkOf(t), left: left),
      child: Row(
        children: [
          Expanded(
            child: left
                ? Align(alignment: Alignment.centerRight, child: cluster)
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: kTwigGap),
          Expanded(
            child: left
                ? const SizedBox.shrink()
                : Align(alignment: Alignment.centerLeft, child: cluster),
          ),
        ],
      ),
    );
  }
}

/// The fill, the border and the leaf icon's color of a cluster in [state].
({Color fill, Color border, Color leaf, IconData icon}) _clusterLook(
        QuietRoomTokens t, ClusterState state) =>
    switch (state) {
      ClusterState.notStarted => (
          fill: t.surface,
          border: t.inkSubtle,
          leaf: t.inkSubtle,
          icon: Icons.eco_outlined,
        ),
      ClusterState.growing => (
          fill: t.surface,
          border: t.sage300,
          leaf: t.sage500,
          icon: Icons.eco,
        ),
      ClusterState.ready => (
          fill: t.sage100,
          border: t.sage600,
          leaf: t.sage600,
          icon: Icons.eco,
        ),
      ClusterState.done => (
          fill: t.doneSurface,
          border: t.doneBorder,
          leaf: t.sage700,
          icon: stageIcon(ItemStage.blossom),
        ),
    };

/// A cluster's outline in [state]: dashed while not started, else a solid border.
Widget _clusterShape(QuietRoomTokens t, ClusterState state,
    {required Widget child, Key? dashedKey}) {
  final look = _clusterLook(t, state);
  final radius = BorderRadius.circular(16);
  if (state == ClusterState.notStarted) {
    return DecoratedBox(
      decoration: BoxDecoration(color: look.fill, borderRadius: radius),
      child: CustomPaint(
        key: dashedKey,
        foregroundPainter: DashedBorderPainter(color: look.border, radius: 16),
        child: child,
      ),
    );
  }
  return DecoratedBox(
    decoration: BoxDecoration(
      color: look.fill,
      borderRadius: radius,
      border: Border.all(color: look.border, width: 1.5),
    ),
    child: child,
  );
}

/// One lesson as a leaf cluster: its state's leaf icon, its number, its twig's tick fill and
/// its status line. It reads one label ([clusterSemanticsLabel]).
class _LeafCluster extends StatelessWidget {
  const _LeafCluster({
    required this.pill,
    required this.justDone,
    required this.suggested,
    required this.onTap,
  });

  final LessonPill pill;
  final bool justDone;
  final bool suggested;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final lesson = pill.lesson;
    final id = lesson.id;
    final state = clusterStateOf(pill);
    final look = _clusterLook(t, state);
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(look.icon,
                  key: ValueKey('tree-cluster-state $id ${state.name}'),
                  size: 20,
                  color: look.leaf),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Lesson ${lesson.number}',
                    style: qrText(t,
                        size: 14, weight: FontWeight.w600, color: t.inkStrong)),
              ),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                key: ValueKey('tree-pill-fill $id'),
                value: pill.fill.clamp(0.0, 1.0),
                minHeight: 5,
                color: t.sage600,
                backgroundColor: t.canvasSunken,
              ),
            ),
            const SizedBox(height: 4),
            Text(
                clusterStatusLine(pill,
                    justDone: justDone, suggested: suggested),
                key: ValueKey('tree-cluster-status $id'),
                style: qrText(t, size: 12, color: t.inkMuted)),
          ],
        ),
      ),
    );
    Widget cluster = Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('tree-lesson-pill $id'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: body,
      ),
    );
    cluster = _clusterShape(t, state,
        dashedKey: ValueKey('tree-cluster-dashed $id'), child: cluster);
    if (justDone) {
      cluster = Container(
        key: ValueKey('tree-just-done $id'),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.gold500, width: 2.5),
          boxShadow: [BoxShadow(color: t.gold300, blurRadius: 10)],
        ),
        child: cluster,
      );
    }
    // One label, read once: the fill's own percent value would come before it (#490).
    return Semantics(
      container: true,
      button: true,
      label:
          clusterSemanticsLabel(pill, justDone: justDone, suggested: suggested),
      onTap: onTap,
      excludeSemantics: true,
      child: cluster,
    );
  }
}

/// The band at a limb's base: the sheet's name and date, its linked goals and its controls.
class _SheetBand extends StatelessWidget {
  const _SheetBand({required this.branch, required this.date, this.controls});

  final SheetBranch branch;
  final DateTime? date;
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final sheet = branch.sheet;
    return Container(
      key: ValueKey('tree-sheet-band ${sheet.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surfaceTinted,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(sheetBranchTitle(sheet),
                    key: ValueKey('tree-branch-title ${sheet.id}'),
                    style: qrText(t,
                        size: 15, weight: FontWeight.w600, color: t.inkStrong)),
              ),
              const SizedBox(width: 8),
              Text(sheetDateLine(date),
                  key: ValueKey('tree-sheet-date ${sheet.id}'),
                  style: qrText(t, size: 12.5, color: t.inkMuted)),
            ],
          ),
          for (final g in branch.goals)
            Row(
              key: ValueKey('tree-branch-goal ${sheet.id} ${g.id}'),
              children: [
                Text(kBranchGoalPrefix,
                    style: qrText(t, size: 13, color: t.inkMuted)),
                Flexible(
                  child:
                      Text(g.canDo, style: qrText(t, size: 13, color: t.ink)),
                ),
              ],
            ),
          if (controls != null) controls!,
        ],
      ),
    );
  }
}

/// The legend of the four cluster states, under the trunk.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Wrap(
      key: const ValueKey('tree-legend'),
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        for (final s in ClusterState.values)
          _clusterShape(
            t,
            s,
            child: Padding(
              key: ValueKey('tree-legend ${s.name}'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_clusterLook(t, s).icon,
                    size: 14, color: _clusterLook(t, s).leaf),
                const SizedBox(width: 4),
                Text(clusterStateName(s),
                    style: qrText(t, size: 12, color: t.ink)),
              ]),
            ),
          ),
      ],
    );
  }
}

/// A sheet that waits for the learner's check, with the button that opens its review.
class _WaitingRow extends StatelessWidget {
  const _WaitingRow({required this.sheetId, required this.onCheck});

  final String sheetId;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Container(
      key: ValueKey('tree-sheet-waiting $sheetId'),
      margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(kSheetWaitingLine, style: qrText(t, size: 14, color: t.ink)),
          const SizedBox(height: QuietRoomMetrics.space8),
          QrSecondaryButton(
            key: ValueKey('tree-sheet-check $sheetId'),
            label: kSheetWaitingCheck,
            onPressed: onCheck,
          ),
        ],
      ),
    );
  }
}

/// A sheet the extraction could not read, with Try again (#565).
class _FailedRow extends StatelessWidget {
  const _FailedRow(
      {required this.sheetId,
      required this.onRetry,
      required this.retryFailed});

  final String sheetId;

  /// Null shows Try again off: a retry runs, or no account can start one.
  final VoidCallback? onRetry;

  /// Whether the last Try again did not start.
  final bool retryFailed;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Container(
      key: ValueKey('tree-sheet-failed $sheetId'),
      margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(kSheetFailedLine, style: qrText(t, size: 14, color: t.ink)),
          const SizedBox(height: QuietRoomMetrics.space8),
          QrSecondaryButton(
            key: ValueKey('tree-sheet-retry $sheetId'),
            label: kSheetTryAgainLabel,
            onPressed: onRetry,
          ),
          if (retryFailed) ...[
            const SizedBox(height: QuietRoomMetrics.space8),
            Text(kSheetRetryFailedLine,
                key: ValueKey('tree-sheet-retry-failed $sheetId'),
                style: qrText(t, size: 13, color: t.clay600)),
          ],
        ],
      ),
    );
  }
}

/// A goal with no sheet: a dashed outline with its can-do and Add a sheet for it.
class _GapRow extends StatelessWidget {
  const _GapRow({required this.gap, required this.onAddSheet});

  final GoalGap gap;
  final VoidCallback onAddSheet;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final id = gap.skill.id;
    // The fill hides the trunk behind the gap, and the dashes draw over it.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.canvas,
        borderRadius: BorderRadius.circular(20),
      ),
      child: CustomPaint(
        key: ValueKey('tree-gap $id'),
        painter: DashedBorderPainter(color: t.inkSubtle, radius: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(gap.skill.canDo,
                  style: qrText(t,
                      size: 14, weight: FontWeight.w600, color: t.ink)),
              Text(kGapLine, style: qrText(t, size: 12.5, color: t.inkMuted)),
              const SizedBox(height: QuietRoomMetrics.space8),
              QrSecondaryButton(
                key: ValueKey('tree-gap-add $id'),
                label: kGapAddSheet,
                onPressed: onAddSheet,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Your tree with what it reads: the course's lessons, the study record, the goals and the
/// goal links. A failed goal read is reported and shows no crown goal and no gap.
class YourTree extends StatefulWidget {
  const YourTree({
    super.key,
    this.store,
    this.sheets,
    this.lookup,
    this.goals,
    this.clock = const SystemClock(),
    this.onAddSheet,
    this.loadSheets,
    this.uploadReady = kSheetUploadReady,
    this.uploader,
    this.reviewer,
    this.waitingTimeout = kSheetReadTimeout,
  });

  /// How long the read of the sheets waiting for a check or failed, and the read of the goal
  /// links, may take before the tree draws without them: [kSheetReadTimeout], the bound of
  /// the ready-sheet read.
  final Duration waitingTimeout;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Fixed sheets. Null reads them with [loadSheets] at each load.
  final List<LessonSheet>? sheets;

  /// Reads the sheets when [sheets] is null. Null reads the course's lessons
  /// (`courseLessonSheets`), which hold each ready sheet of the learner's own.
  final Future<List<LessonSheet>> Function()? loadSheets;

  /// Whether Add a sheet opens the upload: `kSheetUploadReady`. Tests pass their own.
  final bool uploadReady;

  /// The upload Add a sheet opens. Null uses the signed-in account on Firebase.
  final SheetUploader? uploader;

  /// Reads the sheets waiting for a check and the failed sheets, and opens a review. Its
  /// account also reads the goal links. Null uses the signed-in account on Firebase.
  final SheetReviewer? reviewer;

  /// Null loads the shipped catalog, or none for an account with no course
  /// (`courseItemLookup`). Either way the items of the learner's own ready sheets follow
  /// (`lookupWithOwnSheets`).
  final ItemLookup? lookup;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;
  final Clock clock;

  /// Null opens the upload while [uploadReady], else the next-update sheet.
  final VoidCallback? onAddSheet;

  @override
  State<YourTree> createState() => _YourTreeState();
}

class _YourTreeState extends State<YourTree> {
  JpStore? _store;
  List<LessonSheet>? _sheets;

  /// The course catalog's lookup, read once.
  ItemLookup? _courseLookup;
  LearningTree? _tree;
  BigGoal? _goal;
  Object? _error;
  List<String> _waiting = const [];
  List<String> _failed = const [];

  /// The failed sheets whose Try again runs, so their button is off.
  final Set<String> _retrying = {};

  /// The failed sheets whose last Try again did not start.
  final Set<String> _retryFailed = {};
  TreeLessonDates _dates = TreeLessonDates.none;
  String? _suggested;

  /// Bumped per load, so an older load never draws over a newer one.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// The reviewer of the learner's sheets while upload is on, else null.
  SheetReviewer? get _reviewer {
    if (!widget.uploadReady) return null;
    final given = widget.reviewer;
    if (given != null) return given;
    final uid = signedInUid();
    return uid == null ? null : SheetReviewer.firebase(uid);
  }

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final store = _store ??= widget.store ?? await sharedJpStore();
      final sheets = _sheets ??= widget.sheets ?? await _courseSheets();
      // With no sheet there is no item to look up, and an account with no material has no
      // catalog to load. An account whose only material is its own sheets has none either,
      // so its items take their formats from their sheets alone (courseItemLookup).
      // The items of the learner's own sheets follow, so they grow leaves (ownSheetItems),
      // read anew with the sheets, so a sheet made ready brings its items.
      final lookup = sheets.isEmpty
          ? (String _) => null
          : lookupWithOwnSheets(
              _courseLookup ??= widget.lookup ?? await courseItemLookup(),
              sheets);
      final goals = await _goals();
      // The two materials reads run together, so two stalled reads cost one bound.
      final jobsRead = _sheetJobs();
      final linksRead = _goalLinks();
      final jobs = await jobsRead;
      final links = await linksRead;
      // One read of the lesson ends gives the done set, the sheets' dates and the halo.
      final doneEvents = await store.eventsOfKind(JpEventKind.lessonDone);
      final dates = treeLessonDatesOf(doneEvents);
      final tree = learningTreeOf(
        sheets: sheets,
        mastery: await store.allMastery(),
        formatsOf: (id) => lookup(id)?.formats,
        lessonsDone: resolveLessonsDone(doneEvents),
        smallGoals: treeGoalsOf(goals),
        sheetGoals: links,
      );
      if (mounted && load == _loads) {
        setState(() {
          _tree = tree;
          _goal = mainGoalOf(goals.bigGoals);
          _waiting = jobs.waiting;
          _failed = jobs.failed;
          _retryFailed.retainAll(jobs.failed);
          _dates = dates;
          _suggested = dates.suggestedAfter(sheets, widget.clock.today());
          _error = null;
        });
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading Your tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// The course's sheets. An account with no course and no material has none, so it sees
  /// the empty tree with Add a sheet, not an error (Task 12, #426 finding 4). Any other
  /// failure still shows as the tree not loading.
  Future<List<LessonSheet>> _courseSheets() async {
    try {
      return await (widget.loadSheets ?? courseLessonSheets)();
    } on CourseNoMaterial {
      // quiet: no material is a state of the account, not a fault; the empty tree says it
      return const [];
    }
  }

  /// The sheets that wait for the learner's check and the sheets that failed, or none when
  /// upload is off or the read fails or passes [YourTree.waitingTimeout] (reported).
  Future<({List<String> waiting, List<String> failed})> _sheetJobs() async {
    const none = (waiting: <String>[], failed: <String>[]);
    final reviewer = _reviewer;
    if (reviewer == null) return none;
    try {
      return await reviewer.jobs().timeout(widget.waitingTimeout);
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the sheets that wait for a check');
      return none;
    }
  }

  /// Try again on the failed sheet [sheetId]: starts its extraction once more, then loads
  /// the tree again, so the row leaves while the sheet is read. A retry that does not start
  /// is reported and keeps the row, with [kSheetRetryFailedLine].
  Future<void> _retry(String sheetId) async {
    final uploader = _uploader;
    if (uploader == null || _retrying.contains(sheetId)) return;
    setState(() {
      _retrying.add(sheetId);
      _retryFailed.remove(sheetId);
    });
    var failed = false;
    try {
      await uploader.retry(sheetId);
    } catch (e, s) {
      reportCaught(e, s, reason: kSheetRetryFailedReason);
      failed = true;
    }
    // Try again stays off through the reload, so the row never offers a second retry of a
    // sheet already started.
    if (!failed && mounted) await _load();
    if (!mounted) return;
    setState(() {
      _retrying.remove(sheetId);
      if (failed) _retryFailed.add(sheetId);
    });
  }

  /// The goal links of the learner's ready sheets (PIN-4): through [YourTree.reviewer]'s
  /// account when one is given, else the signed-in account's. None when no account is known,
  /// or when the read fails or passes [YourTree.waitingTimeout] (reported).
  Future<Map<String, Set<String>>> _goalLinks() async {
    final given = widget.reviewer;
    final uid = given?.uid ?? signedInUid();
    if (uid == null) return const {};
    try {
      final links = SheetGoalLinks(
          uid: uid,
          firestore: given?.firestore ?? FirebaseFirestore.instance,
          timeout: widget.waitingTimeout);
      return await links.bySheet();
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalLinksReadReason);
      return const {};
    }
  }

  /// Loads the tree again with the sheets read anew, so a sheet made ready shows.
  Future<void> _reloadSheets() async {
    if (!mounted) return;
    _sheets = null;
    await _load();
  }

  Future<void> _review(String sheetId) async {
    final reviewer = _reviewer;
    if (reviewer == null) return;
    await openSheetReview(context,
        reviewer: reviewer, sheetId: sheetId, goals: widget.goals);
    await _reloadSheets();
  }

  /// The goals, or none when they fail to load (reported).
  Future<GoalSnapshot> _goals() async {
    try {
      return await (widget.goals ?? sharedGoalSource()).load();
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goals of Your tree');
      return GoalSnapshot.empty;
    }
  }

  /// Opens [lesson]'s sheet lesson page, then rereads the record when it returns: the page's
  /// parts may have moved the lesson's fill.
  Future<void> _open(Lesson lesson) async {
    await openSheetLessonPage(context, lesson.id,
        store: _store, sheets: _sheets, clock: widget.clock);
    if (mounted) await _load();
  }

  Future<void> _addSheet() async {
    final add = widget.onAddSheet;
    if (add != null) return add();
    final uploader = _uploader;
    if (uploader == null) {
      await showNextUpdateSheet(context, offerSample: false);
      return;
    }
    await openSheetUpload(context, uploader: uploader, reviewer: _reviewer);
    // The upload's job view may have run the review too, so both rows and limbs reload.
    await _reloadSheets();
  }

  /// The upload while upload is on and an account is known, else null.
  SheetUploader? get _uploader {
    if (!widget.uploadReady) return null;
    final given = widget.uploader;
    if (given != null) return given;
    final uid = signedInUid();
    return uid == null ? null : SheetUploader.firebase(uid);
  }

  @override
  Widget build(BuildContext context) {
    final tree = _tree;
    if (tree == null) return qrLoadingOr(context, _error, kTreeNotLoaded);
    return YourTreeView(
      tree: tree,
      goal: _goal,
      onOpenLesson: (l) => unawaited(_open(l)),
      onAddSheet: () => unawaited(_addSheet()),
      sheetControls: _studiedSwitch,
      waiting: _waiting,
      onReview: _reviewer == null ? null : (id) => unawaited(_review(id)),
      failed: _failed,
      onRetry: _uploader == null ? null : (id) => unawaited(_retry(id)),
      retrying: _retrying,
      retryFailed: _retryFailed,
      dates: _dates,
      suggested: _suggested,
    );
  }

  /// The Studied switch of [sheet] (Task 12, D14), or none when the sheet has no course
  /// lesson number, which the studied set is keyed by.
  Widget? _studiedSwitch(LessonSheet sheet) {
    final n = sheet.number;
    if (n == null) return null;
    return SheetStudiedSwitch(
      key: ValueKey('tree-studied ${sheet.id}'),
      lesson: n,
      store: _store,
      goals: widget.goals ?? const SharedGoalSource(),
    );
  }
}

/// The Your tree route, `/quietRoomYourTree`.
class YourTreeWidget extends StatelessWidget {
  const YourTreeWidget({
    super.key,
    this.store,
    this.sheets,
    this.lookup,
    this.goals,
    this.clock = const SystemClock(),
  });

  static String routeName = 'quietRoomYourTree';
  static String routePath = '/quietRoomYourTree';

  final JpStore? store;
  final List<LessonSheet>? sheets;
  final ItemLookup? lookup;
  final GoalSource? goals;
  final Clock clock;

  @override
  Widget build(BuildContext context) => QrStudyScaffold(
        child: YourTree(
            store: store,
            sheets: sheets,
            lookup: lookup,
            goals: goals,
            clock: clock),
      );
}
