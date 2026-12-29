// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The learning tree model (plan 2026-12-16-lessons-and-learning-tree, Task 6, D5, D6, PIN-5,
// PIN-6). Pure: it reads the fold's item states and the lessons it is given, and no store,
// clock or random source.
//
// Each item grows through five stages (D6, docs/design/lessons-and-learning-tree.md):
// * seed: Not met (no state, or New);
// * leaves: Learning, one leaf per format the item has, each leaf filling with its format's
//   ticks up to [kFormatCreditsNeeded];
// * bud: left Learning, no surprise check passed yet;
// * petals: one petal per check passed, below [kChecksToMaster];
// * blossom: Mastered. A miss after Mastered keeps the label, so it keeps the blossom.
//
// One count function ([stageCountOf]) counts items by stage. Home's stage counts and the core
// skills' studied count both call it, and "studied" is every item past Seed (#488, D15).
//
// Pills keep the skill tree's four states ([SkillStatus]). Their fill differs by pill (D5):
// * a lesson pill fills by its items' Learning ticks, so a lesson grows as it is answered;
// * a skill pill fills by its items past Learning, as the goal tree's bar does.
//
// Each sheet is one branch with its lessons as pills, in sheet order. A goal has a sheet when
// the learner linked a sheet on the tree to it (plan 2026-12-16-sheet-upload-and-extraction,
// Task 5, D4, PIN-4: the links sit on the sheet's material), or when an item of the goal is on
// a sheet's lessons. A small goal with neither is a gap (the OPM, SD5: a goal with no sheet
// shows as a gap, never as an error). Each branch carries the goals its sheet is linked to, so
// Your tree shows the sheet under them.

import '../../components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, kFormatCreditsNeeded;
import '../../components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState, MasteryStatus, kChecksToMaster;
import '../goals/goal_model.dart'
    show SkillStatus, SmallGoal, itemsPastLearning, skillStatus;
import '../lesson_label.dart' show lessonLabel;
import '../lessons/lesson_model.dart' show Lesson, LessonSheet;

/// The five stages an item grows through (D6).
enum ItemStage {
  /// Not met.
  seed,

  /// In Learning: one leaf per format.
  leaves,

  /// Left Learning, waiting for its first surprise check.
  bud,

  /// Left Learning, with one petal per surprise check passed.
  petals,

  /// Mastered.
  blossom,
}

/// The stage of an item in [state]; null is an item with no state, Not met.
ItemStage stageOf(MasteryState? state) => switch (state?.status) {
      null || MasteryStatus.neu => ItemStage.seed,
      MasteryStatus.learning => ItemStage.leaves,
      MasteryStatus.waiting =>
        state!.checks > 0 ? ItemStage.petals : ItemStage.bud,
      MasteryStatus.mastered => ItemStage.blossom,
    };

/// The one stage count (plan 2026-12-16-sheet-upload-and-extraction, Task 14, #488, D15,
/// PIN-15): how many of [itemIds] sit at each stage, where [stage] names an item's stage. An
/// id listed twice counts once. Every stage has an entry, zero when no item sits there.
///
/// Your tree's stage counts on Home (`gardenCountOf`, tonight_card.dart) and the core skills'
/// studied count (`coreSkillsOf`, core_skills.dart) both call it, so the two count by one rule.
/// Pure.
Map<ItemStage, int> stageCountOf(
    Iterable<String> itemIds, ItemStage Function(String itemId) stage) {
  final seen = <String>{};
  final count = {for (final s in ItemStage.values) s: 0};
  for (final id in itemIds) {
    if (seen.add(id)) {
      final s = stage(id);
      count[s] = count[s]! + 1;
    }
  }
  return count;
}

/// The items of a [stageCountOf] count past Seed: met in a lesson or practice. The core
/// skills call them studied (D15).
int itemsPastSeed(Map<ItemStage, int> count) => count.entries
    .where((e) => e.key != ItemStage.seed)
    .fold(0, (sum, e) => sum + e.value);

/// Whether [state] has left Learning: waiting for a check, or Mastered.
bool _pastLearning(MasteryState? state) => switch (stageOf(state)) {
      ItemStage.bud || ItemStage.petals || ItemStage.blossom => true,
      ItemStage.seed || ItemStage.leaves => false,
    };

/// One leaf of an item: a format it has, and its ticks as dots.
class TreeLeaf {
  const TreeLeaf(
      {required this.format, required this.have, required this.need});

  final AttemptFormat format;

  /// The ticks the format holds, capped at [need].
  final int have;

  /// The ticks the format needs to leave Learning ([kFormatCreditsNeeded]).
  final int need;

  bool get full => have >= need;
}

/// How far one item has grown: its stage, its leaves and its petals.
class ItemGrowth {
  const ItemGrowth({
    required this.itemId,
    required this.stage,
    required this.leaves,
    required this.petals,
  });

  final String itemId;
  final ItemStage stage;

  /// One leaf per format the item has, in [AttemptFormat] order.
  final List<TreeLeaf> leaves;

  /// The surprise checks passed, 0 to [kChecksToMaster]. A blossom shows them all.
  final int petals;

  /// The Learning ticks the item holds, every leaf capped at its need.
  int get ticks => leaves.fold(0, (sum, l) => sum + l.have);

  /// The Learning ticks the item needs across its leaves.
  int get need => leaves.fold(0, (sum, l) => sum + l.need);

  /// Whether the item has left Learning.
  bool get pastLearning =>
      stage == ItemStage.bud ||
      stage == ItemStage.petals ||
      stage == ItemStage.blossom;
}

/// The growth of item [itemId] in [state] (null for Not met), whose formats are [formats].
/// An item past Learning has every leaf full, though a cached state may hold fewer credits.
ItemGrowth itemGrowthOf(
    String itemId, MasteryState? state, Set<AttemptFormat> formats) {
  final stage = stageOf(state);
  final past = _pastLearning(state);
  final leaves = [
    for (final f in AttemptFormat.values)
      if (formats.contains(f))
        () {
          final need = kFormatCreditsNeeded[f]!;
          final have = past ? need : (state?.ticks(f) ?? 0);
          return TreeLeaf(
              format: f, have: have < need ? have : need, need: need);
        }(),
  ];
  final petals = switch (stage) {
    ItemStage.blossom => kChecksToMaster,
    ItemStage.petals => state!.checks.clamp(0, kChecksToMaster),
    _ => 0,
  };
  return ItemGrowth(
      itemId: itemId, stage: stage, leaves: leaves, petals: petals);
}

/// The name a lesson pill shows for its [sheet]: the 第N課 label of a numbered course sheet,
/// else the sheet's title, else its upload's title, else its id. Each sheet numbers its
/// lessons from 1, so the name tells two "Lesson 1" pills of one skill apart (#493).
String lessonSheetNameOf(LessonSheet sheet) {
  if (sheet.number case final int n) return lessonLabel(n);
  if (sheet.title.trim().isNotEmpty) return sheet.title;
  final upload = sheet.sheetSkill?.title ?? '';
  return upload.trim().isNotEmpty ? upload : sheet.id;
}

/// One lesson as a pill: its items' growth, its tick fill (D5) and its sheet's name.
class LessonPill {
  const LessonPill({
    required this.lesson,
    required this.items,
    required this.firstRunDone,
    this.sheetName = '',
  });

  final Lesson lesson;

  /// The name of the lesson's sheet ([lessonSheetNameOf]), or empty when the pill was made
  /// without its sheet.
  final String sheetName;

  /// The growth of each item the lesson teaches, in lesson order.
  final List<ItemGrowth> items;

  /// Whether the lesson's first run has ended (a `lesson_done` event names it, PIN-4).
  final bool firstRunDone;

  /// The Learning ticks the lesson's items hold.
  int get ticks => items.fold(0, (sum, i) => sum + i.ticks);

  /// The Learning ticks the lesson's items need.
  int get need => items.fold(0, (sum, i) => sum + i.need);

  /// The pill's fill, 0 to 1: [ticks] over [need]. A lesson whose items need no tick fills
  /// once every item has left Learning.
  double get fill {
    if (need > 0) return ticks / need;
    return items.isNotEmpty && items.every((i) => i.pastLearning) ? 1 : 0;
  }

  /// The pill's state, in the skill tree's four states. A lesson has no gate, so it is never
  /// locked. It is ready once every item has left Learning, done once every item is Mastered,
  /// and growing until then.
  SkillStatus get status {
    if (items.isEmpty) return SkillStatus.growing;
    if (items.every((i) => i.stage == ItemStage.blossom)) {
      return SkillStatus.done;
    }
    if (items.every((i) => i.pastLearning)) return SkillStatus.ready;
    return SkillStatus.growing;
  }
}

/// One sheet as a branch: its lessons as pills, in sheet order.
class SheetBranch {
  const SheetBranch(
      {required this.sheet, required this.pills, this.goals = const []});

  final LessonSheet sheet;
  final List<LessonPill> pills;

  /// The shown small goals the learner linked this sheet to, in the order the goals were
  /// given (PIN-4).
  final List<SmallGoal> goals;

  /// The Learning ticks across the branch's pills.
  int get ticks => pills.fold(0, (sum, p) => sum + p.ticks);

  /// The Learning ticks the branch's pills need.
  int get need => pills.fold(0, (sum, p) => sum + p.need);
}

/// One small goal as a pill: its state and its past-Learning fill.
class SkillPill {
  const SkillPill(
      {required this.skill,
      required this.status,
      required this.past,
      required this.total});

  final SmallGoal skill;
  final SkillStatus status;

  /// The skill's items that have left Learning.
  final int past;

  /// The skill's items.
  final int total;

  /// The pill's fill, 0 to 1: [past] over [total], or 0 for a skill with no items.
  double get fill => total == 0 ? 0 : past / total;
}

/// A small goal with no sheet: no sheet on the tree is linked to it, and no item of it is on
/// any sheet's lessons.
class GoalGap {
  const GoalGap({required this.skill});

  final SmallGoal skill;
}

/// The whole learning tree: one branch per sheet, one pill per skill and one gap per goal with
/// no sheet.
class LearningTree {
  const LearningTree({
    required this.branches,
    required this.skills,
    required this.gaps,
    required Map<String, ItemGrowth> items,
  }) : _items = items;

  /// One branch per sheet, in the order the sheets were given.
  final List<SheetBranch> branches;

  /// One pill per small goal, in the order the goals were given.
  final List<SkillPill> skills;

  /// The small goals with no sheet, in the order the goals were given.
  final List<GoalGap> gaps;

  final Map<String, ItemGrowth> _items;

  /// The growth of item [itemId] on a sheet, or null for an item on no sheet.
  ItemGrowth? item(String itemId) => _items[itemId];

  /// True when the tree has no sheet: Your tree then shows Add a sheet.
  bool get isEmpty => branches.isEmpty;
}

/// The learning tree of [sheets] over the fold's item states [mastery].
///
/// [lessonsDone] holds the ids of the lessons whose first run has ended
/// (`resolveLessonsDone`). [smallGoals] give the skill pills and the gaps.
/// [smallGoals] holds the goals to show (the caller leaves out paused and dropped goals), and
/// each one with no linked sheet and no item on any sheet becomes a gap.
///
/// [sheetGoals] maps a sheet id to the ids of the goals the learner linked it to
/// (`goalLinksBySheet` in materials.dart, PIN-4). A link to a sheet not in [sheets], or to a
/// goal not in [smallGoals], fills no gap.
///
/// [formatsOf] names an item's formats as the item catalog does, such as
/// `(id) => catalog.byId(id)?.formats` (operator ruling 2026-12-17). The fold's Learning exit
/// asks for the same formats, so each item has one leaf per format it has. An item the
/// callback returns null for has no format and grows no leaf. Pure.
LearningTree learningTreeOf({
  required Iterable<LessonSheet> sheets,
  required Map<String, MasteryState> mastery,
  required Set<AttemptFormat>? Function(String itemId) formatsOf,
  Set<String> lessonsDone = const {},
  Iterable<SmallGoal> smallGoals = const [],
  Map<String, Set<String>> sheetGoals = const {},
}) {
  final sheetList = sheets.toList();
  final goals = smallGoals.toList();
  final items = <String, ItemGrowth>{};
  ItemGrowth growth(String id) =>
      items[id] ??= itemGrowthOf(id, mastery[id], formatsOf(id) ?? const {});

  final linked = <String>{};
  final branches = [
    for (final s in sheetList)
      SheetBranch(
        sheet: s,
        pills: [
          for (final l in s.lessons)
            LessonPill(
              lesson: l,
              items: [for (final i in l.items) growth(i.id)],
              firstRunDone: lessonsDone.contains(l.id),
              sheetName: lessonSheetNameOf(s),
            ),
        ],
        goals: [
          for (final g in goals)
            if (sheetGoals[s.id]?.contains(g.id) ?? false) g,
        ],
      ),
  ];
  for (final b in branches) {
    linked.addAll(b.goals.map((g) => g.id));
  }

  bool left(String id) => _pastLearning(mastery[id]);
  final skills = [
    for (final g in goals)
      SkillPill(
        skill: g,
        status: skillStatus(g, goals, leftLearning: left),
        past: itemsPastLearning(g, leftLearning: left),
        total: g.itemIds.length,
      ),
  ];
  final gaps = [
    for (final g in goals)
      if (!linked.contains(g.id) && !g.itemIds.any(items.containsKey))
        GoalGap(skill: g),
  ];
  return LearningTree(
      branches: branches, skills: skills, gaps: gaps, items: items);
}
