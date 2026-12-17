// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The live tree panel (plan 2026-12-16-lessons-and-learning-tree, Task 9, D6, D12, PIN-12),
// drawn from the Play board (docs/design/lessons-and-learning-tree.md, "The layout").
//
// The panel shows:
// * the sheet's lesson pill in a lesson session, filled by its items' Learning ticks (D5,
//   [LessonPill]); daily practice spans many lessons, so its panel shows none;
// * the items of the session, each with its stage track (seed, leaves, bud, petals,
//   blossom) and its leaves, one per format, as tick dots;
// * a "now" mark on the item and the leaf of the try on screen;
// * the newest gains, newest first.
//
// It only draws. [TreePanelController] holds what it draws, and [LiveTreePanel] (below)
// rebuilds the panel when the controller changes, so the panel updates after each
// answer. The session layout (session_layout.dart) only places it. Every stage and leaf
// comes from the tree model (learning_tree.dart), which reads the fold. The panel holds
// no rule of its own.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/attempt.dart' show AttemptFormat;
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show AnswerProgress;
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show checksLabel;
import '/components/pages/quiet_room_mastery/right_answer.dart'
    show progressGainLabel;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/progress_marks.dart' show FormatTickDots;
import '../lessons/lesson_model.dart' show Lesson;
import 'learning_tree.dart';

/// The panel's heading.
const String kTreePanelTitle = 'Your tree';

/// The heading over the newest gains.
const String kNewestGains = 'Newest gains';

/// The line under [kNewestGains] before any answer grew the tree.
const String kNoGainsYet = 'Each answer that grows the tree shows here.';

/// The text of the "now" mark on the try's item.
const String kNowMark = 'now';

/// The gains the panel keeps, newest first.
const int kTreePanelGains = 3;

/// The learner-facing name of each stage (D6, GLOSSARY.md).
const Map<ItemStage, String> kStageNames = {
  ItemStage.seed: 'Seed',
  ItemStage.leaves: 'Leaves',
  ItemStage.bud: 'Bud',
  ItemStage.petals: 'Petals',
  ItemStage.blossom: 'Blossom',
};

/// The icon of each stage.
const Map<ItemStage, IconData> kStageIcons = {
  ItemStage.seed: Icons.grain,
  ItemStage.leaves: Icons.eco_outlined,
  ItemStage.bud: Icons.spa_outlined,
  ItemStage.petals: Icons.local_florist_outlined,
  ItemStage.blossom: Icons.local_florist,
};

/// The label of [lesson]'s pill: the sheet's title, when known, and the lesson's number.
String lessonPillLabel(Lesson lesson, {String? sheetTitle}) =>
    sheetTitle == null || sheetTitle.isEmpty
        ? 'Lesson ${lesson.number}'
        : '$sheetTitle · Lesson ${lesson.number}';

/// One item of the session on the panel: its label and its growth.
class TreePanelItem {
  const TreePanelItem({required this.label, required this.growth});

  final String label;
  final ItemGrowth growth;

  String get itemId => growth.itemId;
}

/// One gain on the panel: the item that grew and what the answer moved.
class TreePanelGain {
  const TreePanelGain({required this.label, required this.progress});

  /// The item's label.
  final String label;
  final AnswerProgress progress;

  /// "ねこ · +1 toward Learning · Pick".
  String get line => '$label · ${progressGainLabel(progress)}';
}

/// What the panel draws.
class TreePanelData {
  const TreePanelData({
    this.lesson,
    this.pillLabel = '',
    this.firstRunDone = false,
    this.items = const [],
    this.nowItemId,
    this.nowFormat,
    this.gains = const [],
  });

  /// The lesson of a lesson session; null for daily practice, which has no one lesson.
  final Lesson? lesson;

  /// The label of the lesson's pill ([lessonPillLabel]).
  final String pillLabel;

  /// Whether the lesson's first run has ended (PIN-4).
  final bool firstRunDone;

  /// The session's items, in session order.
  final List<TreePanelItem> items;

  /// The item of the latest try shown; it stays marked until the next try.
  final String? nowItemId;

  /// The format of the try on screen; null for a try with no answer, or one not known yet.
  final AttemptFormat? nowFormat;

  /// The newest gains, newest first, at most [kTreePanelGains].
  final List<TreePanelGain> gains;

  /// The lesson's pill over the items' growth now, or null with no lesson. An item of the
  /// lesson missing from [items] counts as a seed with no leaf.
  LessonPill? get pill {
    final l = lesson;
    if (l == null) return null;
    final byId = {for (final i in items) i.itemId: i.growth};
    return LessonPill(
      lesson: l,
      items: [
        for (final i in l.items)
          byId[i.id] ?? itemGrowthOf(i.id, null, const {}),
      ],
      firstRunDone: firstRunDone,
    );
  }

  TreePanelData copyWith({
    bool? firstRunDone,
    List<TreePanelItem>? items,
    String? nowItemId,
    AttemptFormat? nowFormat,
    bool clearNowFormat = false,
    List<TreePanelGain>? gains,
  }) =>
      TreePanelData(
        lesson: lesson,
        pillLabel: pillLabel,
        firstRunDone: firstRunDone ?? this.firstRunDone,
        items: items ?? this.items,
        nowItemId: nowItemId ?? this.nowItemId,
        nowFormat: clearNowFormat ? null : (nowFormat ?? this.nowFormat),
        gains: gains ?? this.gains,
      );
}

/// Holds the panel's data. A session calls it on each try and each answer, and the panel
/// rebuilds from it.
class TreePanelController extends ValueNotifier<TreePanelData> {
  TreePanelController(super.value);

  /// Marks [itemId] and its leaf in [format] as the try on screen.
  void setNow(String itemId, AttemptFormat? format) {
    value = value.copyWith(
        nowItemId: itemId, nowFormat: format, clearNowFormat: format == null);
  }

  /// Replaces the growth of each item [growth] names, keeping the order.
  void grow(Map<String, ItemGrowth> growth) {
    if (growth.isEmpty) return;
    value = value.copyWith(items: [
      for (final i in value.items)
        growth.containsKey(i.itemId)
            ? TreePanelItem(label: i.label, growth: growth[i.itemId]!)
            : i,
    ]);
  }

  /// Adds [item] at the end, unless an item of its id is already on the panel.
  void addItem(TreePanelItem item) {
    if (value.items.any((i) => i.itemId == item.itemId)) return;
    value = value.copyWith(items: [...value.items, item]);
  }

  /// Puts [gain] first among the newest gains.
  void addGain(TreePanelGain gain) {
    value = value.copyWith(gains: [
      gain,
      ...value.gains.take(kTreePanelGains - 1),
    ]);
  }

  /// Marks the lesson's first run as ended.
  void markFirstRunDone() {
    if (!value.firstRunDone) value = value.copyWith(firstRunDone: true);
  }
}

/// The live tree panel over [data].
class TreePanelWidget extends StatelessWidget {
  const TreePanelWidget({super.key, required this.data});

  final TreePanelData data;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final pill = data.pill;
    return Container(
      key: const ValueKey('tree-panel'),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(QuietRoomMetrics.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(kTreePanelTitle,
                style: qrText(t,
                    size: 18, weight: FontWeight.w600, color: t.inkStrong)),
            if (pill != null) ...[
              const SizedBox(height: QuietRoomMetrics.space12),
              _PillRow(label: data.pillLabel, pill: pill),
            ],
            const SizedBox(height: QuietRoomMetrics.space12),
            for (final i in data.items)
              _ItemRow(
                item: i,
                now: i.itemId == data.nowItemId,
                nowFormat: i.itemId == data.nowItemId ? data.nowFormat : null,
              ),
            const SizedBox(height: QuietRoomMetrics.space12),
            Text(kNewestGains,
                style: qrText(t,
                    size: 13, weight: FontWeight.w600, color: t.inkMuted)),
            const SizedBox(height: QuietRoomMetrics.space4),
            if (data.gains.isEmpty)
              Text(kNoGainsYet,
                  key: const ValueKey('tree-no-gains'),
                  style: qrText(t, size: 13, color: t.inkMuted))
            else
              for (final (n, g) in data.gains.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(g.line,
                      key: ValueKey('tree-gain $n'),
                      style: qrText(t, size: 13, color: t.sage700)),
                ),
          ],
        ),
      ),
    );
  }
}

/// The lesson's pill: its label and its tick fill.
class _PillRow extends StatelessWidget {
  const _PillRow({required this.label, required this.pill});

  final String label;
  final LessonPill pill;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final fill = pill.fill.clamp(0.0, 1.0);
    return Container(
      key: const ValueKey('tree-panel-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: t.sage100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label,
              style:
                  qrText(t, size: 14, weight: FontWeight.w600, color: t.ink)),
          const SizedBox(height: 6),
          Semantics(
            label: '$label: ${pill.ticks} of ${pill.need} ticks',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                key: const ValueKey('tree-panel-pill-fill'),
                value: fill,
                minHeight: 6,
                color: t.sage600,
                backgroundColor: t.surface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One item: its stage icon and label, the "now" mark, its stage track and its leaves.
class _ItemRow extends StatelessWidget {
  const _ItemRow(
      {required this.item, required this.now, required this.nowFormat});

  final TreePanelItem item;
  final bool now;
  final AttemptFormat? nowFormat;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final g = item.growth;
    final id = item.itemId;
    return Container(
      key: ValueKey('tree-item $id'),
      margin: const EdgeInsets.only(bottom: QuietRoomMetrics.space8),
      padding: const EdgeInsets.all(QuietRoomMetrics.space8),
      decoration: BoxDecoration(
        color: now ? t.amberSurface : null,
        border: Border.all(color: now ? t.amber700 : t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(kStageIcons[g.stage],
                key: ValueKey('tree-stage $id ${g.stage.name}'),
                size: 18,
                color: g.stage == ItemStage.seed ? t.inkSubtle : t.sage600),
            const SizedBox(width: 6),
            Expanded(
              child: Text(item.label,
                  overflow: TextOverflow.ellipsis,
                  style: qrText(t,
                      size: 15, weight: FontWeight.w600, color: t.inkStrong)),
            ),
            if (now)
              Container(
                key: ValueKey('tree-now $id'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: t.amber700,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(kNowMark,
                    style: qrText(t,
                        size: 11, weight: FontWeight.w600, color: t.surface)),
              ),
          ]),
          const SizedBox(height: 4),
          _StageTrack(itemId: id, stage: g.stage, petals: g.petals),
          if (g.leaves.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final l in g.leaves)
                Container(
                  key: ValueKey(nowFormat == l.format
                      ? 'tree-now-leaf $id ${l.format.name}'
                      : 'tree-leaf $id ${l.format.name}'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: nowFormat == l.format
                      ? BoxDecoration(
                          border: Border.all(color: t.amber700, width: 1.5),
                          borderRadius: BorderRadius.circular(8))
                      : null,
                  child: FormatTickDots(format: l.format, ticks: l.have),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// The five stages in a row, the item's own one marked, with its petal count past Learning.
class _StageTrack extends StatelessWidget {
  const _StageTrack(
      {required this.itemId, required this.stage, required this.petals});

  final String itemId;
  final ItemStage stage;
  final int petals;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Semantics(
      label: 'Stage: ${kStageNames[stage]}',
      child: ExcludeSemantics(
        child: Row(children: [
          for (final s in ItemStage.values) ...[
            Container(
              width: 12,
              height: 4,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: s.index <= stage.index ? t.sage600 : t.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
          const SizedBox(width: 6),
          // Flexible, so a large text scale wraps the label and keeps the check count.
          Flexible(
            child: Text(
                stage == ItemStage.petals
                    ? '${kStageNames[stage]} · ${checksLabel(petals)}'
                    : kStageNames[stage]!,
                key: ValueKey('tree-stage-name $itemId'),
                style: qrText(t, size: 12, color: t.inkMuted)),
          ),
        ]),
      ),
    );
  }
}

/// Rebuilds a [TreePanelWidget] each time [panel] changes.
class LiveTreePanel extends StatelessWidget {
  const LiveTreePanel({super.key, required this.panel});

  final ValueListenable<TreePanelData> panel;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TreePanelData>(
        valueListenable: panel,
        builder: (context, data, _) => TreePanelWidget(data: data),
      );
}
