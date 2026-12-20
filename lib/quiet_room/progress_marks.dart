// The progress marks (design update plan 2026-12-06, Task 4): the shared widgets drawn from
// the FFItemPath board, for the item page, the goal screens and the session end.
//
// * Tick dots per format ([FormatTickDots], [FormatTickRow]): a filled sage dot per tick earned,
//   an empty ring per tick still to earn, and dashed dots for a format the item lacks. Every
//   dots row lists the formats in the one order [kBoardFormatOrder] (#489).
// * Check circles ([CheckCircles]): 28 px, filled blue with a check mark per right surprise
//   check, dashed while the item waits for the rest.
// * State chips ([StateChip]): "Learning", "1 of 3 checks" or "Mastered".
// * Skill colour dots ([SkillDot]): one colour per core skill.
//
// [CheckCircles] and [StateChip] no longer serve the item page: it draws [StageChip] and the
// tree's check rows (tree/item_tree_widget.dart). Both stay for progress_marks_test.dart.
//
// Every colour is read from the Quiet Room tokens (lib/flutter_flow/quiet_room.dart); the
// palette is closed, so no hex lives here. Every widget carries a semantics label, for example
// "Say: 1 of 3", so a screen reader hears the count the dots draw. No mark ever shows a date.
// The counts come from the caller: these widgets read the mastery rule's constants and never
// change its rules.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/attempt.dart';
import '/components/pages/quiet_room_mastery/mastery_rule.dart'
    show kChecksToMaster;
import '/components/pages/quiet_room_mastery/probe_widgets.dart'
    show checksLabel, kFormatNames, kLearningLabel, kMasteredLabel;
import '/flutter_flow/quiet_room.dart';
import '/quiet_room/goals/goal_model.dart' show CoreSkill;

/// How a [MarkDot] is drawn.
enum MarkKind {
  /// A solid disc: a tick earned, a check passed, a skill's colour.
  filled,

  /// An empty solid ring: a tick still to earn.
  ring,

  /// A dashed ring: a format the item lacks, or a check still to come.
  dashed,
}

/// The diameter of one tick dot.
const double kTickDotSize = 10;

/// The diameter of one check circle, from the board.
const double kCheckCircleSize = 28;

/// The diameter of one skill colour dot.
const double kSkillDotSize = 8;

/// The one order every dots row lists the formats in, from the board: W, S, H, P (#489).
/// Each row sorts by it in its own widget ([inBoardOrder]), never by [AttemptFormat] order.
const List<AttemptFormat> kBoardFormatOrder = [
  AttemptFormat.write,
  AttemptFormat.say,
  AttemptFormat.hear,
  AttemptFormat.pick,
];

/// The formats of [formats] in [kBoardFormatOrder], each once.
List<AttemptFormat> inBoardOrder(Iterable<AttemptFormat> formats) {
  final have = formats.toSet();
  return [
    for (final f in kBoardFormatOrder)
      if (have.contains(f)) f
  ];
}

/// The semantics label of a format the item lacks.
String lacksLabel(AttemptFormat format) =>
    '${kFormatNames[format]}: not on this item';

/// The semantics label of a format's ticks: "Say: 1 of 3". A count above [needed] reads as
/// [needed].
String tickLabel(AttemptFormat format, int ticks, int needed) =>
    '${kFormatNames[format]}: ${math.min(ticks, needed)} of $needed';

/// One round mark: filled, an empty ring, or a dashed ring, with an optional [child] centred on
/// it (the check mark of a passed check).
class MarkDot extends StatelessWidget {
  const MarkDot(
      {super.key,
      required this.kind,
      required this.color,
      this.size = kTickDotSize,
      this.child});

  final MarkKind kind;
  final Color color;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final stroke = size >= 20 ? 1.6 : 1.4;
    final Widget mark = switch (kind) {
      MarkKind.filled => DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      MarkKind.ring => DecoratedBox(
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: stroke))),
      MarkKind.dashed => CustomPaint(
          painter: DashedCirclePainter(color: color, strokeWidth: stroke)),
    };
    return SizedBox(
      width: size,
      height: size,
      child: child == null
          ? mark
          : Stack(fit: StackFit.expand, children: [mark, Center(child: child)]),
    );
  }
}

/// Draws a dashed circle that fills its box: the outline of a mark still to come.
class DashedCirclePainter extends CustomPainter {
  const DashedCirclePainter(
      {required this.color, this.strokeWidth = 1.4, this.dashes = 8});

  final Color color;
  final double strokeWidth;

  /// The base dash count. Below 20 px the painter caps it at 6, so each dash still reads.
  /// At 20 px and above it draws twice the base.
  final int dashes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final n = size.shortestSide < 20 ? math.min(dashes, 6) : dashes * 2;
    final step = 2 * math.pi / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(rect, i * step, step * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.dashes != dashes;
}

/// The tick dots of one format: its letter, then a filled sage dot per tick earned and an empty
/// ring per tick still to earn, [kFormatCreditsNeeded] in all. A format the item [lacks] draws
/// dashed dots. Its semantics label is "Say: 1 of 3", or "Say: not on this item".
class FormatTickDots extends StatelessWidget {
  const FormatTickDots(
      {super.key,
      required this.format,
      required this.ticks,
      this.lacks = false,
      this.showLetter = true});

  final AttemptFormat format;
  final int ticks;
  final bool lacks;

  /// Whether to show the format's letter (W, S, H or P) before its dots.
  final bool showLetter;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final needed = kFormatCreditsNeeded[format]!;
    final done = math.min(ticks, needed);
    final dots = [
      for (var i = 0; i < needed; i++)
        lacks
            ? MarkDot(kind: MarkKind.dashed, color: t.borderControl)
            : MarkDot(
                kind: i < done ? MarkKind.filled : MarkKind.ring,
                color: t.sage600),
    ];
    return Semantics(
      container: true,
      label: lacks ? lacksLabel(format) : tickLabel(format, ticks, needed),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLetter) ...[
              Text(kFormatNames[format]!.substring(0, 1),
                  style: qrText(t,
                      size: 12,
                      weight: FontWeight.w600,
                      color: lacks ? t.inkSubtle : t.inkMuted)),
              const SizedBox(width: 4),
            ],
            for (var i = 0; i < dots.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              dots[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// The tick dots of all four formats in [kBoardFormatOrder]. [ticks] holds the ticks
/// per format (a format missing from it has none). A format not in [formats] is one the item
/// lacks, and draws dashed.
class FormatTickRow extends StatelessWidget {
  const FormatTickRow({super.key, required this.ticks, required this.formats});

  final Map<AttemptFormat, int> ticks;
  final Set<AttemptFormat> formats;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          for (final f in kBoardFormatOrder)
            FormatTickDots(
                format: f, ticks: ticks[f] ?? 0, lacks: !formats.contains(f)),
        ],
      );
}

/// The check circles of an item past Learning: [kChecksToMaster] circles of 28 px, filled blue
/// with a check mark per right surprise check, dashed for each check still to come. Its
/// semantics label is "Checks: 1 of 3". It never names a day: a check date is a surprise.
class CheckCircles extends StatelessWidget {
  const CheckCircles({super.key, required this.checks});

  final int checks;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final done = math.min(math.max(checks, 0), kChecksToMaster);
    return Semantics(
      container: true,
      label: 'Checks: $done of $kChecksToMaster',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < kChecksToMaster; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              i < done
                  ? MarkDot(
                      kind: MarkKind.filled,
                      // The hero pair holds in both palettes. In Nightfall, onBrand on
                      // brand700 is dark on dark.
                      color: t.heroFill,
                      size: kCheckCircleSize,
                      child: Icon(Icons.check, size: 16, color: t.heroInk))
                  : MarkDot(
                      kind: MarkKind.dashed,
                      color: t.borderControl,
                      size: kCheckCircleSize),
            ],
          ],
        ),
      ),
    );
  }
}

/// Which state a [StateChip] names.
enum ChipState { learning, checks, mastered }

/// A small rounded chip naming an item's state: "Learning", "1 of 3 checks" or "Mastered". Its
/// semantics label is "State: <text>".
class StateChip extends StatelessWidget {
  const StateChip.learning({super.key})
      : state = ChipState.learning,
        checks = 0;

  /// An item waiting for its surprise checks, with [checks] of them right so far.
  const StateChip.checks(this.checks, {super.key}) : state = ChipState.checks;

  const StateChip.mastered({super.key})
      : state = ChipState.mastered,
        checks = kChecksToMaster;

  final ChipState state;
  final int checks;

  /// The chip's words.
  String get text => switch (state) {
        ChipState.learning => kLearningLabel,
        ChipState.checks => checksLabel(checks),
        ChipState.mastered => kMasteredLabel,
      };

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final (Color fill, Color ink) = switch (state) {
      ChipState.learning => (t.canvasSunken, t.inkMuted),
      ChipState.checks => (t.brand100, t.brand700),
      ChipState.mastered => (t.sage100, t.sage700),
    };
    // In Nightfall brand700 is the dark hero surface, so the checks chip reads the brand ink.
    final checksInk = t.isDark ? t.brand600 : ink;
    return Semantics(
      container: true,
      label: 'State: $text',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: fill, borderRadius: BorderRadius.circular(999)),
          child: Text(text,
              style: qrText(t,
                  size: 12,
                  weight: FontWeight.w600,
                  color: state == ChipState.checks ? checksInk : ink)),
        ),
      ),
    );
  }
}

/// The plain name of a core skill: "Words", "Kanji", "Grammar", "Listening", "Conversation".
String skillName(CoreSkill skill) => switch (skill) {
      CoreSkill.words => 'Words',
      CoreSkill.kanji => 'Kanji',
      CoreSkill.grammar => 'Grammar',
      CoreSkill.listening => 'Listening',
      CoreSkill.conversation => 'Conversation',
    };

/// The colour of a core skill's dot, read from the tokens. Each skill gets its own; teal stays
/// out of the UI.
Color skillColour(QuietRoomTokens t, CoreSkill skill) => switch (skill) {
      CoreSkill.words => t.brand600,
      CoreSkill.kanji => t.clay600,
      CoreSkill.grammar => t.sage600,
      CoreSkill.listening => t.gold500,
      CoreSkill.conversation => t.amber700,
    };

/// A small filled dot in a core skill's colour. Its semantics label is the skill's name.
class SkillDot extends StatelessWidget {
  const SkillDot({super.key, required this.skill, this.size = kSkillDotSize});

  final CoreSkill skill;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Semantics(
      container: true,
      label: skillName(skill),
      child: ExcludeSemantics(
        child: MarkDot(
            kind: MarkKind.filled, color: skillColour(t, skill), size: size),
      ),
    );
  }
}
