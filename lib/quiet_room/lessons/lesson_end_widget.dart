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
// * a note that daily practice continues from tomorrow;
// * Do it again, with its note that a repeat grows nothing (PIN-3);
// * See your Little tree.
//
// The widget reads no store: the caller hands it the finished run ([LessonRun], from
// `LessonSessionWidget.onFinished`) and the pill after it ([lessonPillOf] over the fold's
// states). The callers wire Do it again and See your Little tree to their routes.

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
import '../tree/learning_tree.dart';
import '../tree/tree_labels.dart' show kLittleTreeTitle;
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

/// The lesson end: What grew after [run].
class LessonEndWidget extends StatelessWidget {
  const LessonEndWidget({
    super.key,
    required this.run,
    required this.pill,
    required this.onAgain,
    required this.onSeeTree,
    this.pillBefore,
  });

  /// The finished run.
  final LessonRun run;

  /// The lesson's pill after the run: its new fill.
  final LessonPill pill;

  /// The lesson's pill before the run; null shows no grown-ticks line.
  final LessonPill? pillBefore;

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
