// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// One item's tree, drawn from board LTItem as redrawn under D21 (plan
// 2026-12-16-sheet-upload-and-extraction, Task 11, #494; first drawn by plan
// 2026-12-16-lessons-and-learning-tree, Task 11, D6). The item page (item_detail_widget.dart)
// shows it.
//
// The tree grows upward, so its rows run from the top down:
// * Full tree: Mastered, at the top;
// * Fruit: Check 3, Check 2 and Check 1, each with its window from [kCheckWindows], a filled
//   mark per check passed and a dashed one per check still to come. A Mastered item whose
//   checks a miss reset draws the checks it holds, the count its band shows ([checksPassedOf]);
// * Young tree: Left Learning;
// * Sapling: one pill per format the item has, with its tick dots, in [kBoardFormatOrder],
//   then a dashed pill per format it lacks;
// * Seed: the lesson that brought the item and the day it was met, when the caller knows them.
// Each stage the item has reached draws its icon filled. Its own stage carries the "now" mark.
// Every stage reads its name and icon from [stageName] and [stageIcon] (lesson_end_widget.dart),
// the one D21 source, so the item page, its chip and the lesson end name a stage one way.
//
// [StageChip] names an item's stage with that icon and name, and [statusBandLine] gives the
// band beside it: "Learning, 7 of 10 ticks". The band and the chip read the same [ItemGrowth]
// as the tree, so the three never name two stages (#487).
//
// It only draws. Every stage, leaf and check comes from the tree model (learning_tree.dart),
// which reads the fold, and the windows come from the mastery rule, so the widget holds no rule
// of its own.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState, kCheckWindows, kChecksToMaster;
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show checksLabel, kFormatNames, kLearningLabel, kMasteredLabel;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/lessons/lesson_end_widget.dart' show stageIcon, stageName;
import '/quiet_room/progress_marks.dart'
    show FormatTickDots, MarkDot, MarkKind, inBoardOrder, kBoardFormatOrder;
import 'learning_tree.dart';
import 'tree_panel_widget.dart' show kNowMark;

/// The heading over the item's tree on the item page.
const String kItemTreeHeading = 'Its tree';

/// The band of an item not met yet.
const String kSeedNotMetLine = 'Not met yet';

/// The band word of an item that left Learning and waits for its first check.
const String kLeftLearningLabel = 'Left Learning';

/// The band word of an item with at least one check passed.
const String kInChecksLabel = 'In checks';

/// The Fruit row's line for an item that holds every surprise check.
const String kPassedEveryCheckLine = 'Passed every surprise check';

/// The surprise checks an item grown to [g] holds as passed, the one count the band, the Fruit
/// row's line and its check marks all read (#487). [ItemGrowth.petals] is full for every
/// Mastered item, so [state] gives the count of a Mastered item whose checks a miss reset
/// ([MasteryState.waitsForCheck]). A null [state] reads [ItemGrowth.petals].
int checksPassedOf(ItemGrowth g, {MasteryState? state}) =>
    g.stage == ItemStage.blossom && state != null && state.waitsForCheck
        ? state.checks.clamp(0, kChecksToMaster)
        : g.petals;

/// What each stage says on the item's tree, given how far the item has grown. [state] adds the
/// checks a Mastered item waits for after a miss ([checksPassedOf]).
String itemTreeStageLine(ItemGrowth g, ItemStage stage, {MasteryState? state}) {
  final passed = checksPassedOf(g, state: state);
  return switch (stage) {
    ItemStage.seed => g.stage == ItemStage.seed
        ? kSeedNotMetLine
        : 'Met in a lesson or practice',
    ItemStage.leaves => '${g.ticks} of ${g.need} ticks',
    ItemStage.bud => '$kLeftLearningLabel, waits for a surprise check',
    // A count shows only while checks are still to come: an item that holds every check has
    // no count to show.
    ItemStage.petals => switch (g.stage) {
        ItemStage.petals => '$passed of $kChecksToMaster surprise checks',
        ItemStage.blossom => passed < kChecksToMaster
            ? '$passed of $kChecksToMaster surprise checks'
            : kPassedEveryCheckLine,
        _ => 'One fruit per surprise check',
      },
    // "For good" only while the item holds every check, as the page's rule line: a Mastered
    // item that a miss sent back to its checks reads Mastered alone. A row not reached yet
    // keeps the full line, since it names what the stage means.
    ItemStage.blossom =>
      g.stage == ItemStage.blossom && passed < kChecksToMaster
          ? kMasteredLabel
          : '$kMasteredLabel, known for good',
  };
}

/// The seed's line: the lesson that brought the item and the day it was met ("Met in 第7課,
/// Dec 16"). An item not met yet names its lesson only. A null [lesson] or [metOn] leaves that
/// part out.
String itemSeedLine(
    {required ItemGrowth growth, String? lesson, DateTime? metOn}) {
  if (growth.stage == ItemStage.seed) {
    return lesson == null ? kSeedNotMetLine : '$kSeedNotMetLine, from $lesson';
  }
  final where =
      lesson == null ? 'Met in a lesson or practice' : 'Met in $lesson';
  return metOn == null ? where : '$where, ${DateFormat('MMM d').format(metOn)}';
}

/// The window line of check [index] (0 is Check 1): its days after the step before it, from
/// [kCheckWindows]. [afterMiss] marks a Mastered item whose checks a miss reset: its checks
/// count again from the miss (mastery_rule.dart), so Check 1 reads "after the miss".
String checkWindowLine(int index, {bool afterMiss = false}) {
  final w = kCheckWindows[index];
  final after =
      index == 0 ? (afterMiss ? 'the miss' : 'Learning ends') : 'check $index';
  return '${w.min} to ${w.max} days after $after';
}

/// The status band of an item grown to [g]: its state and its count, "Learning, 7 of 10
/// ticks". [state] adds the checks a Mastered item waits for after a miss ([checksPassedOf]).
String statusBandLine(ItemGrowth g, {MasteryState? state}) {
  final passed = checksPassedOf(g, state: state);
  return switch (g.stage) {
    ItemStage.seed => kSeedNotMetLine,
    ItemStage.leaves => '$kLearningLabel, ${g.ticks} of ${g.need} ticks',
    ItemStage.bud => '$kLeftLearningLabel, ${checksLabel(0)}',
    ItemStage.petals => '$kInChecksLabel, ${checksLabel(passed)}',
    ItemStage.blossom => passed < kChecksToMaster
        ? '$kMasteredLabel, ${checksLabel(passed)}'
        : kMasteredLabel,
  };
}

/// A chip that names [stage] with its D21 icon and name. Its semantics label is
/// "Stage: <name>".
class StageChip extends StatelessWidget {
  const StageChip({super.key, required this.stage});

  final ItemStage stage;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final seed = stage == ItemStage.seed;
    return Semantics(
      container: true,
      label: 'Stage: ${stageName(stage)}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: seed ? t.canvasSunken : t.sage100,
              borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(stageIcon(stage),
                size: 16, color: seed ? t.inkMuted : t.sage700),
            const SizedBox(width: 4),
            Text(stageName(stage),
                style: qrText(t,
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: seed ? t.inkMuted : t.sage700)),
          ]),
        ),
      ),
    );
  }
}

/// The tree of one item: Mastered at the top, its checks, Left Learning, its format pills and
/// its seed, its own stage marked.
class ItemTreeWidget extends StatelessWidget {
  const ItemTreeWidget(
      {super.key,
      required this.growth,
      this.state,
      this.lesson,
      this.metOn,
      this.pillsTrailing});

  final ItemGrowth growth;

  /// The item's mastery state, the one [statusBandLine] reads, so the Fruit row draws the
  /// checks a Mastered item waits for after a miss ([checksPassedOf]). Null draws
  /// [ItemGrowth.petals].
  final MasteryState? state;

  /// The name of the lesson that brought the item, for the seed's line; null names none.
  final String? lesson;

  /// The day the item was first met, for the seed's line; null names none.
  final DateTime? metOn;

  /// Drawn beside the format pills, on their row: the item page's "i" that says what the
  /// dots mean. Null draws nothing.
  final Widget? pillsTrailing;

  @override
  Widget build(BuildContext context) => Column(
        key: const ValueKey('item-tree'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in ItemStage.values.reversed)
            _StageRow(growth, s,
                state: state,
                lesson: lesson,
                metOn: metOn,
                pillsTrailing: pillsTrailing),
        ],
      );
}

class _StageRow extends StatelessWidget {
  const _StageRow(this.growth, this.stage,
      {this.state, this.lesson, this.metOn, this.pillsTrailing});

  final ItemGrowth growth;
  final ItemStage stage;
  final MasteryState? state;
  final String? lesson;
  final DateTime? metOn;
  final Widget? pillsTrailing;

  String get _line => stage == ItemStage.seed
      ? itemSeedLine(growth: growth, lesson: lesson, metOn: metOn)
      : itemTreeStageLine(growth, stage, state: state);

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final reached = stage.index <= growth.stage.index;
    final now = stage == growth.stage;
    final name = stageName(stage);
    return Container(
      key: ValueKey('item-tree-stage ${stage.name}'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: now ? t.sage100 : null,
        border: Border.all(color: now ? t.sage600 : t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A node of its own, so the stage's label never merges with the pills or the "i".
          Semantics(
            container: true,
            label: '$name: $_line${now ? ', $kNowMark' : ''}',
            child: ExcludeSemantics(child: _head(t, name, reached, now)),
          ),
          if (stage == ItemStage.petals)
            for (var i = kCheckWindows.length - 1; i >= 0; i--)
              _CheckRow(
                  index: i,
                  passed: i < checksPassedOf(growth, state: state),
                  afterMiss: growth.stage == ItemStage.blossom &&
                      state != null &&
                      state!.waitsForCheck),
          if (stage == ItemStage.leaves && growth.leaves.isNotEmpty) ...[
            const SizedBox(height: 6),
            if (pillsTrailing == null)
              _pills(t)
            else
              Row(children: [
                Flexible(child: _pills(t)),
                const SizedBox(width: 4),
                Semantics(container: true, child: pillsTrailing!),
              ]),
          ],
        ],
      ),
    );
  }

  Widget _head(QuietRoomTokens t, String name, bool reached, bool now) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(stageIcon(stage),
              key: ValueKey(reached
                  ? 'item-tree-reached ${stage.name}'
                  : 'item-tree-ahead ${stage.name}'),
              size: 20,
              color: reached ? t.sage600 : t.inkSubtle),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: qrText(t,
                        size: 14,
                        weight: FontWeight.w600,
                        color: reached ? t.inkStrong : t.inkMuted)),
                Text(_line, style: qrText(t, size: 12.5, color: t.inkMuted)),
              ],
            ),
          ),
          if (now)
            Container(
              key: const ValueKey('item-tree-now'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: t.sage600,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(kNowMark,
                  style: qrText(t,
                      size: 11, weight: FontWeight.w600, color: t.surface)),
            ),
        ],
      );

  /// One pill per format the item has, with its tick dots, in [kBoardFormatOrder]. A format
  /// the item lacks draws a dashed pill after them.
  Widget _pills(QuietRoomTokens t) {
    final byFormat = {for (final l in growth.leaves) l.format: l};
    final lacks = [
      for (final f in kBoardFormatOrder)
        if (!byFormat.containsKey(f)) f
    ];
    return Wrap(
        key: const ValueKey('item-tree-pills'),
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final f in inBoardOrder(byFormat.keys))
            Container(
              key: ValueKey('item-tree-leaf ${f.name}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: byFormat[f]!.full ? t.sage100 : t.surface,
                border:
                    Border.all(color: byFormat[f]!.full ? t.sage300 : t.border),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ExcludeSemantics(
                  child: Text(kFormatNames[f]!,
                      style: qrText(t,
                          size: 12,
                          weight: FontWeight.w600,
                          color: t.inkMuted)),
                ),
                const SizedBox(width: 6),
                FormatTickDots(
                    format: f, ticks: byFormat[f]!.have, showLetter: false),
              ]),
            ),
          for (final f in lacks)
            Container(
              key: ValueKey('item-tree-lacks ${f.name}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                border: Border.all(color: t.border),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ExcludeSemantics(
                  child: Text(kFormatNames[f]!,
                      style: qrText(t, size: 12, color: t.inkSubtle)),
                ),
                const SizedBox(width: 6),
                FormatTickDots(
                    format: f, ticks: 0, lacks: true, showLetter: false),
              ]),
            ),
        ]);
  }
}

/// One check of the Fruit row: its mark, "Check N" and its window.
class _CheckRow extends StatelessWidget {
  const _CheckRow(
      {required this.index, required this.passed, this.afterMiss = false});

  /// 0 is Check 1.
  final int index;
  final bool passed;

  /// Whether the checks count from a miss after Mastered ([checkWindowLine]).
  final bool afterMiss;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final n = index + 1;
    final window = checkWindowLine(index, afterMiss: afterMiss);
    return Semantics(
      container: true,
      label: 'Check $n: ${passed ? 'passed' : 'to come'}, $window',
      child: ExcludeSemantics(
        child: Padding(
          key: ValueKey('item-tree-check $n'),
          padding: const EdgeInsets.only(left: 28, top: 6),
          child: Row(children: [
            KeyedSubtree(
              key: ValueKey(passed
                  ? 'item-tree-check-passed $n'
                  : 'item-tree-check-ahead $n'),
              child: passed
                  ? MarkDot(
                      kind: MarkKind.filled,
                      color: t.heroFill,
                      size: 22,
                      child: Icon(Icons.check, size: 14, color: t.heroInk))
                  : MarkDot(
                      kind: MarkKind.dashed, color: t.borderControl, size: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Check $n',
                      style: qrText(t,
                          size: 13,
                          weight: FontWeight.w600,
                          color: passed ? t.inkStrong : t.inkMuted)),
                  Text(window, style: qrText(t, size: 12, color: t.inkMuted)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
