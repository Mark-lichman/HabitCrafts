// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The session layout (plan 2026-12-16-lessons-and-learning-tree, Task 9, D12, PIN-12).
//
// * At [kWideLayoutBreakpoint] and wider, the session sits at phone width
//   ([kSessionPhoneWidth]) with the live tree panel (tree_panel_widget.dart) beside it.
// * Below it, a tree button over the session opens the same panel as a sheet. The sheet
//   listens to the same controller, so it updates after each answer too.
// * The session keeps its state when the width crosses the breakpoint.
//
// The width is the space the layout is given. A host that caps its body (QrStudyScaffold's
// reading column) passes `maxWidth: double.infinity`, so a wide screen reaches the layout.
//
// Both sessions use it: daily practice (session_widget.dart) builds its own panel, and
// [LessonSessionScreen] hosts a lesson session with its panel.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_mastery/attempt.dart' show AttemptFormat;
import '/components/pages/quiet_room_mastery/fsrs.dart' show FsrsScheduler;
import '/components/pages/quiet_room_mastery/jp_store.dart';
import '/components/pages/quiet_room_mastery/local_day.dart' show Clock;
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState;
import '/components/pages/quiet_room_mastery/probe_widgets.dart' show SpeakText;
import '/components/pages/quiet_room_mastery/scheduler.dart';
import '/quiet_room/report_caught.dart';
import '../lessons/lesson_model.dart';
import '../lessons/lesson_session_widget.dart';
import 'learning_tree.dart';
import 'tree_labels.dart' show kLittleTreeTitle;
import 'tree_panel_widget.dart';

/// The narrowest width that shows the tree panel beside the session (D12). Below it, the
/// tree button opens the panel as a sheet.
const double kWideLayoutBreakpoint = 1000;

/// The session's width beside the panel: a phone's.
const double kSessionPhoneWidth = 420;

/// The tree panel's width beside the session.
const double kTreePanelWidth = 340;

/// The gap between the session and the panel.
const double kSessionPanelGap = 24;

/// The tree button's label: the Little tree.
const String kTreeButtonLabel = kLittleTreeTitle;

/// Whether a layout [width] px wide shows the panel beside the session.
bool isWideLayout(double width) => width >= kWideLayoutBreakpoint;

/// Opens the panel over [panel] as a sheet. It rebuilds each time [panel] changes.
Future<void> showTreePanelSheet(
        BuildContext context, ValueListenable<TreePanelData> panel) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: LiveTreePanel(panel: panel),
          ),
        ),
      ),
    );

/// A session with its live tree panel: beside it on a wide screen, behind the tree button
/// on a phone.
///
/// The session keeps its state when the layout changes arm (a window resize, a rotation,
/// split screen): [_SessionLayoutState._sessionKey] moves its element to the new parent.
class SessionLayout extends StatefulWidget {
  const SessionLayout({super.key, required this.session, required this.panel});

  final Widget session;
  final ValueListenable<TreePanelData> panel;

  @override
  State<SessionLayout> createState() => _SessionLayoutState();
}

class _SessionLayoutState extends State<SessionLayout> {
  /// Each arm of [build] gives the session a different parent. Without this key, Flutter
  /// unmounts the session on an arm change, so a lesson restarts and a card loses its
  /// typed answer.
  final GlobalKey _sessionKey = GlobalKey(debugLabel: 'session-layout session');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final panel = widget.panel;
          final session = KeyedSubtree(key: _sessionKey, child: widget.session);
          final width = c.maxWidth.isFinite
              ? c.maxWidth
              : MediaQuery.sizeOf(context).width;
          final bounded = c.maxHeight.isFinite;
          if (isWideLayout(width)) {
            return Row(
              key: const ValueKey('session-layout-wide'),
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: bounded
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                SizedBox(
                  key: const ValueKey('session-column'),
                  width: kSessionPhoneWidth,
                  child: session,
                ),
                const SizedBox(width: kSessionPanelGap),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SizedBox(
                    width: kTreePanelWidth,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: LiveTreePanel(panel: panel),
                    ),
                  ),
                ),
              ],
            );
          }
          final button = Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                key: const ValueKey('tree-button'),
                onPressed: () => showTreePanelSheet(context, panel),
                icon: const Icon(Icons.park_outlined, size: 18),
                label: const Text(kTreeButtonLabel),
              ),
            ),
          );
          return Column(
            key: const ValueKey('session-layout-narrow'),
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              button,
              if (bounded) Expanded(child: session) else session,
            ],
          );
        },
      );
}

/// The panel's label of [lesson]'s item [itemId]: its list label, so a same-kana word shows
/// its meaning (D18), or [itemId] for an item the lesson does not hold.
String lessonItemLabel(Lesson lesson, String itemId) =>
    [
      for (final i in lesson.items)
        if (i.id == itemId) i.listLabel
    ].firstOrNull ??
    itemId;

/// The panel data of [lesson] before its states are read: every item a seed, with one empty
/// leaf per format [lookup] names.
TreePanelData lessonPanelData(Lesson lesson,
        {required ItemLookup lookup, String? sheetTitle}) =>
    TreePanelData(
      lesson: lesson,
      pillLabel: lessonPillLabel(lesson, sheetTitle: sheetTitle),
      items: [
        for (final i in lesson.items)
          TreePanelItem(
            label: i.listLabel,
            growth: itemGrowthOf(i.id, null, lookup(i.id)?.formats ?? const {}),
          ),
      ],
    );

/// A lesson session with its live tree panel (D12). The route that opens a lesson hosts it.
/// A route that hosts it inside QrStudyScaffold must pass `maxWidth: double.infinity`, or
/// the layout never reaches the wide arm.
class LessonSessionScreen extends StatefulWidget {
  const LessonSessionScreen({
    super.key,
    required this.lesson,
    required this.store,
    required this.lookup,
    required this.clock,
    this.sheet,
    this.scheduler = const FsrsScheduler(),
    this.speak,
    this.picture,
    this.sessionId,
    this.onFinished,
  });

  final Lesson lesson;
  final JpStore store;
  final ItemLookup lookup;
  final Clock clock;
  final LessonSheet? sheet;
  final Scheduler scheduler;
  final SpeakText? speak;
  final LessonPictureBuilder? picture;
  final String? sessionId;

  /// Passed on to [LessonSessionWidget.onFinished].
  final ValueChanged<LessonRun>? onFinished;

  @override
  State<LessonSessionScreen> createState() => _LessonSessionScreenState();
}

class _LessonSessionScreenState extends State<LessonSessionScreen> {
  late final TreePanelController _tree = TreePanelController(lessonPanelData(
      widget.lesson,
      lookup: widget.lookup,
      sheetTitle: widget.sheet?.title));

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _tree.dispose();
    super.dispose();
  }

  Set<AttemptFormat> _formats(String id) =>
      widget.lookup(id)?.formats ?? const {};

  /// Reads the states of the lesson's items, and whether its first run has ended.
  Future<void> _load() async {
    try {
      final done = await widget.store.lessonsDone();
      final growth =
          await _growthOf([for (final i in widget.lesson.items) i.id]);
      if (!mounted) return;
      _tree.grow(growth);
      if (done.contains(widget.lesson.id)) _tree.markFirstRunDone();
    } catch (e, s) {
      reportCaught(e, s,
          reason: 'while reading the tree panel of ${widget.lesson.id}');
    }
  }

  Future<Map<String, ItemGrowth>> _growthOf(Iterable<String> ids) async {
    final growth = <String, ItemGrowth>{};
    for (final id in ids) {
      final MasteryState? state = await widget.store.mastery(id);
      growth[id] = itemGrowthOf(id, state, _formats(id));
    }
    return growth;
  }

  void _onTry(LessonTry t) => _tree.setNow(t.itemId, t.format);

  Future<void> _onAnswered(LessonAnswered a) async {
    final id = a.lessonTry.itemId;
    try {
      final growth = await _growthOf([id]);
      if (!mounted) return;
      _tree.grow(growth);
    } catch (e, s) {
      reportCaught(e, s, reason: 'while growing the tree panel on $id');
    }
    final progress = a.gain.progress;
    if (progress != null && mounted) {
      _tree.addGain(TreePanelGain(
          label: lessonItemLabel(widget.lesson, id), progress: progress));
    }
  }

  void _onFinished(LessonRun run) {
    if (!run.repeat && run.doneSaved) _tree.markFirstRunDone();
    widget.onFinished?.call(run);
  }

  @override
  Widget build(BuildContext context) => SessionLayout(
        panel: _tree,
        session: LessonSessionWidget(
          lesson: widget.lesson,
          sheet: widget.sheet,
          store: widget.store,
          lookup: widget.lookup,
          clock: widget.clock,
          scheduler: widget.scheduler,
          speak: widget.speak,
          picture: widget.picture,
          sessionId: widget.sessionId,
          onTry: _onTry,
          onAnswered: (a) => unawaited(_onAnswered(a)),
          onFinished: widget.onFinished == null ? null : _onFinished,
        ),
      );
}
