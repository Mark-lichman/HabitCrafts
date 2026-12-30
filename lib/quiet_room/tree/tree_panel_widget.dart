// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The live tree panel (plan 2026-12-16-lessons-and-learning-tree, Task 9, D6, D12, PIN-12),
// drawn from the Play board (docs/design/lessons-and-learning-tree.md, "The layout").
//
// The panel shows, top to bottom:
// * the sheet's lesson pill in a lesson session, filled by its items' Learning ticks (D5,
//   [LessonPill]); daily practice spans many lessons, so its panel shows none. The pill reads
//   one label with no bare percent (plan 2026-12-16-sheet-upload-and-extraction, Task 13,
//   #490);
// * the newest gains, newest first;
// * the items of the session, each with its stage track and its D21 stage name and icon
//   (`stageName` and `stageIcon` in lesson_end_widget.dart: Seed, Sapling, Young tree, Fruit,
//   Full tree), and its leaves, one per format, as tick dots in the one board order
//   (`kBoardFormatOrder` in progress_marks.dart, #489);
// * a "now" mark on the item and the leaf of the try on screen.
//
// A plan can hold dozens of items (operator ruling (a), 2026-12-17). So the newest gains sit
// above the item list and stay put, and in a bounded height the list scrolls on its own and
// brings the "now" row into view on each try. On a short screen the header scrolls on its own
// past [kTreePanelHeaderShare] of the height, so the list keeps the rest.
//
// It only draws. [TreePanelController] holds what it draws, and [LiveTreePanel] (below)
// rebuilds the panel when the controller changes, so the panel updates after each
// answer. The session layout (session_layout.dart) only places it. Every stage and leaf
// comes from the tree model (learning_tree.dart), which reads the fold. The panel holds
// no rule of its own.

import 'dart:async' show unawaited;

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
import '/quiet_room/progress_marks.dart' show FormatTickDots, kBoardFormatOrder;
import '../lessons/lesson_end_widget.dart' show stageIcon, stageName;
import '../lessons/lesson_model.dart' show Lesson;
import 'learning_tree.dart';
import 'tree_labels.dart' show kLittleTreeTitle;

/// The panel's heading: the Little tree.
const String kTreePanelTitle = kLittleTreeTitle;

/// The heading over the newest gains.
const String kNewestGains = 'Newest gains';

/// The line under [kNewestGains] before any answer grew the tree.
const String kNoGainsYet = 'Each answer that grows the tree shows here.';

/// The text of the "now" mark on the try's item.
const String kNowMark = 'now';

/// The gains the panel keeps, newest first.
const int kTreePanelGains = 3;

/// The most of a bounded panel's height its header takes, so the item list keeps the rest.
const double kTreePanelHeaderShare = 0.5;

/// [leaves] in the one board order ([kBoardFormatOrder], #489).
List<TreeLeaf> leavesInBoardOrder(Iterable<TreeLeaf> leaves) {
  final byFormat = {for (final l in leaves) l.format: l};
  return [
    for (final f in kBoardFormatOrder)
      if (byFormat[f] case final TreeLeaf l) l
  ];
}

/// The one label a screen reader hears for the panel's pill: "Lesson 1, 27 of 110 ticks",
/// with no bare percent before it (#490).
String panelPillSemanticsLabel(String label, LessonPill pill) =>
    '$label, ${pill.ticks} of ${pill.need} ticks';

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
///
/// In a bounded height, the heading, the pill and the newest gains stay put, and the item
/// list under them scrolls. The header takes at most [kTreePanelHeaderShare] of the
/// height and scrolls on its own past that. On each try and each answer the list scrolls
/// the "now" row into view, so a plan with dozens of items keeps the row and the gains in
/// view. In an unbounded height the panel draws everything at full height and scrolls
/// nothing.
class TreePanelWidget extends StatefulWidget {
  const TreePanelWidget({super.key, required this.data});

  final TreePanelData data;

  @override
  State<TreePanelWidget> createState() => _TreePanelWidgetState();
}

class _TreePanelWidgetState extends State<TreePanelWidget> {
  /// The item list's scroll. It has no client in an unbounded height.
  final ScrollController _items = ScrollController();

  /// The key of the "now" row, so the list can find it.
  final GlobalKey _nowRow = GlobalKey(debugLabel: 'tree-panel now row');

  @override
  void initState() {
    super.initState();
    // A sheet opened late in a session starts with its "now" row in view.
    _revealNowAfterFrame();
  }

  @override
  void didUpdateWidget(TreePanelWidget old) {
    super.didUpdateWidget(old);
    // Each try and each answer gives new data. An answer can change the height of the gains
    // above the list, so the row is brought back into view then too.
    if (!identical(old.data, widget.data)) _revealNowAfterFrame();
  }

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  /// After the next layout, scrolls the item list the least distance that shows the whole
  /// "now" row. It scrolls only the panel's own list, never a page around the panel.
  void _revealNowAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_items.hasClients) return;
      final row = _nowRow.currentContext?.findRenderObject();
      if (row == null || !row.attached) return;
      final position = _items.position;
      // Each policy moves the list only if the row lies past that edge.
      unawaited(position.ensureVisible(row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd));
      unawaited(position.ensureVisible(row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart));
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final data = widget.data;
    final pill = data.pill;
    final top = <Widget>[
      Text(kTreePanelTitle,
          style:
              qrText(t, size: 18, weight: FontWeight.w600, color: t.inkStrong)),
      if (pill != null) ...[
        const SizedBox(height: QuietRoomMetrics.space12),
        _PillRow(label: data.pillLabel, pill: pill),
      ],
      const SizedBox(height: QuietRoomMetrics.space12),
      Text(kNewestGains,
          style:
              qrText(t, size: 13, weight: FontWeight.w600, color: t.inkMuted)),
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
      const SizedBox(height: QuietRoomMetrics.space12),
    ];
    // A lesson can list one item id twice, so rows key by position, and only the first row
    // with the current id takes the now marker and the one GlobalKey.
    var placed = false;
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, i) in data.items.indexed)
          () {
            final now = !placed && i.itemId == data.nowItemId;
            if (now) placed = true;
            return KeyedSubtree(
              key: now ? _nowRow : ValueKey('tree-row $n'),
              child: _ItemRow(
                item: i,
                now: now,
                nowFormat: now ? data.nowFormat : null,
              ),
            );
          }(),
      ],
    );
    const pad = QuietRoomMetrics.space16;
    return Container(
      key: const ValueKey('tree-panel'),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(builder: (context, c) {
        if (!c.maxHeight.isFinite) {
          return Padding(
            padding: const EdgeInsets.all(pad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...top,
                KeyedSubtree(key: const ValueKey('tree-items'), child: rows),
              ],
            ),
          );
        }
        // The header takes at most [kTreePanelHeaderShare] of the height and scrolls on its
        // own past that, so a short sheet or a large text scale keeps room for the list and
        // never overflows.
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              key: const ValueKey('tree-header'),
              constraints: BoxConstraints(
                  maxHeight: c.maxHeight * kTreePanelHeaderShare),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(pad, pad, pad, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: top,
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('tree-items'),
                controller: _items,
                padding: const EdgeInsets.fromLTRB(pad, 0, pad, pad),
                child: rows,
              ),
            ),
          ],
        );
      }),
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
    // One label, read once: the fill's own percent value would come before it (#490).
    return Semantics(
      container: true,
      label: panelPillSemanticsLabel(label, pill),
      excludeSemantics: true,
      child: Container(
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
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                key: const ValueKey('tree-panel-pill-fill'),
                value: fill,
                minHeight: 6,
                color: t.sage600,
                backgroundColor: t.surface,
              ),
            ),
          ],
        ),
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
            Icon(stageIcon(g.stage),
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
              for (final l in leavesInBoardOrder(g.leaves))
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

/// The five stages in a row, the item's own one marked, with its D21 stage name and, at
/// Fruit, its checks passed.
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
      label: 'Stage: ${stageName(stage)}',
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
                    ? '${stageName(stage)} · ${checksLabel(petals)}'
                    : stageName(stage),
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
