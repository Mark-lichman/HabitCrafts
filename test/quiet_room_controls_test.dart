// Tests for the shared Quiet Room controls (plan 2026-12-09 starter tree, Task 5, End state
// 6): the day picker that replaces `showDatePicker` on the goal screens, the quiet text link,
// the primary button, the secondary button and the heading. Each control draws from the Quiet
// Room tokens (lib/flutter_flow/quiet_room.dart) in both palettes, never from the Material
// theme's blue. Plan 2026-12-11 onboarding, Task 13: no `lib/quiet_room/goals/` file builds a
// stock FilledButton, OutlinedButton or TextButton, so every goal screen draws these controls.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/flutter_flow/quiet_room.dart';
import 'package:habit_craft/quiet_room/quiet_room_controls.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// The local day of the calendar date [y]-[m]-[d].
int dayOf(int y, int m, int d) =>
    DateTime.utc(y, m, d).difference(kLocalDayEpoch).inDays;

/// A stock Material theme whose primary colour is the bright blue the old screens showed.
final blueTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2962FF)),
);

final darkTheme = ThemeData(
  brightness: Brightness.dark,
  colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2962FF), brightness: Brightness.dark),
);

Future<void> pumpBody(WidgetTester tester, Widget body,
    {ThemeData? theme, Size size = const Size(800, 1600)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? blueTheme,
    home: Scaffold(body: Center(child: body)),
  ));
}

/// The colour the style property [p] resolves to in [states].
Color? resolve(WidgetStateProperty<Color?>? p,
        [Set<WidgetState> states = const {}]) =>
    p?.resolve(states);

/// The style of the one [T] under [finder].
ButtonStyle styleUnder<T extends ButtonStyleButton>(
        WidgetTester tester, Finder finder) =>
    tester
        .widget<T>(find.descendant(of: finder, matching: find.byType(T)))
        .style!;

/// The colour of the text [label] as drawn.
Color? textColor(WidgetTester tester, String label) {
  final rich = tester.widget<RichText>(
      find.descendant(of: find.text(label), matching: find.byType(RichText)));
  return rich.text.style?.color;
}

/// A call that builds a stock Material button, such as `FilledButton(` or `TextButton.icon(`.
final stockButton = RegExp(
    r'\b(FilledButton|OutlinedButton|TextButton|ElevatedButton)(\.(icon|tonal|tonalIcon))?\s*\(');

/// Each stock button call in the Dart [source], as "line: text". Line comments do not count.
List<String> stockButtonLines(String source) => [
      for (final (i, line) in source.split('\n').indexed)
        if (stockButton.hasMatch(line.split('//').first))
          '${i + 1}: ${line.trim()}',
    ];

void main() {
  setUpAll(holdHttpRequests);

  group('the goal screens', () {
    test('the scan finds a stock button and skips a comment', () {
      expect(stockButtonLines('  child: FilledButton(\n'), hasLength(1));
      expect(stockButtonLines('OutlinedButton (onPressed: f)'), hasLength(1));
      expect(stockButtonLines('TextButton.icon(onPressed: f)'), hasLength(1));
      expect(stockButtonLines('// a TextButton( in a comment'), isEmpty);
      expect(stockButtonLines('QrPrimaryButton(label: "Save")'), isEmpty);
      expect(stockButtonLines('tester.widget<FilledButton>(f)'), isEmpty);
    });

    test('no lib/quiet_room/goals/ file builds a stock button', () {
      final files = Directory('lib/quiet_room/goals')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      expect(files, isNotEmpty);
      final found = <String>[
        for (final f in files)
          for (final line in stockButtonLines(f.readAsStringSync()))
            '${f.path}:$line',
      ];
      expect(found, isEmpty,
          reason: 'Use QrPrimaryButton, QrSecondaryButton or QrQuietLink '
              'from lib/quiet_room/quiet_room_controls.dart');
    });
  });

  group('the primary button', () {
    for (final (name, theme, QuietRoomTokens t) in [
      ('Daylight', blueTheme, const DaylightTokens()),
      ('Nightfall', darkTheme, const NightfallTokens()),
    ]) {
      testWidgets('fills with the hero pair in $name, not the theme blue',
          (tester) async {
        await pumpBody(
            tester,
            QrPrimaryButton(
                key: const ValueKey('p'), label: 'Save', onPressed: () {}),
            theme: theme);
        final style =
            styleUnder<FilledButton>(tester, find.byKey(const ValueKey('p')));
        expect(resolve(style.backgroundColor), t.heroFill);
        expect(resolve(style.foregroundColor), t.heroInk);
        expect(
            resolve(style.backgroundColor), isNot(theme.colorScheme.primary));
        expect(textColor(tester, 'Save'), t.heroInk);
        expect(tester.getSize(find.byKey(const ValueKey('p'))).height,
            greaterThanOrEqualTo(QuietRoomMetrics.targetMin));
      });
    }

    testWidgets('a null onPressed is off and reads as muted', (tester) async {
      await pumpBody(
          tester, const QrPrimaryButton(key: ValueKey('p'), label: 'Save'));
      const t = DaylightTokens();
      final button =
          tester.widget<QrPrimaryButton>(find.byKey(const ValueKey('p')));
      expect(button.onPressed, isNull);
      final style =
          styleUnder<FilledButton>(tester, find.byKey(const ValueKey('p')));
      expect(resolve(style.backgroundColor, {WidgetState.disabled}),
          t.canvasSunken);
      expect(
          resolve(style.foregroundColor, {WidgetState.disabled}), t.inkMuted);
    });

    testWidgets('a tap calls onPressed', (tester) async {
      var taps = 0;
      await pumpBody(
          tester,
          QrPrimaryButton(
              key: const ValueKey('p'),
              label: 'Save',
              onPressed: () => taps++));
      await tester.tap(find.byKey(const ValueKey('p')));
      expect(taps, 1);
    });
  });

  group('the secondary button', () {
    for (final (name, theme, QuietRoomTokens t) in [
      ('Daylight', blueTheme, const DaylightTokens()),
      ('Nightfall', darkTheme, const NightfallTokens()),
    ]) {
      testWidgets('draws ink on the surface with a control border in $name',
          (tester) async {
        await pumpBody(
            tester,
            QrSecondaryButton(
                key: const ValueKey('s'),
                label: 'Set a big goal',
                onPressed: () {}),
            theme: theme);
        final style =
            styleUnder<OutlinedButton>(tester, find.byKey(const ValueKey('s')));
        expect(resolve(style.foregroundColor), t.ink);
        expect(resolve(style.backgroundColor), t.surface);
        expect(style.side?.resolve({})?.color, t.borderControl);
        expect(textColor(tester, 'Set a big goal'), t.ink);
        expect(textColor(tester, 'Set a big goal'),
            isNot(theme.colorScheme.primary));
        expect(tester.getSize(find.byKey(const ValueKey('s'))).height,
            greaterThanOrEqualTo(QuietRoomMetrics.targetMin));
      });
    }
  });

  group('the quiet link', () {
    for (final (name, theme, QuietRoomTokens t) in [
      ('Daylight', blueTheme, const DaylightTokens()),
      ('Nightfall', darkTheme, const NightfallTokens()),
    ]) {
      testWidgets('is muted ink and underlined in $name, never the theme blue',
          (tester) async {
        var taps = 0;
        await pumpBody(
            tester,
            QrQuietLink(
                key: const ValueKey('l'),
                label: 'Study record',
                onPressed: () => taps++),
            theme: theme);
        final color = textColor(tester, 'Study record');
        expect(color, t.inkMuted);
        expect(color, isNot(theme.colorScheme.primary));
        final style =
            styleUnder<TextButton>(tester, find.byKey(const ValueKey('l')));
        expect(resolve(style.foregroundColor), t.inkMuted);
        final rich = tester.widget<RichText>(find.descendant(
            of: find.text('Study record'), matching: find.byType(RichText)));
        expect(rich.text.style?.decoration, TextDecoration.underline);
        expect(tester.getSize(find.byKey(const ValueKey('l'))).height,
            greaterThanOrEqualTo(QuietRoomMetrics.targetMin));
        await tester.tap(find.byKey(const ValueKey('l')));
        expect(taps, 1);
      });

      testWidgets('a null onPressed draws the subtle ink in $name',
          (tester) async {
        await pumpBody(tester,
            const QrQuietLink(key: ValueKey('l'), label: 'Study record'),
            theme: theme);
        final style =
            styleUnder<TextButton>(tester, find.byKey(const ValueKey('l')));
        expect(resolve(style.foregroundColor, {WidgetState.disabled}),
            t.inkSubtle);
        // The drawn colour, not the style, proves the Text carries no colour of its own.
        expect(textColor(tester, 'Study record'), t.inkSubtle);
        expect(textColor(tester, 'Study record'), isNot(t.inkMuted));
        final rich = tester.widget<RichText>(find.descendant(
            of: find.text('Study record'), matching: find.byType(RichText)));
        expect(rich.text.style?.decoration, TextDecoration.underline);
      });
    }
  });

  group('the heading', () {
    testWidgets('is a semantic header in the Quiet Room title face',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBody(tester, const QrHeading('Goals', key: ValueKey('h')));
      final text = tester.widget<Text>(find.text('Goals'));
      expect(text.style?.fontFamily, contains('Fraunces'));
      expect(text.style?.color, const DaylightTokens().inkStrong);
      expect(tester.getSemantics(find.text('Goals')),
          containsSemantics(isHeader: true));
      handle.dispose();
    });
  });

  group('the day picker', () {
    // 2026-12-10 is the shown day. The range runs to 2027-01-20.
    final today = dayOf(2026, 12, 10);
    final last = dayOf(2027, 1, 20);

    Future<List<int?>> openPicker(WidgetTester tester,
        {int? initial, int? first, ThemeData? theme, Size? size}) async {
      final picked = <int?>[];
      await pumpBody(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked.add(await showQrDayPicker(context,
                  initial: initial ?? today + 2,
                  first: first ?? today,
                  last: last,
                  today: today,
                  title: 'Milestone day'));
            },
            child: const Text('open'),
          ),
        ),
        theme: theme,
        size: size ?? const Size(800, 1600),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('opens on the month of the shown day, with its title',
        (tester) async {
      await openPicker(tester);
      expect(find.byType(QrDayPicker), findsOneWidget);
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.text('Milestone day'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);
      // Every day of December has a cell, and no day of January shows yet.
      for (var d = 1; d <= 31; d++) {
        expect(find.byKey(ValueKey('qr-day-${dayOf(2026, 12, d)}')),
            findsOneWidget);
      }
      expect(find.byKey(ValueKey('qr-day-${dayOf(2027, 1, 1)}')), findsNothing);
    });

    testWidgets('a tap on a day picks it and closes', (tester) async {
      final picked = await openPicker(tester);
      await tester.tap(find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 28)}')));
      await tester.pumpAndSettle();
      expect(picked, [dayOf(2026, 12, 28)]);
      expect(find.byType(QrDayPicker), findsNothing);
    });

    testWidgets('a day outside the range takes no tap', (tester) async {
      final picked = await openPicker(tester);
      final before = find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 9)}'));
      await tester.tap(before);
      await tester.pumpAndSettle();
      expect(find.byType(QrDayPicker), findsOneWidget);
      expect(picked, isEmpty);
    });

    testWidgets(
        'a screen reader can tap an open day, and a day outside the range has no tap',
        (tester) async {
      final handle = tester.ensureSemantics();
      final picked = await openPicker(tester);
      final open = find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 28)}'));
      final closed = find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 9)}'));
      expect(tester.getSemantics(open),
          containsSemantics(isButton: true, hasTapAction: true));
      expect(tester.getSemantics(closed),
          containsSemantics(isButton: false, hasTapAction: false));
      // The semantic tap picks the day, as a finger tap does.
      final node = tester.getSemantics(open);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(picked, [dayOf(2026, 12, 28)]);
      handle.dispose();
    });

    testWidgets('a day cell is 44 px tall, as the file header states',
        (tester) async {
      await openPicker(tester);
      final cell = find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 28)}'));
      final ink = find.descendant(of: cell, matching: find.byType(InkWell));
      expect(tester.getSize(ink).height, 44);
    });

    testWidgets('Cancel closes with no day', (tester) async {
      final picked = await openPicker(tester);
      await tester.tap(find.byKey(const ValueKey('qr-day-cancel')));
      await tester.pumpAndSettle();
      expect(picked, [null]);
      expect(find.byType(QrDayPicker), findsNothing);
    });

    testWidgets('steps between months, and stops at the range edges',
        (tester) async {
      final picked = await openPicker(tester);
      final prev = find.byKey(const ValueKey('qr-day-prev'));
      final next = find.byKey(const ValueKey('qr-day-next'));
      // The range starts in December, so there is no earlier month to show.
      expect(tester.widget<IconButton>(prev).onPressed, isNull);
      expect(tester.widget<IconButton>(next).onPressed, isNotNull);

      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
      // The range ends in January.
      expect(tester.widget<IconButton>(next).onPressed, isNull);
      expect(tester.widget<IconButton>(prev).onPressed, isNotNull);

      // A day past the range end takes no tap. A day inside it does.
      await tester.tap(find.byKey(ValueKey('qr-day-${dayOf(2027, 1, 21)}')));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
      await tester.tap(find.byKey(ValueKey('qr-day-${dayOf(2027, 1, 20)}')));
      await tester.pumpAndSettle();
      expect(picked, [dayOf(2027, 1, 20)]);
    });

    testWidgets('marks the shown day with the hero fill', (tester) async {
      await openPicker(tester, initial: dayOf(2026, 12, 12));
      const t = DaylightTokens();
      final cell = find.byKey(ValueKey('qr-day-${dayOf(2026, 12, 12)}'));
      final box = tester
          .widget<Ink>(find.descendant(of: cell, matching: find.byType(Ink)));
      expect((box.decoration as BoxDecoration?)?.color, t.heroFill);
      expect(textColor(tester, '12'), t.heroInk);
    });

    testWidgets('draws from the Nightfall tokens in a dark theme',
        (tester) async {
      await openPicker(tester, theme: darkTheme);
      const t = NightfallTokens();
      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      expect(dialog.backgroundColor, t.surfaceRaised);
      expect(textColor(tester, 'December 2026'), t.inkStrong);
    });

    testWidgets('an initial day outside the range opens on the range',
        (tester) async {
      await openPicker(tester, initial: dayOf(2027, 6, 1));
      expect(find.text('January 2027'), findsOneWidget);
    });

    testWidgets('a six-week month fits a short 360 px phone, and Cancel works',
        (tester) async {
      // January 2027 starts on a Friday, so it fills six rows of days.
      final picked = await openPicker(tester,
          initial: dayOf(2027, 1, 15), size: const Size(360, 420));
      expect(tester.takeException(), isNull);
      expect(find.text('January 2027'), findsOneWidget);
      expect(
          find.byKey(ValueKey('qr-day-${dayOf(2027, 1, 31)}')), findsOneWidget);
      // The dialog leaves a 16 px inset each side, not the stock 40 px.
      final panel = find.descendant(
          of: find.byType(Dialog), matching: find.byType(ConstrainedBox));
      expect(tester.getSize(panel.first).width, 360 - 2 * 16);
      final cancel = find.byKey(const ValueKey('qr-day-cancel'));
      await tester.ensureVisible(cancel);
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(picked, [null]);
      expect(find.byType(QrDayPicker), findsNothing);
    });
  });
}
