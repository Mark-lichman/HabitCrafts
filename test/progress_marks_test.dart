// Tests for the progress marks (design update plan 2026-12-06, Task 4): the shared widgets drawn
// from the FFItemPath board. Tick dots per format are filled sage for a tick earned, an empty
// ring for a tick still to earn, and dashed for a format the item lacks. Check circles are 28 px,
// filled blue with a check mark for a right check, and dashed while the item waits. State chips
// read "Learning", "1 of 3 checks" or "Mastered". Skill colour dots mark a core skill. Every
// colour comes from the Quiet Room tokens, and every widget carries a semantics label.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';

const DaylightTokens day = DaylightTokens();
const NightfallTokens night = NightfallTokens();

Future<void> pump(WidgetTester tester, Widget child,
    {Brightness brightness = Brightness.light}) async {
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Scaffold(body: Center(child: child)),
  ));
}

List<MarkDot> dots(WidgetTester tester, Finder within) => tester
    .widgetList<MarkDot>(
        find.descendant(of: within, matching: find.byType(MarkDot)))
    .toList();

void main() {
  group('tick dots per format', () {
    testWidgets('Say with 1 of 3: one filled sage dot and two empty rings',
        (tester) async {
      await pump(
          tester, const FormatTickDots(format: AttemptFormat.say, ticks: 1));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Say: 1 of 3'), findsOneWidget);
      semantics.dispose();

      final d = dots(tester, find.byType(FormatTickDots));
      expect(d.map((m) => m.kind),
          [MarkKind.filled, MarkKind.ring, MarkKind.ring]);
      expect(d.first.color, day.sage600);
      expect(d.first.color, const Color(0xFF456C51));
    });

    testWidgets('Pick needs one tick, and a full format reads 1 of 1',
        (tester) async {
      await pump(
          tester, const FormatTickDots(format: AttemptFormat.pick, ticks: 1));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Pick: 1 of 1'), findsOneWidget);
      semantics.dispose();
      expect(dots(tester, find.byType(FormatTickDots)).map((m) => m.kind),
          [MarkKind.filled]);
    });

    testWidgets('more ticks than needed never draws an extra dot',
        (tester) async {
      await pump(
          tester, const FormatTickDots(format: AttemptFormat.hear, ticks: 5));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Hear: 3 of 3'), findsOneWidget);
      semantics.dispose();
      expect(dots(tester, find.byType(FormatTickDots)).map((m) => m.kind),
          [MarkKind.filled, MarkKind.filled, MarkKind.filled]);
    });

    testWidgets('a format the item lacks is dashed and says so',
        (tester) async {
      await pump(
          tester,
          const FormatTickDots(
              format: AttemptFormat.write, ticks: 0, lacks: true));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Write: not on this item'), findsOneWidget);
      semantics.dispose();
      final d = dots(tester, find.byType(FormatTickDots));
      expect(d, isNotEmpty);
      expect(d.every((m) => m.kind == MarkKind.dashed), isTrue);
    });

    testWidgets(
        'the row shows Write, Say, Hear and Pick, dashing the ones '
        'the item lacks', (tester) async {
      await pump(
          tester,
          const FormatTickRow(
            ticks: {AttemptFormat.say: 2, AttemptFormat.pick: 1},
            formats: {AttemptFormat.say, AttemptFormat.pick},
          ));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Write: not on this item'), findsOneWidget);
      expect(find.bySemanticsLabel('Say: 2 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Hear: not on this item'), findsOneWidget);
      expect(find.bySemanticsLabel('Pick: 1 of 1'), findsOneWidget);
      semantics.dispose();

      final rows = tester
          .widgetList<FormatTickDots>(find.byType(FormatTickDots))
          .map((w) => w.format)
          .toList();
      expect(rows, [
        AttemptFormat.write,
        AttemptFormat.say,
        AttemptFormat.hear,
        AttemptFormat.pick
      ]);
      // The letters the board shows.
      for (final l in ['W', 'S', 'H', 'P']) {
        expect(find.text(l), findsOneWidget);
      }
    });

    testWidgets('in Nightfall the filled dot reads the Nightfall sage token',
        (tester) async {
      await pump(
          tester, const FormatTickDots(format: AttemptFormat.say, ticks: 1),
          brightness: Brightness.dark);
      expect(
          dots(tester, find.byType(FormatTickDots)).first.color, night.sage600);
    });
  });

  group('check circles', () {
    testWidgets(
        '1 of 3: one 28 px filled blue circle with a check mark, two '
        'dashed', (tester) async {
      await pump(tester, const CheckCircles(checks: 1));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Checks: 1 of 3'), findsOneWidget);
      semantics.dispose();

      final d = dots(tester, find.byType(CheckCircles));
      expect(d.map((m) => m.kind),
          [MarkKind.filled, MarkKind.dashed, MarkKind.dashed]);
      expect(d.every((m) => m.size == 28), isTrue);
      expect(d.first.color, day.brand700);
      expect(d.first.color, const Color(0xFF2F5675));
      expect(tester.getSize(find.byType(MarkDot).first), const Size(28, 28));
      expect(
          find.descendant(
              of: find.byType(CheckCircles),
              matching: find.byIcon(Icons.check)),
          findsOneWidget);
    });

    testWidgets('no checks yet: three dashed circles, no check mark',
        (tester) async {
      await pump(tester, const CheckCircles(checks: 0));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Checks: 0 of 3'), findsOneWidget);
      semantics.dispose();
      expect(dots(tester, find.byType(CheckCircles)).map((m) => m.kind),
          [MarkKind.dashed, MarkKind.dashed, MarkKind.dashed]);
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('all three: three filled circles', (tester) async {
      await pump(tester, const CheckCircles(checks: 3));
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Checks: 3 of 3'), findsOneWidget);
      semantics.dispose();
      expect(find.byIcon(Icons.check), findsNWidgets(3));
    });

    // WCAG contrast ratio, computed here so the oracle does not share the widget's tokens.
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final (name, brightness) in [
      ('Daylight', Brightness.light),
      ('Nightfall', Brightness.dark),
    ]) {
      testWidgets('in $name the check mark stands out from its filled circle',
          (tester) async {
        await pump(tester, const CheckCircles(checks: 1),
            brightness: brightness);
        final fill = dots(tester, find.byType(CheckCircles)).first.color;
        final mark = tester.widget<Icon>(find.byIcon(Icons.check)).color!;
        expect(mark, isNot(fill));
        expect(contrast(mark, fill), greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('state chips', () {
    testWidgets('Learning', (tester) async {
      await pump(tester, const StateChip.learning());
      expect(find.text('Learning'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('State: Learning'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('waiting for checks: 1 of 3 checks', (tester) async {
      await pump(tester, const StateChip.checks(1));
      expect(find.text('1 of 3 checks'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('State: 1 of 3 checks'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Mastered, in sage', (tester) async {
      await pump(tester, const StateChip.mastered());
      expect(find.text('Mastered'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('State: Mastered'), findsOneWidget);
      semantics.dispose();
      final text = tester.widget<Text>(find.text('Mastered'));
      expect(text.style?.color, day.sage700);
    });

    testWidgets('each chip reads a different token pair', (tester) async {
      final colours = <Color?>{};
      for (final chip in const [
        StateChip.learning(),
        StateChip.checks(2),
        StateChip.mastered()
      ]) {
        await pump(tester, chip);
        final box = tester.widget<Container>(find.descendant(
            of: find.byType(StateChip), matching: find.byType(Container)));
        colours.add((box.decoration as BoxDecoration).color);
      }
      expect(colours.length, 3);
    });
  });

  group('skill colour dots', () {
    testWidgets('every core skill gets its own token colour and a label',
        (tester) async {
      final seen = <Color>{};
      for (final s in CoreSkill.values) {
        await pump(tester, SkillDot(skill: s));
        final semantics = tester.ensureSemantics();
        expect(find.bySemanticsLabel(skillName(s)), findsOneWidget);
        semantics.dispose();
        final d = dots(tester, find.byType(SkillDot)).single;
        expect(d.kind, MarkKind.filled);
        expect(d.color, skillColour(day, s));
        seen.add(d.color);
      }
      expect(seen.length, CoreSkill.values.length);
      expect(skillName(CoreSkill.kanji), 'Kanji');
    });

    test('skill colours come from the closed palette, never teal', () {
      for (final s in CoreSkill.values) {
        final c = skillColour(day, s);
        expect(c, isNot(day.teal400));
        expect(c, isNot(day.teal650));
      }
    });
  });
}
