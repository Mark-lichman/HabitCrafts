// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The goal tree (plan 2026-11-30, Task 15, End state 16; spec
// docs/learning-and-mastery-pathways.md, "Completion self-assessment" rules and "Good goals"
// rules). One big goal drawn as a tree, in the style of board 22 (plan 2026-12-11 onboarding,
// Task 11, D8):
//   * the milestone node: the goal's due day ([milestoneLine]) and its crown, its skills done,
//     "2 of 7 skills done", under the goal's end state;
//   * the trunk: a line down the middle from the milestone node to the roots row, drawn by the
//     shared trunk ([TreeTrunk], tree_trunk.dart, plan 2026-12-26, Task 1.1);
//   * the goal skills (small goals) as pills in gate order ([inGateOrder]), two to a row
//     ([pairsOf]), one each side of the trunk. Each pill holds its can-do, one bar of its items
//     past Learning ("2 of 3 past Learning"), what it adds, and its status. A locked skill's pill
//     is dashed, with its gate caption under it: "Opens after: I can order." A gate id that
//     names no skill stays shut and shows the id;
//   * the roots row: the core skills some skill on the tree adds to ([addsOf]), in [CoreSkill]
//     order, each with its colour dot (operator ruling 4A, 2026-12-13, Task 24). Kanji shows
//     only once an item kind adds to it, and no item kind does yet. Until the item kinds load,
//     the row lists the core skills the skills name, less Kanji.
// A goal that supports another ([BigGoal.supportsGoalId]) links up to the Big tree
// (north_star_tree_widget.dart, Task 10) with "Up to your goals" ([kUpToNorthStarLine], plan
// 2026-12-26, D17, PIN-17).
//
// The tree is one goal's Little tree (plan 2026-12-26-two-trees-and-design-gaps, Task 2.2,
// #493, PIN-3, PIN-13, PIN-20). Each skill's lessons sit inside its branch as lesson pills
// (lesson_pill.dart), with the four pill states, the just-done ring and, under the tree, the
// legend carried over from board LTSheets. A tap on a pill opens the lesson's page. Each
// upload linked to a skill of the goal adds its sheet skill as a branch while a lesson sits in
// it, and always for a subject that is not vetted, titled after the upload, with its lessons
// under Vocabulary and Grammar. A sheet in a subject that is not
// vetted shows [kNotYetAvailableLine] and a Request button there, which saves through the
// subject request store (subject_request_store.dart) and then reads [kRequestedLine]
// ([littleTreeLessonsOf] places the lessons). The lessons load after the tree shows: until
// they load, or if they fail, no lesson shows.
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
// A word the lessons merged into another word reads that word's state (`goalItemState`,
// goal_model.dart, #673), so its skill can reach N of N. The merged words come from the sheets,
// so until the lessons load such a word still counts as in Learning.
//
// [goalTreeOf] is the pure read the screen shows. The screen loads the goals from [GoalSource]
// (the app's goal source by default, `sharedGoalSource`, goal_source.dart) and the item states from
// the study store. With no goal id it shows the main goal ([mainGoalOf]): the active goal due
// first. It listens to the live goals (`listenToGoals`, goal_source.dart, plan 2026-12-09, Task
// 2) and reloads when a goal or a self-assessment changes, so a skill saved on the web shows on
// an open phone.
//
// The tree shows the shared Quiet Room nav bar ([QuietRoomNavBar]) in every state (plan
// 2026-12-06 design update, Task 1). With no goal named and no big goal at all, it says so and
// offers "Set your first goal", which opens the big goal setup. With big goals but none active,
// "See all goals" opens All goals. So the tree is never blank.
//
// The Goals tab page is the Big tree in every case (plan 2026-12-26, Task 2.2, #639), so no
// Little tree marks the Goals tab current, the main goal's included. Its Goals tab takes a tap
// and opens the Big tree.
//
// [shortTermGoalOf] is the goal Today's MAIN QUEST card shows: the active goal due first among
// those no active goal supports. Today opens its tree by name (operator ruling 1, Task 23).
//
// The tree wears the shared Quiet Room controls (quiet_room_controls.dart, plan 2026-12-09, Task
// 5): the goal's end state is a Quiet Room heading, "Pause or drop" is a quiet link, "I did it"
// and "Set your first goal" are primary buttons, "+ New small goal" and "See all goals" are
// secondary buttons. The tree shows a back arrow only when a screen sits below it
// (Navigator.canPop): a tree pushed from All goals has one, a tree opened by route with no
// screen below it has none (operator ruling, Checkpoint 2, 2026-12-10).
//
// An active goal offers Add a sheet ([kAddASheet]), which asks which goal first, and each of
// its skills with no lesson and no linked sheet shows a dashed goal gap with Add a sheet for
// this goal ([kGapAddSheet]), which skips the picker (plan 2026-12-26, Task 3.1, #638,
// sheet_job_widget.dart, `openAddSheet`). The gaps show once the lessons load. After an
// upload the tree loads again. The starter tree page is retired: `starter_tree.dart` stays as
// template data with no screen (PIN-11).
//
// [openMainGoalTree] opens the main goal's Little tree, or the Goals tab with no active goal.
// Home's Little tree card and lesson card, and the lesson end's See your Little tree, open it
// (Task 3.1).

import 'dart:async';
import 'dart:ui' show PathMetric;

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart';
import '/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/components/pages/quiet_room_mastery/jp_event.dart'
    show JpEventKind, resolveLessonsDone;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show sharedJpStore;
import '/components/pages/quiet_room_mastery/local_day.dart'
    show Clock, SystemClock;
import '/components/pages/quiet_room_mastery/mastery_rule.dart';
import '/components/pages/quiet_room_mastery/review_page.dart' show qrLoadingOr;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/course_source.dart' show CourseNoMaterial;
import '/quiet_room/course_source_firebase.dart' show signedInUid;
import '/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets, lookupWithOwnSheets, mergedWordsOf, noCourseLookup;
import '/quiet_room/lessons/lesson_model.dart' show LessonSheet, SheetSkill;
import '/quiet_room/lessons/sheet_lesson_page.dart' show openSheetLessonPage;
import '/quiet_room/lessons/skill_mapping.dart'
    show SheetSkillGroup, sheetSkillGroupOfLesson, withCourseSkills;
import '/quiet_room/materials.dart' show isVettedSubject;
import '/quiet_room/progress_marks.dart' show MarkDot, MarkKind, SkillDot;
import '/quiet_room/quiet_room_controls.dart';
import '/quiet_room/quiet_room_nav_bar.dart';
import '/quiet_room/report_caught.dart';
import '/quiet_room/onboarding/material_step.dart' show kSheetUploadReady;
import '/quiet_room/sheets/goal_linking_widget.dart'
    show SheetGoalLinks, kGoalLinksReadReason;
import '/quiet_room/sheets/sheet_job_widget.dart'
    show kAddASheet, kGapAddSheet, kGapLine, openAddSheet;
import '/quiet_room/sheets/sheet_review_widget.dart' show SheetReviewer;
import '/quiet_room/sheets/sheet_upload.dart' show SheetUploader;
import '/quiet_room/tree/learning_tree.dart' show LessonPill, learningTreeOf;
import '/quiet_room/tree/lesson_pill.dart';
import '/quiet_room/tree/tree_trunk.dart';
import 'all_goals_widget.dart' show AllGoalsWidget;
import 'big_goal_widget.dart';
import 'goal_model.dart';
import 'goal_setup_widget.dart';
import 'goal_source.dart';
import 'north_star_tree_widget.dart' show NorthStarTreeWidget;
import 'self_assessment_widget.dart'
    show SelfAssessmentWidget, assessmentsOf, kYouSaidTag;
import 'skill_detail_widget.dart';
import 'subject_request_store.dart';

/// Shown when the account holds no goal to draw.
const String kNoGoalLine = 'No goal yet.';

/// The call to action with no big goal, on Today's MAIN QUEST card.
const String kSetFirstGoalLine = 'Set your first goal';

/// Shown when the tree is built with no goal named, the account holds goals, and none is active.
const String kNoActiveGoalLine = 'No goal is active.';

/// Shown when the goal the link names is not on the account.
const String kGoalMissingLine = 'This goal is not on your account.';

/// The button at the bottom of an active goal's tree that opens the small goal setup.
const String kNewSmallGoalLine = '+ New small goal';

/// The inline button on a ready skill that opens its self-assessment.
const String kIDidItLine = 'I did it';

/// The link on the tree of a goal that supports another, up to the Big tree, whose title is
/// `kNorthStarTitle` (north_star_tree_widget.dart, plan 2026-12-26, D17, PIN-17).
const String kUpToNorthStarLine = 'Up to your goals';

/// What a sheet skill in a subject that is not vetted shows in place of its lessons (plan
/// 2026-12-26, D13, PIN-13).
const String kNotYetAvailableLine = 'Not yet available for this subject';

/// The button under [kNotYetAvailableLine] that asks for the subject.
const String kRequestSubjectLine = 'Request';

/// The button's words once the subject is requested.
const String kRequestedLine = 'Requested';

/// One upload's sheet skill on a Little tree (plan 2026-12-26, Task 2.2, D3, PIN-3): the
/// lessons whose items the AI sort placed under no small goal, in its Vocabulary and Grammar
/// groups, titled after the upload.
class SheetSkillBranch {
  const SheetSkillBranch(
      {required this.skill, required this.subject, required this.groups});

  final SheetSkill skill;

  /// The subject of the upload's sheets.
  final String subject;

  /// Each group's lessons as pills, Vocabulary then Grammar. A group with no lesson has no
  /// entry.
  final Map<SheetSkillGroup, List<LessonPill>> groups;

  /// Whether the subject is vetted, so the lessons show. Else the branch shows
  /// [kNotYetAvailableLine] and a Request button (PIN-13).
  bool get available => isVettedSubject(subject);
}

/// The lessons of one Little tree: each skill's lessons as pills, and the sheet skills.
class LittleTreeLessons {
  const LittleTreeLessons(
      {this.bySkill = const {}, this.sheetSkills = const []});

  static const LittleTreeLessons none = LittleTreeLessons();

  /// Each small goal id of the goal to its lessons' pills, in sheet and lesson order.
  final Map<String, List<LessonPill>> bySkill;

  /// The sheet skills of the uploads linked to a small goal of the goal, in sheet order.
  final List<SheetSkillBranch> sheetSkills;

  /// Every pill the tree draws. A sheet skill that is not [SheetSkillBranch.available] draws
  /// no pill, so its lessons are left out.
  Iterable<LessonPill> get pills => [
        for (final p in bySkill.values) ...p,
        for (final s in sheetSkills)
          if (s.available)
            for (final g in s.groups.values) ...g,
      ];

  /// True when no lesson and no sheet skill shows.
  bool get isEmpty => bySkill.isEmpty && sheetSkills.isEmpty;
}

/// The lessons of [goal]'s Little tree (plan 2026-12-26, Task 2.2, D2, D3, PIN-3, PIN-13).
/// Pure.
///
/// * A course lesson takes the small goal whose `itemIds` hold most of its items
///   (`withCourseSkills`, skill_mapping.dart). A lesson with no matched item is on no Little
///   tree.
/// * An own-sheet lesson keeps the skill its build gave it: a small goal the AI sort named, or
///   its upload's sheet skill.
/// * A lesson sits on this tree when its skill is a small goal of [goal]. A sheet skill sits
///   on this tree when [sheetGoals] links one of its sheets to a small goal of [goal], so a
///   sheet linked to two goals shows its sheet skill on both trees. Its lessons group under
///   Vocabulary and Grammar (`sheetSkillGroupOfLesson`).
/// * A sheet in a subject that is not vetted keeps its sheet skill, which shows
///   [kNotYetAvailableLine] in place of its lessons (`SheetSkillBranch.available`).
/// * A vetted sheet skill that holds no lesson, because the AI sort placed every item under
///   small goals, is left out, so no empty titled branch draws (Task 3.1, Phase 2 Checkpoint
///   ruling, fork A, 2026-12-28).
///
/// [smallGoals] holds every small goal on the account, in goal order. [sheetGoals] maps a
/// lean sheet id to the small goal ids its material is linked to (`goalLinksBySheet`). The
/// pills read the fold's [mastery], each item's formats ([formatsOf]) and the lessons whose
/// first run ended ([lessonsDone]), as the learning tree model does (`learningTreeOf`).
LittleTreeLessons littleTreeLessonsOf({
  required BigGoal goal,
  required Iterable<SmallGoal> smallGoals,
  required Iterable<LessonSheet> sheets,
  required Map<String, MasteryState> mastery,
  required Set<AttemptFormat>? Function(String itemId) formatsOf,
  Set<String> lessonsDone = const {},
  Map<String, Set<String>> sheetGoals = const {},
}) {
  final all = smallGoals.toList();
  final skillIds = {
    for (final s in all)
      if (s.bigGoalId == goal.id) s.id
  };
  final tree = learningTreeOf(
    sheets: withCourseSkills(sheets, all),
    mastery: mastery,
    formatsOf: formatsOf,
    lessonsDone: lessonsDone,
  );
  final bySkill = <String, List<LessonPill>>{};
  final sheetSkills = <String, (SheetSkill, String)>{};
  final groups = <String, Map<SheetSkillGroup, List<LessonPill>>>{};
  for (final b in tree.branches) {
    final sheet = b.sheet;
    final skill = sheet.sheetSkill;
    final linked = sheetGoals[sheet.id]?.any(skillIds.contains) ?? false;
    final vetted = isVettedSubject(sheet.subject);
    if (skill != null && linked) {
      sheetSkills.putIfAbsent(skill.id, () => (skill, sheet.subject));
      groups.putIfAbsent(skill.id, () => {});
    }
    for (final p in b.pills) {
      final id = p.lesson.skillId;
      if (id == null) continue;
      if (vetted && skillIds.contains(id)) {
        (bySkill[id] ??= []).add(p);
      } else if (skill != null && linked && (id == skill.id || !vetted)) {
        (groups[skill.id]![sheetSkillGroupOfLesson(p.lesson)] ??= []).add(p);
      }
    }
  }
  return LittleTreeLessons(
    bySkill: bySkill,
    sheetSkills: [
      for (final e in sheetSkills.entries)
        // A vetted sheet skill that holds no lesson after the sort draws no branch, so no
        // empty titled card shows (Task 3.1, Phase 2 Checkpoint ruling, fork A, 2026-12-28).
        // A sheet skill that is not vetted keeps its branch for the not-yet-available line.
        if (!isVettedSubject(e.value.$2) || groups[e.key]!.isNotEmpty)
          SheetSkillBranch(
            skill: e.value.$1,
            subject: e.value.$2,
            groups: {
              for (final g in SheetSkillGroup.values)
                if (groups[e.key]![g] case final pills?) g: pills,
            },
          ),
    ],
  );
}

/// Whether an item in [state] has left Learning: waiting for a surprise check, or Mastered. No
/// state yet is still Learning.
bool leftLearning(MasteryState? state) => switch (state?.status) {
      MasteryStatus.waiting || MasteryStatus.mastered => true,
      _ => false,
    };

/// The `leftLearning` test of the goal model over [mastery]: whether an item has left Learning,
/// read through [goalItemState], so a word the lessons merged into another ([mergedWords])
/// leaves with that word. Pure.
bool Function(String itemId) leftLearningIn(
        Map<String, MasteryState> mastery, MergedWords mergedWords) =>
    (id) => leftLearning(goalItemState(id, mastery, mergedWords));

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
/// [assessments] give each done skill its latest "I did it". [mergedWords] are the words the
/// lessons merged into another, which count with that word ([goalItemState]). Pure.
GoalTree goalTreeOf(BigGoal goal, Iterable<SmallGoal> smallGoals,
    Map<String, MasteryState> mastery,
    {ItemKind? Function(String itemId)? kindOf,
    Iterable<SelfAssessment> assessments = const [],
    MergedWords mergedWords = const {}}) {
  final all = smallGoals.toList();
  final byId = {for (final s in all) s.id: s};
  final latest = <String, SelfAssessment>{};
  for (final a in assessments) {
    final seen = latest[a.smallGoalId];
    if (seen == null || a.day > seen.day) latest[a.smallGoalId] = a;
  }
  final left = leftLearningIn(mastery, mergedWords);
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

/// The reason a failed goal read carries when a link opens the main goal's Little tree.
const String kMainGoalReadReason =
    'while finding the main goal to open its tree';

/// The id of the main goal ([mainGoalOf]) on [goals], or the app's shared goal source when
/// null. Null when no goal is active, or when the goals fail to load (reported).
Future<String?> mainGoalIdOf({GoalSource? goals}) async {
  try {
    return mainGoalOf((await (goals ?? sharedGoalSource()).load()).bigGoals)
        ?.id;
  } catch (e, s) {
    reportCaught(e, s, reason: kMainGoalReadReason);
    return null;
  }
}

/// The query parameters of the goal tree route for the goal [goalId]: that goal's Little
/// tree. With no goal they are empty, so the route opens the Goals tab, the Big tree.
Map<String, String> goalTreeParams(String? goalId) =>
    goalId == null || goalId.isEmpty ? const {} : {'goal': goalId};

/// Opens the main goal's Little tree (plan 2026-12-26, Task 3.1, #638). Every link that once
/// opened the retired tree pages opens it. An account with no active goal lands on the Goals
/// tab, the Big tree, which offers "+ Add a goal or a skill" (`kAddGoalOrSkillLine`). Under
/// the app's router it pushes the goal tree route by name, so Back returns to the caller.
/// With no router, as in a widget test, it pushes the screen with what the caller holds.
/// Completes when the tree closes.
Future<void> openMainGoalTree(
  BuildContext context, {
  GoalSource? goals,
  JpStore? store,
  Future<List<LessonSheet>> Function()? loadSheets,
  Clock clock = const SystemClock(),
}) async {
  final id = await mainGoalIdOf(goals: goals);
  if (!context.mounted) return;
  if (GoRouter.maybeOf(context) != null) {
    await context.pushNamed<void>(GoalTreeWidget.routeName,
        queryParameters: goalTreeParams(id));
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => mainGoalTreeScreen(id,
        goals: goals, store: store, loadSheets: loadSheets, clock: clock),
  ));
}

/// The screen the goal tree route shows for [goalId]: that goal's Little tree, or with no
/// goal the Goals tab's Big tree.
Widget mainGoalTreeScreen(
  String? goalId, {
  GoalSource? goals,
  JpStore? store,
  Future<List<LessonSheet>> Function()? loadSheets,
  Clock clock = const SystemClock(),
}) =>
    goalId == null || goalId.isEmpty
        ? NorthStarTreeWidget(goals: goals, store: store)
        : GoalTreeWidget(
            goalId: goalId,
            goals: goals,
            store: store,
            loadSheets: loadSheets,
            clock: clock);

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
  const GoalTreeWidget({
    super.key,
    this.goalId,
    this.goals,
    this.store,
    this.catalog,
    this.loadSheets,
    this.loadSheetGoals,
    this.requests,
    this.clock = const SystemClock(),
    this.uploadReady = kSheetUploadReady,
    this.uploader,
    this.reviewer,
  });

  static String routeName = 'quietRoomGoalTree';
  static String routePath = '/quietRoomGoalTree';

  final String? goalId;

  /// Null reads the app's goal source ([sharedGoalSource]).
  final GoalSource? goals;

  /// Null uses the app's one shared store (`sharedJpStore`).
  final JpStore? store;

  /// Handed to the skill detail. Null loads the shipped catalog there.
  final ItemCatalog? catalog;

  /// Reads the sheets whose lessons sit in the skills. Null reads the course's lessons
  /// (`courseLessonSheets`), which hold each ready sheet of the learner's own.
  final Future<List<LessonSheet>> Function()? loadSheets;

  /// Reads each lean sheet's linked small goal ids (`SheetGoalLinks.bySheet`). Null reads the
  /// signed-in account's, or none signed out.
  final Future<Map<String, Set<String>>> Function()? loadSheetGoals;

  /// Saves a request for a subject that is not vetted. Null uses the signed-in account's
  /// store, and signed out the Request button is off.
  final SubjectRequestStore? requests;

  /// Handed to a lesson's page.
  final Clock clock;

  /// Whether Add a sheet opens the upload: `kSheetUploadReady`. Tests pass their own.
  final bool uploadReady;

  /// The upload Add a sheet opens. Null uses the signed-in account on Firebase.
  final SheetUploader? uploader;

  /// The review the upload's job view opens. Null uses the uploader's account on Firebase.
  final SheetReviewer? reviewer;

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

  /// Whether the goal shown supports another goal on the account, so its tree links up to the
  /// Big tree.
  bool _supportsAnother = false;

  /// The sheets whose lessons sit in the skills, their links, and the lesson ends, read after
  /// the tree shows. Until they load, or if they fail, no lesson shows.
  List<LessonSheet>? _sheets;
  Map<String, Set<String>> _sheetGoals = const {};
  Set<String> _lessonsDone = const {};
  String? _justDone;
  LittleTreeLessons _lessons = LittleTreeLessons.none;

  /// The subjects the account has requested, and the ones whose request is saving.
  final Set<String> _requested = {};
  final Set<String> _requesting = {};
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
        old.catalog != widget.catalog ||
        old.loadSheets != widget.loadSheets ||
        old.loadSheetGoals != widget.loadSheetGoals) {
      _source = null;
      _store = null;
      _catalog = null;
      _tree = null;
      _sheets = null;
      _sheetGoals = const {};
      _lessonsDone = const {};
      _justDone = null;
      _lessons = LittleTreeLessons.none;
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
          _loaded = true;
        });
      }
      // A later load (a live goal change, or a screen that returned) took over: it loads the
      // catalog and the lessons if they are needed.
      if (!mounted || load != _loads) return;
      final anyItem = goals.smallGoals
          .any((s) => s.bigGoalId == goal?.id && s.itemIds.isNotEmpty);
      if (goal != null && anyItem && _catalog == null) {
        await _loadCatalog(load);
      }
      // A goal with no skill has no lesson to place and no sheet linked to it.
      if (!mounted || load != _loads) return;
      if (goal != null && goals.smallGoals.any((s) => s.bigGoalId == goal.id)) {
        await _loadLessons(load, store);
      }
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree');
      if (mounted && load == _loads) setState(() => _error = e);
    }
  }

  /// The tree of the loaded goal, or null with none. It places the loaded lessons too.
  GoalTree? _draw() {
    final goal = _goal;
    final catalog = _catalog;
    final sheets = _sheets;
    if (goal != null && sheets != null) {
      final lookup =
          lookupWithOwnSheets(catalog?.byId ?? noCourseLookup, sheets);
      _lessons = littleTreeLessonsOf(
        goal: goal,
        smallGoals: _smallGoals,
        sheets: sheets,
        mastery: _mastery,
        formatsOf: (id) => lookup(id)?.formats,
        lessonsDone: _lessonsDone,
        sheetGoals: _sheetGoals,
      );
    } else {
      _lessons = LittleTreeLessons.none;
    }
    return goal == null
        ? null
        : goalTreeOf(goal, _smallGoals, _mastery,
            kindOf: catalog == null ? null : (id) => catalog.byId(id)?.kind,
            assessments: _assessments,
            mergedWords: mergedWordsOf(sheets));
  }

  /// Reads the sheets, their goal links and the lesson ends, then draws the lessons into the
  /// skills. A failed read is reported and shows no lesson: the tree still stands.
  Future<void> _loadLessons(int load, JpStore store) async {
    try {
      final sheets = await _readSheets();
      final links = await _readSheetGoals();
      final ends = await store.eventsOfKind(JpEventKind.lessonDone);
      if (!mounted || load != _loads) return;
      setState(() {
        _sheets = sheets;
        _sheetGoals = links;
        _lessonsDone = resolveLessonsDone(ends);
        _justDone = justDoneLessonOf(ends);
        _tree = _draw();
      });
      await _readRequests(load);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while loading the goal tree lessons');
    }
  }

  /// The sheets, or none for an account with no course and no material.
  Future<List<LessonSheet>> _readSheets() async {
    try {
      return await (widget.loadSheets ?? courseLessonSheets)();
    } on CourseNoMaterial {
      // quiet: no material is a state of the account, not a fault; the tree shows no lesson
      return const [];
    }
  }

  /// The goal links of the learner's ready sheets, or none when the read fails (reported).
  Future<Map<String, Set<String>>> _readSheetGoals() async {
    try {
      final given = widget.loadSheetGoals;
      if (given != null) return await given();
      final uid = signedInUid();
      if (uid == null) return const {};
      return await SheetGoalLinks(
              uid: uid, firestore: FirebaseFirestore.instance)
          .bySheet();
    } catch (e, s) {
      reportCaught(e, s, reason: kGoalLinksReadReason);
      return const {};
    }
  }

  /// The request store: the one given, else the signed-in account's, else none.
  SubjectRequestStore? get _requestStore {
    final given = widget.requests;
    if (given != null) return given;
    final uid = signedInUid();
    return uid == null
        ? null
        : SubjectRequestStore(firestore: FirebaseFirestore.instance, uid: uid);
  }

  /// Reads whether each subject on the tree that is not vetted is already requested, so its
  /// button reads [kRequestedLine]. A failed read leaves the button on (reported).
  Future<void> _readRequests(int load) async {
    final store = _requestStore;
    if (store == null) return;
    final subjects = {
      for (final s in _lessons.sheetSkills)
        if (!s.available && !_requested.contains(s.subject)) s.subject
    };
    for (final subject in subjects) {
      try {
        if (await store.isRequested(subject) && mounted && load == _loads) {
          setState(() => _requested.add(subject));
        }
      } catch (e, s) {
        reportCaught(e, s, reason: 'while reading a subject request');
      }
    }
  }

  /// Requests [subject] (subject_request_store.dart): the button reads [kRequestedLine] once
  /// it saves. A failed save is reported and leaves the button on.
  Future<void> _request(String subject) async {
    final store = _requestStore;
    if (store == null || _requesting.contains(subject)) return;
    setState(() => _requesting.add(subject));
    var saved = false;
    try {
      await store.request(subject);
      saved = true;
    } catch (e, s) {
      reportCaught(e, s, reason: 'while requesting a subject');
    }
    if (!mounted) return;
    setState(() {
      _requesting.remove(subject);
      if (saved) _requested.add(subject);
    });
  }

  /// Opens [pill]'s lesson page, then loads the tree again: the page may have moved its fill.
  Future<void> _openLesson(LessonPill pill) async {
    await openSheetLessonPage(context, pill.lesson.id,
        store: _store, sheets: _sheets, clock: widget.clock);
    if (mounted) await _load();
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

  /// Add a sheet (sheet_job_widget.dart, `openAddSheet`, plan 2026-12-26, Task 3.1). With no
  /// [goalId] it asks which goal first. A goal gap passes its skill's id, so it skips the
  /// picker. Then the tree loads again with the sheets read anew.
  Future<void> _addSheet({String? goalId}) async {
    await openAddSheet(context,
        goalId: goalId,
        goals: _source,
        uploader: widget.uploader,
        reviewer: widget.reviewer,
        uploadReady: widget.uploadReady);
    if (mounted) await _load();
  }

  /// Whether [b]'s skill is a goal gap: the lessons loaded, it is active and not done (a
  /// paused or dropped skill asks for no sheet, as the goal picker leaves it out), no lesson
  /// sits in it, and no sheet is linked to it.
  bool _isGap(SkillBranch b) {
    if (_sheets == null || b.status == SkillStatus.done) return false;
    if (b.skill.status != GoalStatus.active) return false;
    final id = b.skill.id;
    if (_lessons.bySkill[id]?.isNotEmpty ?? false) return false;
    return !_sheetGoals.values.any((goals) => goals.contains(id));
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

  /// Opens the Big tree (north_star_tree_widget.dart, plan 2026-12-11 onboarding, Task 10),
  /// the level above a goal that supports another.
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

  // The Goals tab page is the Big tree (north_star_tree_widget.dart, plan 2026-12-26, Task
  // 2.2, #639), so no Little tree marks the tab current, and its Goals tab opens the Big tree.
  @override
  Widget build(BuildContext context) =>
      QuietRoomNavFrame(current: null, child: _screen(context));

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
          // pills to the roots row (the shared trunk, tree_trunk.dart).
          TreeTrunk(
            trunkKey: const ValueKey('tree-trunk'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _milestone(t, tree),
                const SizedBox(height: 16),
                for (final pair in pairsOf(<Widget Function(bool left)>[
                  for (final b in tree.branches)
                    (left) => _branch(t, b, left: left),
                  for (final s in _lessons.sheetSkills)
                    (left) => _sheetSkill(t, s, left: left),
                ]))
                  _pair(pair),
                _roots(t, tree),
              ],
            ),
          ),
          // The four lesson pill states, once a lesson shows (board LTSheets, #493).
          if (_lessons.pills.isNotEmpty) ...[
            const SizedBox(height: 12),
            const LessonPillLegend(),
          ],
          if (tree.goal.status == GoalStatus.active) ...[
            const SizedBox(height: 16),
            // Add a sheet asks which goal first (#638).
            Align(
              alignment: Alignment.centerLeft,
              child: QrSecondaryButton(
                key: const ValueKey('tree-add-sheet'),
                label: kAddASheet,
                onPressed: () => unawaited(_addSheet()),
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

  /// The twig that joins a pill to the trunk.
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

  /// One row of the tree: two skills, one each side of the trunk, or one on the left. Each
  /// entry draws its skill on the side it is given.
  Widget _pair(List<Widget Function(bool left)> pair) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: pair.first(true)),
            const SizedBox(width: kTreeTrunkWidth),
            Expanded(
                child:
                    pair.length > 1 ? pair[1](false) : const SizedBox.shrink()),
          ],
        ),
      );

  /// The pill labels of one branch's [pills]: each names its own sheet, with the page position
  /// when sibling pages of one upload share a name (`lessonPillLabelsOf`, Phase 3 Checkpoint
  /// ruling, fork B, 2026-12-29, and Phase 5 ask, fork A).
  Map<String, String> _branchLabels(Iterable<LessonPill> pills) =>
      lessonPillLabelsOf(pills, _sheets ?? const []);

  /// [pills] inside a skill: each lesson as a pill (lesson_pill.dart), named by [labels]
  /// ([_branchLabels]), the lesson just done with its gold ring. A tap opens the lesson's page.
  Widget _pills(List<LessonPill> pills,
          {required Key key, required Map<String, String> labels}) =>
      Padding(
        key: key,
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in pills)
              LessonPillView(
                key: ValueKey('tree-lesson ${p.lesson.id}'),
                pill: p,
                label: labels[p.lesson.id],
                justDone: _justDone == p.lesson.id,
                onTap: () => unawaited(_openLesson(p)),
              ),
          ],
        ),
      );

  /// One upload's sheet skill as a branch joined to the trunk, [left] or right of it: its
  /// title, then its Vocabulary and Grammar groups of lesson pills. In a subject that is not
  /// vetted it shows [kNotYetAvailableLine] and a Request button in their place (PIN-13).
  Widget _sheetSkill(QuietRoomTokens t, SheetSkillBranch s,
      {required bool left}) {
    final id = s.skill.id;
    final requested = _requested.contains(s.subject);
    final labels = _branchLabels([for (final g in s.groups.values) ...g]);
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.skill.title,
              key: ValueKey('tree-sheet-skill-title $id'),
              style: qrText(t,
                  size: 15, weight: FontWeight.w600, color: t.inkStrong)),
          if (s.available)
            for (final e in s.groups.entries) ...[
              const SizedBox(height: 8),
              Text(e.key.label,
                  key: ValueKey('tree-sheet-group $id ${e.key.name}'),
                  style: qrText(t,
                      size: 13, weight: FontWeight.w600, color: t.inkMuted)),
              _pills(e.value,
                  key: ValueKey('tree-sheet-group-lessons $id ${e.key.name}'),
                  labels: labels),
            ]
          else ...[
            const SizedBox(height: 6),
            Text(kNotYetAvailableLine,
                key: ValueKey('tree-not-yet-available $id'),
                style: qrText(t, size: 13, color: t.inkMuted)),
            const SizedBox(height: 8),
            QrSecondaryButton(
              key: ValueKey('tree-request $id'),
              label: requested ? kRequestedLine : kRequestSubjectLine,
              onPressed: requested ||
                      _requesting.contains(s.subject) ||
                      _requestStore == null
                  ? null
                  : () => unawaited(_request(s.subject)),
            ),
          ],
        ],
      ),
    );
    const stub = Padding(
      padding: EdgeInsets.only(top: 22),
      child: TreeTwig(length: _stub),
    );
    return Row(
      key: ValueKey('tree-sheet-skill $id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!left) stub,
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(_pillRadius),
            ),
            child: body,
          ),
        ),
        if (left) stub,
      ],
    );
  }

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
          // The skill's lessons sit inside it (plan 2026-12-26, Task 2.2, #493).
          if (_lessons.bySkill[b.skill.id] case final pills?)
            _pills(pills,
                key: ValueKey('tree-skill-lessons ${b.skill.id}'),
                labels: _branchLabels(pills)),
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
    // The twig that joins the pill to the trunk, on the trunk's side.
    const stub = Padding(
      padding: EdgeInsets.only(top: 22),
      child: TreeTwig(length: _stub),
    );
    final branch = InkWell(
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
    // A goal gap: a skill of an active goal with no lesson and no sheet, under its branch.
    // Its Add a sheet for this goal skips the goal picker (#638).
    if (_goal?.status != GoalStatus.active || !_isGap(b)) return branch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        branch,
        Padding(
          padding:
              EdgeInsets.only(left: left ? 0 : _stub, right: left ? _stub : 0),
          child: _gap(t, b.skill.id),
        ),
      ],
    );
  }

  /// The goal gap under the skill [skillId]: a dashed box with [kGapLine] and Add a sheet for
  /// this goal, which opens the upload for that skill with no goal picker.
  Widget _gap(QuietRoomTokens t, String skillId) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: CustomPaint(
          key: ValueKey('tree-gap $skillId'),
          painter: DashedBorderPainter(color: t.inkSubtle, radius: 16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kGapLine, style: qrText(t, size: 12.5, color: t.inkMuted)),
                QrQuietLink(
                  key: ValueKey('tree-gap-add $skillId'),
                  label: kGapAddSheet,
                  onPressed: () => unawaited(_addSheet(goalId: skillId)),
                ),
              ],
            ),
          ),
        ),
      );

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
