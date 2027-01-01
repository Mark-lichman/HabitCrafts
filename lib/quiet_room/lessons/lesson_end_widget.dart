// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The lesson end, "What grew" (plan 2026-12-16-lessons-and-learning-tree, Task 10, board
// R3End, docs/design/lessons-and-learning-tree.md "The lesson end").
//
// It shows:
// * each item of the lesson with its stage icon and the gains the run earned for it
//   ([whatGrewOf]), the fold's own steps as the answer sheet showed them;
// * the lesson pill's new fill, the pill's Learning ticks over its need (D5), and, when the
//   caller has the pill from before the run, the ticks the run grew;
// * the skill and goal block (plan 2026-12-30-lesson-end-and-fixes, Task 4.1, #675, the
//   design doc's "The skill and goal block"): one line per kind of stage move
//   ([stageMovesOf]), the lesson's skill with its "N of M grown" and the skill's goal
//   ([lessonSkillGrowthOf]). A lesson in no skill shows the move lines only;
// * a note that daily practice continues from tomorrow;
// * Do it again, with its note that a repeat grows nothing (PIN-3);
// * See your Little tree.
//
// The widget reads no store: the caller hands it the finished run ([LessonRun], from
// `LessonSessionWidget.onFinished`), the pill after it ([lessonPillOf] over the fold's
// states) and the skill's growth. The callers wire Do it again and See your Little tree to
// their routes.

import 'package:flutter/material.dart';

import '/flutter_flow/quiet_room.dart';
import '../../components/pages/quiet_room_grammar/jp_study_kit.dart'
    show qrText;
import '../../components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat;
import '../../components/pages/quiet_room_mastery/mastery_rule.dart'
    show AnswerProgress, MasteryState;
import '../../components/pages/quiet_room_mastery/right_answer.dart'
    show progressGainLabel;
import '../goals/goal_model.dart'
    show SkillStatus, itemsPastLearning, skillNameOf, skillStatus;
import '../goals/goal_source.dart' show GoalSnapshot;
import '../goals/goal_tree_widget.dart'
    show
        GoalTree,
        crownLine,
        goalTreeOf,
        leftLearningIn,
        littleTreeLessonsOf,
        mainGoalOf;
import '../tree/learning_tree.dart';
import '../tree/tree_labels.dart' show kLittleTreeTitle;
import 'lesson_builder.dart' show mergedWordsOf;
import 'lesson_model.dart';
import 'lesson_session_widget.dart' show LessonRun, kLessonEndNotSaved;
import 'lesson_tries.dart' show kRepeatGrowsNothing;

/// The heading of the lesson end.
const String kWhatGrew = 'What grew';

/// The line under the heading of a repeat.
const String kRepeatEndLine = 'This was a repeat, so the tree stays as it was.';

/// The line of an item the run grew nothing for.
const String kNothingGrewHere = 'Nothing grew here this time.';

/// The note that daily practice takes the lesson's items on from tomorrow.
const String kPracticeFromTomorrow =
    'Daily practice picks up these items from tomorrow.';

/// The line under the skill's count after a first run that leaves no lesson item grown
/// (RULE-4, RULE-11).
const String kNotGrownYet =
    'Not grown yet. Right answers on different days grow them, and daily practice brings '
    'them back.';

/// The label of the button that runs the lesson again.
const String kDoItAgain = 'Do it again';

/// The label of the button that opens the main goal's Little tree (plan 2026-12-26, Task 3.1).
/// It names the Little tree ([kLittleTreeTitle], Task 5.1, PIN-20).
const String kSeeYourTree = 'See your $kLittleTreeTitle';

/// The learner's name of [stage]: the one D21 stage name every screen reads (plan
/// 2026-12-16-sheet-upload-and-extraction, Task 11). The item grows as a tree, so the
/// [ItemStage] values keep their stored names and the screen shows the tree words.
String stageName(ItemStage stage) => switch (stage) {
      ItemStage.seed => 'Seed',
      ItemStage.leaves => 'Sapling',
      ItemStage.bud => 'Young tree',
      ItemStage.petals => 'Fruit',
      ItemStage.blossom => 'Full tree',
    };

/// The icon of [stage] (D21): one tree icon per stage, so each item reads at a glance.
IconData stageIcon(ItemStage stage) => switch (stage) {
      ItemStage.seed => Icons.grain,
      ItemStage.leaves => Icons.eco_outlined,
      ItemStage.bud => Icons.nature_outlined,
      ItemStage.petals => Icons.park_outlined,
      ItemStage.blossom => Icons.park,
    };

/// The pill's line: its Learning ticks over its need.
String pillTicksLine(LessonPill pill) => '${pill.ticks} of ${pill.need} ticks';

/// The line of the ticks a run grew on the pill.
String pillGainLine(int grown) =>
    grown == 1 ? '+1 tick this lesson' : '+$grown ticks this lesson';

/// One row of What grew: an item, how far it has grown, and what the run grew for it.
class GrewRow {
  const GrewRow(
      {required this.item, required this.growth, required this.gains});

  final LessonItem item;

  /// The item's growth after the run.
  final ItemGrowth growth;

  /// The steps the run's answers moved, in answer order. Empty for a repeat, and for an item
  /// whose every answer grew nothing.
  final List<AnswerProgress> gains;
}

/// The rows of What grew: one per item of [run]'s lesson, in lesson order, with its growth
/// in [pill] and the gains [run]'s answers earned for it. An item [pill] does not hold shows
/// as a seed with no leaf. Pure.
List<GrewRow> whatGrewOf(LessonRun run, LessonPill pill) {
  final growth = {for (final g in pill.items) g.itemId: g};
  return [
    for (final item in run.lesson.items)
      GrewRow(
        item: item,
        growth: growth[item.id] ??
            ItemGrowth(
                itemId: item.id,
                stage: ItemStage.seed,
                leaves: const [],
                petals: 0),
        gains: [
          for (final a in run.answers)
            if (a.lessonTry.itemId == item.id && a.gain.progress != null)
              a.gain.progress!,
        ],
      ),
  ];
}

/// The pill of [lesson] over the fold's item states [mastery]. [formatsOf] names an item's
/// formats as the item catalog does, and [lessonsDone] holds the lessons whose first run has
/// ended. Pure: the same reading of the tree as [learningTreeOf].
LessonPill lessonPillOf({
  required Lesson lesson,
  required Map<String, MasteryState> mastery,
  required Set<AttemptFormat>? Function(String itemId) formatsOf,
  Set<String> lessonsDone = const {},
}) =>
    LessonPill(
      lesson: lesson,
      items: [
        for (final i in lesson.items)
          itemGrowthOf(i.id, mastery[i.id], formatsOf(i.id) ?? const {}),
      ],
      firstRunDone: lessonsDone.contains(lesson.id),
    );

/// The study record at one moment: a lesson's pill, and the item states it was read from.
typedef LessonReading = ({LessonPill pill, Map<String, MasteryState> mastery});

/// One kind of stage move of a run: how many items went from one stage to another.
class StageMove {
  const StageMove({required this.from, required this.to, required this.count});

  final ItemStage from;
  final ItemStage to;
  final int count;
}

/// The stage moves from the pill [before] a run to the pill [after] it, one entry per kind
/// of move that happened, in stage order (RULE-1). A lesson answer never moves an item down
/// (`masteryAfter`, mastery_rule.dart), so a move down came from elsewhere, such as a sync,
/// and is left out. Pure.
List<StageMove> stageMovesOf(LessonPill before, LessonPill after) {
  final was = {for (final g in before.items) g.itemId: g.stage};
  final counts = <(ItemStage, ItemStage), int>{};
  for (final g in after.items) {
    final from = was[g.itemId];
    if (from == null || g.stage.index <= from.index) continue;
    counts.update((from, g.stage), (n) => n + 1, ifAbsent: () => 1);
  }
  return [
    for (final from in ItemStage.values)
      for (final to in ItemStage.values)
        if (counts[(from, to)] case final n?)
          StageMove(from: from, to: to, count: n),
  ];
}

/// The line of a stage move: "9 Seeds became Saplings", "1 Sapling became a Young tree".
String stageMoveLine(StageMove m) {
  final from = stageName(m.from);
  final to = stageName(m.to);
  return m.count == 1
      ? '1 $from became a $to'
      : '${m.count} ${from}s became ${to}s';
}

/// The growth of the skill a lesson sits in, and of the skill's goal.
class LessonSkillGrowth {
  const LessonSkillGrowth({
    required this.skill,
    required this.before,
    required this.after,
    required this.total,
    required this.madeReady,
    required this.goalTree,
  });

  /// The skill's name: a small goal's can-do with its closing period trimmed, or a sheet
  /// skill's title.
  final String skill;

  /// The skill's grown items before the run and after it, out of [total]. [before] is
  /// [after] when the states before the run were not read.
  final int before;
  final int after;
  final int total;

  /// Whether the run made the skill ready for the learner's "I did it".
  final bool madeReady;

  /// The skill's goal as a tree, after the run.
  final GoalTree goalTree;
}

/// The growth of the skill [lesson] sits in, or null when it sits in none (RULE-2, RULE-3,
/// RULE-7). [before] and [after] are the item states around the run, and [before] is null
/// when they were not read. [sheets] are the account's lessons, and [sheetGoals] the goal
/// links of its own sheets (`goalLinksBySheet`).
///
/// The Little tree places the lesson ([littleTreeLessonsOf]), so the block names no skill
/// that no Little tree shows. A sheet skill can sit on the trees of two goals: the main goal
/// wins, then goal order. Its items are the items of its lessons. Each count reads a
/// merged-away word through its partner ([leftLearningIn], PIN-2). Pure.
LessonSkillGrowth? lessonSkillGrowthOf({
  required Lesson lesson,
  required GoalSnapshot goals,
  required Iterable<LessonSheet> sheets,
  required Map<String, MasteryState>? before,
  required Map<String, MasteryState> after,
  Map<String, Set<String>> sheetGoals = const {},
}) {
  final merged = mergedWordsOf(sheets);
  final leftWas = leftLearningIn(before ?? after, merged);
  final main = mainGoalOf(goals.bigGoals);
  bool holdsLesson(Iterable<LessonPill> pills) =>
      pills.any((p) => p.lesson.id == lesson.id);

  for (final goal in [
    if (main != null) main,
    for (final g in goals.bigGoals)
      if (g.id != main?.id) g
  ]) {
    final placed = littleTreeLessonsOf(
      goal: goal,
      smallGoals: goals.smallGoals,
      sheets: sheets,
      mastery: after,
      formatsOf: (_) => const {},
      sheetGoals: sheetGoals,
    );
    final tree = goalTreeOf(goal, goals.smallGoals, after, mergedWords: merged);
    for (final b in tree.branches) {
      if (!holdsLesson(placed.bySkill[b.skill.id] ?? const [])) continue;
      return LessonSkillGrowth(
        skill: skillNameOf(b.skill.canDo),
        before: itemsPastLearning(b.skill, leftLearning: leftWas),
        after: b.past,
        total: b.total,
        madeReady: b.status == SkillStatus.ready &&
            skillStatus(b.skill, goals.smallGoals, leftLearning: leftWas) !=
                SkillStatus.ready,
        goalTree: tree,
      );
    }
    for (final s in placed.sheetSkills) {
      final pills = [for (final g in s.groups.values) ...g];
      if (!s.available || !holdsLesson(pills)) continue;
      final ids = {
        for (final p in pills)
          for (final i in p.lesson.items) i.id
      };
      return LessonSkillGrowth(
        skill: s.skill.title,
        before: ids.where(leftWas).length,
        after: ids.where(leftLearningIn(after, merged)).length,
        total: ids.length,
        // A sheet skill takes no "I did it", so it is never ready.
        madeReady: false,
        goalTree: tree,
      );
    }
  }
  return null;
}

/// The skill's line: "Weather talk: 18 → 20 of 32 grown". The count shows once, with no
/// arrow, when it did not grow and on a [repeat] (RULE-4, RULE-5).
String skillGrowthLine(LessonSkillGrowth g, {bool repeat = false}) {
  final was = !repeat && g.after > g.before ? '${g.before} → ' : '';
  return '${g.skill}: $was${g.after} of ${g.total} grown';
}

/// The line of a skill the run made ready: "Ready: I can name pets. Tell the app when you can
/// do it." (RULE-3, RULE-15). It opens as the Today card's `readyLine` does (tonight_card.dart).
/// That file imports this one, so the form is written here and lesson_end_test.dart compares
/// the two. A skill name that ends in its own closing mark takes no period.
String skillReadyLine(LessonSkillGrowth g) {
  final end = _closingMark.hasMatch(g.skill) ? '' : '.';
  return 'Ready: ${g.skill}$end Tell the app when you can do it.';
}

/// A closing mark that `skillNameOf` leaves on a skill name.
final RegExp _closingMark = RegExp(r'[!?。！？]$');

/// The goal's line: "Talk with my neighbors: 1 of 2 skills done" (RULE-3).
String goalGrowthLine(LessonSkillGrowth g) =>
    '${skillNameOf(g.goalTree.goal.endState)}: ${crownLine(g.goalTree)}';

/// The lesson end: What grew after [run].
class LessonEndWidget extends StatelessWidget {
  const LessonEndWidget({
    super.key,
    required this.run,
    required this.pill,
    required this.onAgain,
    required this.onSeeTree,
    this.pillBefore,
    this.growth,
  });

  /// The finished run.
  final LessonRun run;

  /// The lesson's pill after the run: its new fill.
  final LessonPill pill;

  /// The lesson's pill before the run; null shows no grown-ticks line and no stage move.
  final LessonPill? pillBefore;

  /// The growth of the lesson's skill and its goal; null shows neither.
  final LessonSkillGrowth? growth;

  /// Runs the lesson again, as a repeat once its first run has ended.
  final VoidCallback onAgain;

  /// Opens the main goal's Little tree.
  final VoidCallback onSeeTree;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final rows = whatGrewOf(run, pill);
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            key: const ValueKey('lesson-end'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(kWhatGrew,
                    style: qrText(t,
                        size: 22, weight: FontWeight.w600, color: t.inkStrong)),
                if (run.repeat) ...[
                  const SizedBox(height: 4),
                  Text(kRepeatEndLine,
                      key: const ValueKey('lesson-repeat-line'),
                      style: qrText(t, size: 14, color: t.inkMuted)),
                ],
                if (!run.repeat && !run.doneSaved) ...[
                  const SizedBox(height: 4),
                  Text(kLessonEndNotSaved,
                      key: const ValueKey('lesson-end-not-saved'),
                      style: qrText(t, size: 14, color: t.clay600)),
                ],
                const SizedBox(height: 14),
                _pill(t),
                const SizedBox(height: 14),
                ..._skillAndGoal(t),
                for (final r in rows) _row(t, r),
                const SizedBox(height: 8),
                Text(kPracticeFromTomorrow,
                    key: const ValueKey('practice-from-tomorrow'),
                    style: qrText(t, size: 14, color: t.inkMuted)),
                const SizedBox(height: 16),
                FilledButton(
                  key: const ValueKey('lesson-see-tree'),
                  onPressed: onSeeTree,
                  child: const Text(kSeeYourTree),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const ValueKey('lesson-again'),
                  onPressed: onAgain,
                  child: const Text(kDoItAgain),
                ),
                const SizedBox(height: 4),
                Text(kRepeatGrowsNothing,
                    key: const ValueKey('lesson-again-note'),
                    textAlign: TextAlign.center,
                    style: qrText(t, size: 13, color: t.inkMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(QuietRoomTokens t) {
    final grown = pillBefore == null ? null : pill.ticks - pillBefore!.ticks;
    return Container(
      key: const ValueKey('lesson-pill'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surfaceTinted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Lesson ${run.lesson.number}',
              style: qrText(t, size: 15, weight: FontWeight.w600)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              key: const ValueKey('lesson-pill-fill'),
              value: pill.fill,
              minHeight: 10,
              backgroundColor: t.surface,
              color: t.sage500,
            ),
          ),
          const SizedBox(height: 6),
          // A Wrap, so a narrow phone puts the gain on its own line.
          Wrap(spacing: 12, runSpacing: 2, children: [
            Text(pillTicksLine(pill),
                style: qrText(t, size: 13, color: t.inkMuted)),
            if (grown != null && grown > 0)
              Text(pillGainLine(grown),
                  key: const ValueKey('lesson-pill-gain'),
                  style: qrText(t,
                      size: 13, weight: FontWeight.w600, color: t.sage700)),
          ]),
        ],
      ),
    );
  }

  /// The skill and goal block. A repeat changes nothing, so it shows each count once and no
  /// move, ready or [kNotGrownYet] line (RULE-5, RULE-11).
  List<Widget> _skillAndGoal(QuietRoomTokens t) {
    final was = pillBefore;
    final g = growth;
    final moves = run.repeat || was == null
        ? const <StageMove>[]
        : stageMovesOf(was, pill);
    if (moves.isEmpty && g == null) return const [];
    final plain = qrText(t, size: 14, color: t.inkMuted);
    return [
      for (final (i, m) in moves.indexed)
        Text(stageMoveLine(m),
            key: ValueKey('lesson-stage-move $i'),
            style: qrText(t, size: 15, color: t.inkStrong)),
      if (g != null) ...[
        if (moves.isNotEmpty) const SizedBox(height: 8),
        Text(skillGrowthLine(g, repeat: run.repeat),
            key: const ValueKey('lesson-skill-line'),
            style: qrText(t,
                size: 15, weight: FontWeight.w600, color: t.inkStrong)),
        if (!run.repeat && !pill.items.any((i) => i.pastLearning))
          Text(kNotGrownYet,
              key: const ValueKey('lesson-not-grown-yet'), style: plain),
        if (!run.repeat && g.madeReady)
          Text(skillReadyLine(g),
              key: const ValueKey('lesson-skill-ready'),
              style: qrText(t, size: 14, color: t.sage700)),
        const SizedBox(height: 4),
        Text(goalGrowthLine(g),
            key: const ValueKey('lesson-goal-line'), style: plain),
      ],
      const SizedBox(height: 14),
    ];
  }

  Widget _row(QuietRoomTokens t, GrewRow r) {
    final stage = r.growth.stage;
    return Padding(
      key: ValueKey('grew-item ${r.item.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: stageName(stage),
            child: Icon(stageIcon(stage),
                key: ValueKey('stage-icon ${r.item.id} ${stage.name}'),
                size: 26,
                color: stage == ItemStage.seed ? t.inkSubtle : t.sage600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A same-kana word carries its meaning in its label (D18), so its meaning
                // line would say it twice.
                Text(r.item.listLabel,
                    style: qrText(t,
                        size: 17, weight: FontWeight.w600, color: t.inkStrong)),
                if (r.item.en.isNotEmpty && !r.item.sameKana)
                  Text(r.item.en,
                      style: qrText(t, size: 13, color: t.inkMuted)),
                const SizedBox(height: 2),
                if (r.gains.isEmpty)
                  Text(run.repeat ? stageName(stage) : kNothingGrewHere,
                      key: ValueKey('item-no-gain ${r.item.id}'),
                      style: qrText(t, size: 13, color: t.inkMuted))
                else
                  for (final (i, g) in r.gains.indexed)
                    Text(progressGainLabel(g),
                        key: ValueKey('item-gain ${r.item.id} $i'),
                        style: qrText(t, size: 13, color: t.sage700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
