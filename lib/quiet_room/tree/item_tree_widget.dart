// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// One item's tree, from seed to blossom (plan 2026-12-16-lessons-and-learning-tree, Task 11,
// D6). The item page (item_detail_widget.dart) shows it.
//
// The five stages stand in a column, blossom at the top and seed at the bottom, so the item
// grows upward as the tree does. Each stage the item has reached is filled. Its own stage
// carries the "now" mark. The leaves row counts the ticks and shows one leaf per format as
// tick dots ([ItemTreeWidget.leafDots]; the item page leaves them to its path). The petals
// row counts the surprise checks passed while they run.
//
// It only draws. Every stage, leaf and petal comes from the tree model (learning_tree.dart),
// which reads the fold, so the widget holds no rule of its own and names no rule number.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show kChecksToMaster;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/progress_marks.dart' show FormatTickDots;
import 'learning_tree.dart';
import 'tree_panel_widget.dart' show kNowMark, kStageIcons, kStageNames;

/// The heading over the item's tree on the item page.
const String kItemTreeHeading = 'Its tree';

/// What each stage says on the item's tree, given how far the item has grown.
String itemTreeStageLine(ItemGrowth g, ItemStage stage) => switch (stage) {
      ItemStage.seed => g.stage == ItemStage.seed
          ? 'Not met yet'
          : 'Met in a lesson or practice',
      ItemStage.leaves => '${g.ticks} of ${g.need} ticks',
      ItemStage.bud => 'Left Learning, waits for a surprise check',
      // A count shows only while the checks run: a Mastered item has no count to show, as
      // on the item page's path.
      ItemStage.petals => switch (g.stage) {
          ItemStage.petals => '${g.petals} of $kChecksToMaster surprise checks',
          ItemStage.blossom => 'Passed every surprise check',
          _ => 'One petal per surprise check',
        },
      ItemStage.blossom => 'Known for good',
    };

/// The tree of one item: its five stages, blossom at the top, its own stage marked.
class ItemTreeWidget extends StatelessWidget {
  const ItemTreeWidget({super.key, required this.growth, this.leafDots = true});

  final ItemGrowth growth;

  /// Whether the leaves row draws each leaf's tick dots. The item page passes false: its
  /// path already draws the same dots just above, so the row keeps the tick count alone.
  final bool leafDots;

  @override
  Widget build(BuildContext context) => Column(
        key: const ValueKey('item-tree'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in ItemStage.values.reversed)
            _StageRow(growth, s, leafDots: leafDots),
        ],
      );
}

class _StageRow extends StatelessWidget {
  const _StageRow(this.growth, this.stage, {required this.leafDots});

  final ItemGrowth growth;
  final ItemStage stage;
  final bool leafDots;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final reached = stage.index <= growth.stage.index;
    final now = stage == growth.stage;
    final name = kStageNames[stage]!;
    return Semantics(
      label: '$name: ${itemTreeStageLine(growth, stage)}'
          '${now ? ', $kNowMark' : ''}',
      child: ExcludeSemantics(
        child: Container(
          key: ValueKey('item-tree-stage ${stage.name}'),
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: now ? t.sage100 : null,
            border: Border.all(color: now ? t.sage600 : t.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(kStageIcons[stage],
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
                    Text(itemTreeStageLine(growth, stage),
                        style: qrText(t, size: 12.5, color: t.inkMuted)),
                    if (leafDots &&
                        stage == ItemStage.leaves &&
                        growth.leaves.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final l in growth.leaves)
                          FormatTickDots(
                              key: ValueKey('item-tree-leaf ${l.format.name}'),
                              format: l.format,
                              ticks: l.have),
                      ]),
                    ],
                  ],
                ),
              ),
              if (now)
                Container(
                  key: const ValueKey('item-tree-now'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: t.sage600,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(kNowMark,
                      style: qrText(t,
                          size: 11, weight: FontWeight.w600, color: t.surface)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
