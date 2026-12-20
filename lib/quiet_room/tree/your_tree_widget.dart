// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Your tree (plan 2026-12-16-lessons-and-learning-tree, Task 11, D5, D13, End state 7),
// from the LTSheets board (docs/design/lessons-and-learning-tree.md). The tree grows upward:
// * the goal blossom at the top: the main goal's end state (`mainGoalOf`), or the title alone
//   with no goal;
// * a dashed gap for each small goal with no sheet: no sheet on the tree is linked to it and
//   no item of it is on any sheet's lessons (the OPM, SD5). The links are the goal ids the
//   learner picked in the goal offer after Looks right, read from the sheets' materials
//   (plan 2026-12-16-sheet-upload-and-extraction, Task 5, D4, PIN-4,
//   goal_linking_widget.dart);
// * one branch per sheet, the newest sheet nearest the blossom. Each branch holds its lessons
//   as pills, oldest at the bottom, and names each goal its sheet is linked to under its
//   title. A pill fills by its items' Learning ticks (D5, [LessonPill]), and a tap opens that
//   lesson's session ([openLessonSession]);
// * with no sheet, Add a sheet. While `kSheetUploadReady` is true it opens the sheet upload
//   (plan 2026-12-16-sheet-upload-and-extraction, Task 4, D7, PIN-7, sheet_job_widget.dart).
//   While it is false (an eval miss keeps it off, D20) it opens the next-update sheet
//   (material_step.dart, [showNextUpdateSheet]). An account with no course and no material
//   sees this empty tree, not an error (Task 12, #426 finding 4);
// * while upload is on, a row for each sheet that waits for the learner's check, whose Check
//   it opens the review (sheet_review_widget.dart). After Looks right the tree loads again,
//   and the sheet's lessons show on its own branch (D3, PIN-3): the course's lessons include
//   a sheet only once it is ready (`withReadySheets` in lesson_builder.dart);
// * each branch with a course lesson number carries that sheet's Studied switch, with a
//   preview line and a confirm (Task 12, D14, `SheetStudiedSwitch` in studied_toggle.dart).
//
// Every fill and state comes from the tree model (learning_tree.dart), which reads the fold.
// The screen holds no rule of its own.
//
// [YourTreeView] only draws. [YourTree] reads the course's lessons, the study record, the
// goals and the goal links, and draws the view: Library hosts it (Task 12). [YourTreeWidget]
// is the route, `/quietRoomYourTree`. A return from a lesson rereads the record, so the pill
// shows its new fill. The return is a pop: the session's back control, or its See your tree,
// which pops because the pill opened the session with `fromTree` (lesson_session_page.dart).

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrStudyScaffold, qrText;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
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
import '/quiet_room/sheets/sheet_job_widget.dart' show openSheetUpload;
import '/quiet_room/sheets/sheet_review_widget.dart';
import '/quiet_room/sheets/sheet_upload.dart' show SheetUploader;
import '../lessons/lesson_builder.dart'
    show courseLessonSheets, lookupWithOwnSheets;
import '../lessons/lesson_end_widget.dart' show pillTicksLine;
import '../lessons/lesson_model.dart';
import '../lessons/lesson_session_page.dart' show openLessonSession;
import 'learning_tree.dart';
import 'tree_panel_widget.dart' show kStageIcons;

/// The screen's title, and the blossom's words with no goal.
const String kYourTreeTitle = 'Your tree';

/// The button on an empty tree.
const String kAddASheet = 'Add a sheet';

/// The line on an empty tree, over [kAddASheet].
const String kEmptyTreeLine =
    'Your tree grows from your study sheets. Add one to start it.';

/// The line on a gap: a goal with no sheet.
const String kGapLine = 'No sheet for this goal yet.';

/// The words before a goal a sheet's branch is linked to.
const String kBranchGoalPrefix = 'For: ';

/// The line before the reason when the tree does not load.
const String kTreeNotLoaded = 'Could not load your tree:';

/// The row of a sheet that waits for the learner's check, and its button.
const String kSheetWaitingLine =
    'A sheet is read and waits for your check. It joins your lessons after Looks right.';
const String kSheetWaitingCheck = 'Check it';

/// The title of [sheet]'s branch: its title, else its lesson label, else its id.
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

/// Draws [tree]: the goal blossom, the gaps, the branches and their pills. See the file
/// comment.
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
  });

  final LearningTree tree;

  /// The ids of the sheets that wait for the learner's check, each shown as a row.
  final List<String> waiting;

  /// Opens a waiting sheet's review. Null shows no waiting row.
  final ValueChanged<String>? onReview;

  /// The controls a sheet's branch shows under its title, such as its Studied switch, or
  /// null for none. Null shows none on any branch.
  final Widget? Function(LessonSheet sheet)? sheetControls;

  /// The goal the blossom names; null shows [kYourTreeTitle] alone.
  final BigGoal? goal;

  /// Opens a lesson's session: a tap on its pill.
  final ValueChanged<Lesson> onOpenLesson;

  /// Add a sheet, on an empty tree.
  final VoidCallback onAddSheet;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return ListView(
      key: const ValueKey('your-tree'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _blossom(t),
        const SizedBox(height: QuietRoomMetrics.space16),
        if (onReview != null)
          for (final id in waiting)
            _WaitingRow(sheetId: id, onCheck: () => onReview!(id)),
        for (final g in tree.gaps) _GapRow(gap: g),
        if (tree.isEmpty) ...[
          Text(kEmptyTreeLine,
              key: const ValueKey('your-tree-empty'),
              style: qrText(t, size: 15, color: t.ink)),
          const SizedBox(height: QuietRoomMetrics.space16),
          QrPrimaryButton(label: kAddASheet, onPressed: onAddSheet),
        ],
        // The newest sheet sits nearest the blossom, so the first sheet is the trunk's base.
        for (final b in tree.branches.reversed)
          _BranchCard(
              branch: b,
              onOpenLesson: onOpenLesson,
              controls: sheetControls?.call(b.sheet)),
      ],
    );
  }

  Widget _blossom(QuietRoomTokens t) => Column(
        key: const ValueKey('tree-blossom'),
        children: [
          Icon(kStageIcons[ItemStage.blossom], size: 40, color: t.sage600),
          const SizedBox(height: 4),
          QrHeading(goal?.endState ?? kYourTreeTitle, size: 22),
          if (goal != null)
            Text(kYourTreeTitle, style: qrText(t, size: 13, color: t.inkMuted)),
        ],
      );
}

/// One sheet's branch: its title and its lessons as pills, oldest at the bottom.
class _BranchCard extends StatelessWidget {
  const _BranchCard(
      {required this.branch, required this.onOpenLesson, this.controls});

  final SheetBranch branch;
  final ValueChanged<Lesson> onOpenLesson;

  /// Shown under the sheet's title, such as its Studied switch.
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final sheet = branch.sheet;
    return Container(
      key: ValueKey('tree-branch ${sheet.id}'),
      margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space16),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: t.sage300, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in branch.pills.reversed)
            _LessonPillTile(pill: p, onTap: () => onOpenLesson(p.lesson)),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(sheetBranchTitle(sheet),
                key: ValueKey('tree-branch-title ${sheet.id}'),
                style: qrText(t,
                    size: 15, weight: FontWeight.w600, color: t.inkStrong)),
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

/// One lesson pill: its number, its tick fill and its state.
class _LessonPillTile extends StatelessWidget {
  const _LessonPillTile({required this.pill, required this.onTap});

  final LessonPill pill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final lesson = pill.lesson;
    final label = 'Lesson ${lesson.number}';
    final done = pill.status == SkillStatus.done;
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
      child: Material(
        color: done ? t.sage100 : t.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: t.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: InkWell(
          key: ValueKey('tree-lesson-pill ${lesson.id}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(label,
                          style: qrText(t,
                              size: 14,
                              weight: FontWeight.w600,
                              color: t.inkStrong)),
                    ),
                    if (pill.status == SkillStatus.done ||
                        pill.status == SkillStatus.ready)
                      Icon(Icons.check_circle,
                          key: ValueKey('tree-pill-done ${lesson.id}'),
                          size: 18,
                          color: t.sage600),
                  ]),
                  const SizedBox(height: 6),
                  Semantics(
                    label: '$label: ${pillTicksLine(pill)}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        key: ValueKey('tree-pill-fill ${lesson.id}'),
                        value: pill.fill.clamp(0.0, 1.0),
                        minHeight: 6,
                        color: t.sage600,
                        backgroundColor: t.canvasSunken,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(pillTicksLine(pill),
                      style: qrText(t, size: 12, color: t.inkMuted)),
                ],
              ),
            ),
          ),
        ),
      ),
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

/// A goal with no sheet: a dashed outline with its can-do.
class _GapRow extends StatelessWidget {
  const _GapRow({required this.gap});

  final GoalGap gap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: QuietRoomMetrics.space16),
      child: CustomPaint(
        key: ValueKey('tree-gap ${gap.skill.id}'),
        painter: DashedBorderPainter(color: t.inkSubtle, radius: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gap.skill.canDo,
                  style: qrText(t,
                      size: 14, weight: FontWeight.w600, color: t.ink)),
              Text(kGapLine, style: qrText(t, size: 12.5, color: t.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Your tree with what it reads: the course's lessons, the study record, the goals and the
/// goal links. A failed goal read is reported and shows no blossom goal and no gap.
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

  /// How long the read of the sheets waiting for a check, and the read of the goal links, may
  /// take before the tree draws without them: [kSheetReadTimeout], the bound of the
  /// ready-sheet read.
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

  /// Reads the sheets waiting for a check and opens their review. Its account also reads the
  /// goal links. Null uses the signed-in account on Firebase.
  final SheetReviewer? reviewer;

  /// Null loads the shipped catalog. Either way the items of the learner's own ready sheets
  /// follow (`lookupWithOwnSheets`).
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

  /// [_courseLookup] with the items of the learner's own sheets in [_sheets].
  ItemLookup? _lookup;
  LearningTree? _tree;
  BigGoal? _goal;
  Object? _error;
  List<String> _waiting = const [];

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
      // catalog to load. An account whose only material is its own sheets has none either.
      // The items of the learner's own sheets follow, so they grow leaves (ownSheetItems),
      // read anew with the sheets, so a sheet made ready brings its items.
      final lookup = sheets.isEmpty
          ? (String _) => null
          : (_lookup = lookupWithOwnSheets(
              _courseLookup ??= widget.lookup ?? await _catalogLookup(),
              sheets));
      final goals = await _goals();
      // The two materials reads run together, so two stalled reads cost one bound.
      final waitingRead = _waitingSheets();
      final linksRead = _goalLinks();
      final waiting = await waitingRead;
      final links = await linksRead;
      final tree = learningTreeOf(
        sheets: sheets,
        mastery: await store.allMastery(),
        formatsOf: (id) => lookup(id)?.formats,
        lessonsDone: await store.lessonsDone(),
        smallGoals: treeGoalsOf(goals),
        sheetGoals: links,
      );
      if (mounted && load == _loads) {
        setState(() {
          _tree = tree;
          _goal = mainGoalOf(goals.bigGoals);
          _waiting = waiting;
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

  /// The shipped catalog's lookup. An account whose only material is its own ready sheets
  /// has no catalog, so its items take their formats from their sheets alone
  /// (`lookupWithOwnSheets`).
  Future<ItemLookup> _catalogLookup() async {
    try {
      return (await ItemCatalog.load()).byId;
    } on CourseNoMaterial {
      // quiet: the account's own sheets stand alone, with no course catalog to read
      return (String _) => null;
    }
  }

  /// The sheets that wait for the learner's check, or none when upload is off or the read
  /// fails or passes [YourTree.waitingTimeout] (reported).
  Future<List<String>> _waitingSheets() async {
    final reviewer = _reviewer;
    if (reviewer == null) return const [];
    try {
      return await reviewer.waiting().timeout(widget.waitingTimeout);
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while loading the sheets that wait for a check');
      return const [];
    }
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

  Future<void> _open(Lesson lesson) async {
    await openLessonSession(context, lesson.id,
        fromTree: true,
        store: _store,
        sheets: _sheets,
        lookup: _lookup,
        clock: widget.clock);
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
    // The upload's job view may have run the review too, so both rows and branches reload.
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
