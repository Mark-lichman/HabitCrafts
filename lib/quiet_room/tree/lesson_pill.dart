// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The lesson pill (plan 2026-12-26-two-trees-and-design-gaps, Task 2.2, #493, End state 2).
// On the Little tree (goal_tree_widget.dart) each skill is a branch, and its lessons sit inside
// it as pills. The pill states, the legend and the just-done ring carry over from board
// LTSheets:
// * four states ([LessonPillState]): Not started (a dashed outline), Growing, Ready and Done,
//   each with its leaf icon. They name the learning tree model's pill states
//   ([LessonPill.status], learning_tree.dart), with growing split by whether anything started;
// * the sheet's name ([LessonPill.sheetName]) in a small line above "Lesson N": a skill can
//   hold lessons of several sheets, and each sheet numbers its lessons from 1, so two
//   "Lesson 1" pills read apart. The screen-reader label starts with it too;
// * a status line per pill: the state's name, then a detail, such as "Growing · 3 of 21
//   ticks". The pill reads one label, with no bare percent before it (#490);
// * a gold ring on the lesson just done: the lesson of the latest `lesson_done` event
//   ([justDoneLessonOf]);
// * a legend of the four states ([LessonPillLegend]), under the tree.
//
// Every fill and state comes from the learning tree model, which reads the fold. This file only
// draws them.

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/jp_event.dart'
    show JpEvent, JpEventKind, compareEvents;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart' show SkillStatus;
import '/quiet_room/goals/goal_tree_widget.dart' show DashedBorderPainter;
import '../lessons/lesson_end_widget.dart'
    show pillTicksLine, stageIcon, stageName;
import 'learning_tree.dart';

/// The status detail of a lesson not started: a tap opens it.
const String kPillOpenLine = 'open';

/// The status detail of a ready lesson: every item left Learning.
const String kPillReadyLine = 'ready for checks';

/// The status detail of the lesson just done, after its state's own line.
const String kPillJustDoneLine = 'just done';

/// The widest a lesson pill grows.
const double kLessonPillMaxWidth = 220;

/// The four states a lesson pill shows, with the legend (#493).
enum LessonPillState {
  /// No item met and the first run not ended: a dashed pill.
  notStarted,

  /// Some item is still in Learning.
  growing,

  /// Every item has left Learning.
  ready,

  /// Every item is Mastered.
  done,
}

/// The legend's name of [state].
String lessonPillStateName(LessonPillState state) => switch (state) {
      LessonPillState.notStarted => 'Not started',
      LessonPillState.growing => 'Growing',
      LessonPillState.ready => 'Ready',
      LessonPillState.done => 'Done',
    };

/// The state of [pill]: the model's ready and done, and its growing split by whether anything
/// has started. Not started holds no tick, no item past Seed and no ended first run.
LessonPillState lessonPillStateOf(LessonPill pill) => switch (pill.status) {
      SkillStatus.done => LessonPillState.done,
      SkillStatus.ready => LessonPillState.ready,
      SkillStatus.locked || SkillStatus.growing => pill.firstRunDone ||
              pill.ticks > 0 ||
              pill.items.any((i) => i.stage != ItemStage.seed)
          ? LessonPillState.growing
          : LessonPillState.notStarted,
    };

/// The status line of [pill]: its state's name, then a detail. [justDone] marks the lesson
/// just done.
String lessonPillStatusLine(LessonPill pill, {bool justDone = false}) {
  final state = lessonPillStateOf(pill);
  final detail = switch (state) {
    LessonPillState.notStarted => kPillOpenLine,
    LessonPillState.growing => pillTicksLine(pill),
    LessonPillState.ready => kPillReadyLine,
    LessonPillState.done => stageName(ItemStage.blossom),
  };
  final line = '${lessonPillStateName(state)} · $detail';
  return justDone ? '$line · $kPillJustDoneLine' : line;
}

/// The one label a screen reader hears for [pill]: "第2課, Lesson 1, 27 of 110 ticks,
/// Growing", its sheet's name first, with no bare percent before it (#490). A pill with no
/// sheet name starts at "Lesson 1". [justDone] adds its cue.
String lessonPillSemanticsLabel(LessonPill pill, {bool justDone = false}) {
  final sheet = pill.sheetName.isEmpty ? '' : '${pill.sheetName}, ';
  final label = '${sheet}Lesson ${pill.lesson.number}, ${pillTicksLine(pill)}, '
      '${lessonPillStateName(lessonPillStateOf(pill))}';
  return justDone ? '$label, $kPillJustDoneLine' : label;
}

/// The lesson of the latest `lesson_done` event among [events], or null before the first. An
/// event with no lesson id is skipped. Pure.
String? justDoneLessonOf(Iterable<JpEvent> events) {
  final done = [
    for (final e in events)
      if (e.kind == JpEventKind.lessonDone)
        if (e.body['lessonId'] case final String id when id.isNotEmpty) e
  ]..sort(compareEvents);
  return done.isEmpty ? null : done.last.body['lessonId'] as String;
}

/// The fill, the border and the leaf icon of a pill in [state].
({Color fill, Color border, Color leaf, IconData icon}) lessonPillLook(
        QuietRoomTokens t, LessonPillState state) =>
    switch (state) {
      LessonPillState.notStarted => (
          fill: t.surface,
          border: t.inkSubtle,
          leaf: t.inkSubtle,
          icon: Icons.eco_outlined,
        ),
      LessonPillState.growing => (
          fill: t.surface,
          border: t.sage300,
          leaf: t.sage500,
          icon: Icons.eco,
        ),
      LessonPillState.ready => (
          fill: t.sage100,
          border: t.sage600,
          leaf: t.sage600,
          icon: Icons.eco,
        ),
      LessonPillState.done => (
          fill: t.doneSurface,
          border: t.doneBorder,
          leaf: t.sage700,
          icon: stageIcon(ItemStage.blossom),
        ),
    };

/// A pill's outline in [state]: dashed while not started, else a solid border.
Widget lessonPillShape(QuietRoomTokens t, LessonPillState state,
    {required Widget child, Key? dashedKey}) {
  final look = lessonPillLook(t, state);
  final radius = BorderRadius.circular(16);
  if (state == LessonPillState.notStarted) {
    return DecoratedBox(
      decoration: BoxDecoration(color: look.fill, borderRadius: radius),
      child: CustomPaint(
        key: dashedKey,
        foregroundPainter: DashedBorderPainter(color: look.border, radius: 16),
        child: child,
      ),
    );
  }
  return DecoratedBox(
    decoration: BoxDecoration(
      color: look.fill,
      borderRadius: radius,
      border: Border.all(color: look.border, width: 1.5),
    ),
    child: child,
  );
}

/// One lesson as a pill: its sheet's name, its state's leaf icon, its number, its tick fill
/// and its status line, with a gold ring when [justDone]. It reads one label
/// ([lessonPillSemanticsLabel]).
class LessonPillView extends StatelessWidget {
  const LessonPillView({
    super.key,
    required this.pill,
    this.justDone = false,
    this.onTap,
  });

  final LessonPill pill;

  /// Whether this is the lesson just done: it wears the gold ring.
  final bool justDone;

  /// Opens the lesson. Null draws the pill with no tap.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final id = pill.lesson.id;
    final state = lessonPillStateOf(pill);
    final look = lessonPillLook(t, state);
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: QuietRoomMetrics.targetMin),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pill.sheetName.isNotEmpty) ...[
              Text(pill.sheetName,
                  key: ValueKey('lesson-pill-sheet $id'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: qrText(t, size: 11, color: t.inkMuted)),
              const SizedBox(height: 2),
            ],
            Row(children: [
              Icon(look.icon,
                  key: ValueKey('lesson-pill-state $id ${state.name}'),
                  size: 20,
                  color: look.leaf),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Lesson ${pill.lesson.number}',
                    style: qrText(t,
                        size: 14, weight: FontWeight.w600, color: t.inkStrong)),
              ),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                key: ValueKey('lesson-pill-fill $id'),
                value: pill.fill.clamp(0.0, 1.0),
                minHeight: 5,
                color: t.sage600,
                backgroundColor: t.canvasSunken,
              ),
            ),
            const SizedBox(height: 4),
            Text(lessonPillStatusLine(pill, justDone: justDone),
                key: ValueKey('lesson-pill-status $id'),
                style: qrText(t, size: 12, color: t.inkMuted)),
          ],
        ),
      ),
    );
    Widget shaped = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: body,
      ),
    );
    shaped = lessonPillShape(t, state,
        dashedKey: ValueKey('lesson-pill-dashed $id'), child: shaped);
    if (justDone) {
      shaped = Container(
        key: ValueKey('lesson-pill-just-done $id'),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.gold500, width: 2.5),
          boxShadow: [BoxShadow(color: t.gold300, blurRadius: 10)],
        ),
        child: shaped,
      );
    }
    // One label, read once: the fill's own percent value would come before it (#490).
    return Semantics(
      container: true,
      button: onTap != null,
      label: lessonPillSemanticsLabel(pill, justDone: justDone),
      onTap: onTap,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kLessonPillMaxWidth),
        child: shaped,
      ),
    );
  }
}

/// The legend of the four pill states, under the tree.
class LessonPillLegend extends StatelessWidget {
  const LessonPillLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Wrap(
      key: const ValueKey('lesson-pill-legend'),
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        for (final s in LessonPillState.values)
          lessonPillShape(
            t,
            s,
            child: Padding(
              key: ValueKey('lesson-pill-legend ${s.name}'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(lessonPillLook(t, s).icon,
                    size: 14, color: lessonPillLook(t, s).leaf),
                const SizedBox(width: 4),
                Text(lessonPillStateName(s),
                    style: qrText(t, size: 12, color: t.ink)),
              ]),
            ),
          ),
      ],
    );
  }
}
