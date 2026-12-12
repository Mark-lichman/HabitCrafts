// Session flow fixes (plan 2026-12-11, Task 4: #390, #391, #392).
//
// The Review session over a hand-built `DayPlan` on a memory store, with a fake probe that
// hands on a clear, a skip (unscored), a plain wrong, and a self-graded "Not yet" whose answer
// was already on screen. The cases:
//
// * #390: a miss with the answer shown shows a card that says the card comes back, as Skip
//   does, with one Next; once the item has used its returns, the card says another day.
// * #390: a card asked again (a re-ask after a wrong, a skip) keeps its first place number,
//   the part total does not grow, and two different cards never share one number. A resume
//   numbers the cards already shown first.
// * #391: "Not quite. One more try." does not move the probe down the screen.
// * #392: the end card's parts add up to its total, with a "not counted" part only when the
//   day has unscored answers.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));
final words = catalog.ofKind(ItemKind.word);

const int today = 300;

DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

QueueEntry entryOf(ItemDef item, PlanSection section) => QueueEntry(
    itemId: item.id,
    kind: item.kind,
    section: section,
    costSeconds: 10,
    wasDue: true,
    lesson: item.lesson);

DayPlan planOf(List<QueueEntry> entries) => DayPlan(
      day: today,
      builtAtUtc: at(today).toUtc(),
      entries: entries,
      daysMissed: 0,
      targetSeconds: 10000,
      ceilingSeconds: 20000,
      newSkip: NewSkip.none,
    );

/// The fake probe: the item id, then a clear, a skip, a plain wrong (answer hidden) and a
/// self-graded "Not yet" whose answer was already on screen.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  DrillAnswer draft(Grade g, {bool answerShown = false}) => DrillAnswer(
      itemId: r.item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: answerShown || probe.selfGraded,
      grade: g,
      hintLevel: 0,
      answerShown: answerShown);
  return Column(children: [
    Text('probe ${r.item.id}'),
    TextButton(
        onPressed: () => r.onAnswer(draft(Grade.clear)),
        child: const Text('answer clear')),
    TextButton(
        onPressed: () => r.onAnswer(draft(Grade.unscored)),
        child: const Text('answer unscored')),
    TextButton(
        onPressed: () => r.onAnswer(draft(Grade.wrong)),
        child: const Text('answer wrong')),
    TextButton(
        onPressed: () => r.onAnswer(draft(Grade.wrong, answerShown: true)),
        child: const Text('answer not yet')),
  ]);
}

class Harness {
  Harness(this.tester, this.store);

  final WidgetTester tester;
  final JpStoreMemory store;

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  Future<void> tap(String label) async {
    final f = find.text(label);
    expect(f, findsOneWidget, reason: 'a "$label" control');
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle();
  }

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;

  /// The item id of the entry on screen, or null.
  String? get onScreen {
    final f = find.textContaining('probe ');
    if (f.evaluate().isEmpty) return null;
    return (f.evaluate().first.widget as Text).data!.substring(6);
  }

  /// The part line on screen, "Practice · 2 of 3".
  String? get partLine {
    for (final e in find.textContaining(' of ').evaluate()) {
      final s = (e.widget as Text).data;
      if (s != null && RegExp(r'^\w+ · \d+ of \d+$').hasMatch(s)) return s;
    }
    return null;
  }
}

Future<Harness> pumpSession(WidgetTester tester, DayPlan plan,
    {JpStoreMemory? store, int position = 0}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final s = store ?? JpStoreMemory();
  await s
      .putDay(DayRecord(day: today, plan: plan.encode(), position: position));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        plan: plan,
        store: s,
        clock: FixedClock(at(today)),
        catalog: catalog,
        position: position,
        probeBuilder: fakeProbe,
      ),
    ),
  ));
  final h = Harness(tester, s);
  await h.settle();
  return h;
}

void main() {
  setUpAll(holdHttpRequests);

  group('#390: a miss with the answer shown says the card comes back', () {
    testWidgets('Not yet shows a card that says it comes back, with one Next',
        (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
          ]));
      await h.tap('answer not yet');
      expect(h.onScreen, isNull, reason: 'a card, not the next probe');
      expect(h.shows('Not quite'), isTrue);
      expect(h.shows(kComesBackLine), isTrue);
      expect(h.shows(kOneMoreTry), isFalse,
          reason: 'the answer was on screen: no second try');
      await h.tap('Next');
      expect(h.onScreen, words[1].id);
      final onItem = await h.store.attempts(itemId: words[0].id);
      expect([for (final a in onItem) a.grade], [Grade.wrong]);
    });

    testWidgets(
        'once the item has used its returns, the card says it comes back another day',
        (tester) async {
      final h = await pumpSession(
          tester, planOf([entryOf(words[0], PlanSection.practice)]));
      final lines = <String>[];
      while (h.onScreen != null) {
        await h.tap('answer not yet');
        lines.add(h.shows(kComesBackLine)
            ? kComesBackLine
            : h.shows(kComesBackAnotherDayLine)
                ? kComesBackAnotherDayLine
                : 'none');
        await h.tap('Next');
      }
      expect(lines, [
        for (var i = 0; i < kMaxReturns; i++) kComesBackLine,
        kComesBackAnotherDayLine,
      ]);
      expect(h.shows('Done for today'), isTrue);
    });

    testWidgets('a held wrong also says the card comes back', (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
          ]));
      await h.tap('answer wrong');
      expect(h.shows(kOneMoreTry), isTrue);
      await h.tap('answer wrong');
      expect(h.onScreen, words[0].id, reason: 'the probe stays under Next');
      expect(h.shows(kComesBackLine), isTrue);
    });
  });

  group('#390: a card asked again keeps its first place number', () {
    testWidgets('a re-ask after a wrong keeps its number and the total stays',
        (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
          ]));
      expect(h.partLine, 'Practice · 1 of 2');
      await h.tap('answer not yet');
      await h.tap('Next');
      expect(h.onScreen, words[1].id);
      expect(h.partLine, 'Practice · 2 of 2');
      await h.tap('answer clear');
      await h.tap('Next');
      expect(h.onScreen, words[0].id, reason: 'the re-ask');
      expect(h.partLine, 'Practice · 1 of 2');
      await h.tap('answer not yet');
      await h.tap('Next');
      expect(h.onScreen, words[0].id, reason: 'the second return');
      expect(h.partLine, 'Practice · 1 of 2',
          reason: 'never "3 of 3", then "4 of 4"');
    });

    testWidgets(
        'after a skip the next card takes its own number, and the skipped card '
        'keeps its first one', (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
            entryOf(words[2], PlanSection.practice),
            entryOf(words[3], PlanSection.keep),
          ]));
      final seen = <String, Set<String>>{};
      void note() =>
          (seen[h.onScreen!] ??= {}).add(h.partLine ?? 'no part line');
      expect(h.partLine, 'Practice · 1 of 3');
      await h.answer('clear', note);
      await h.tap('Next');
      expect(h.onScreen, words[1].id);
      expect(h.partLine, 'Practice · 2 of 3');
      await h.answer('unscored', note);
      expect(h.shows('It comes back later in this part.'), isTrue);
      await h.tap('Next');
      expect(h.onScreen, words[2].id);
      expect(h.partLine, 'Practice · 3 of 3',
          reason: 'never the skipped card\'s "2 of 3"');
      await h.answer('clear', note);
      await h.tap('Next');
      expect(h.onScreen, words[1].id, reason: 'the skipped card returns');
      expect(h.partLine, 'Practice · 2 of 3');
      await h.answer('clear', note);
      await h.tap('Next');
      expect(h.partLine, 'Keep · 1 of 1');
      await h.answer('clear', note);
      await h.tap('Next');
      expect(h.shows('Done for today'), isTrue);
      // Each card kept one number, and no two different cards shared one.
      for (final e in seen.entries) {
        expect(e.value, hasLength(1), reason: e.key);
      }
      final numbers = [for (final v in seen.values) v.single];
      expect(numbers.toSet(), hasLength(numbers.length));
    });

    testWidgets('a resume numbers the cards already shown first',
        (tester) async {
      // Shown before the relaunch: words[0], then words[1] was skipped (moved to the end).
      final plan = planOf([
        entryOf(words[0], PlanSection.practice),
        entryOf(words[2], PlanSection.practice),
        entryOf(words[1], PlanSection.practice).copyWith(requeued: true),
      ]);
      final h = await pumpSession(tester, plan, position: 1);
      expect(h.onScreen, words[2].id);
      expect(h.partLine, 'Practice · 3 of 3');
      await h.tap('answer clear');
      await h.tap('Next');
      expect(h.onScreen, words[1].id);
      expect(h.partLine, 'Practice · 2 of 3');
    });

    test('sectionPosition numbers a fresh plan by its entries, re-asks shared',
        () {
      final plan = planOf([
        entryOf(words[0], PlanSection.newItems),
        entryOf(words[1], PlanSection.practice),
        entryOf(words[2], PlanSection.practice),
        entryOf(words[1], PlanSection.practice).copyWith(reask: true),
      ]);
      expect(sectionPosition(plan, 0), 'New · 1 of 1');
      expect(sectionPosition(plan, 1), 'Practice · 1 of 2');
      expect(sectionPosition(plan, 2), 'Practice · 2 of 2');
      expect(sectionPosition(plan, 3), 'Practice · 1 of 2');
    });
  });

  testWidgets('#391: "Not quite. One more try." does not move the probe down',
      (tester) async {
    final h = await pumpSession(
        tester,
        planOf([
          entryOf(words[0], PlanSection.practice),
          entryOf(words[1], PlanSection.practice),
        ]));
    final before = tester.getTopLeft(find.text('answer clear'));
    expect(h.shows(kOneMoreTry), isFalse);
    await h.tap('answer wrong');
    expect(h.shows(kOneMoreTry), isTrue);
    expect(h.onScreen, words[0].id);
    expect(tester.getTopLeft(find.text('answer clear')), before,
        reason: 'the choices stay under the thumb');
  });

  group('#392: the end card parts add up to its total', () {
    testWidgets('with a not counted part when the day has unscored answers',
        (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
            entryOf(words[2], PlanSection.practice),
          ]));
      // words[0]: skip, then right on its return. words[1]: Not yet, then right on its
      // return. words[2]: right.
      final grades = <String, List<String>>{
        words[0].id: ['unscored', 'clear'],
        words[1].id: ['not yet', 'clear'],
        words[2].id: ['clear'],
      };
      while (h.onScreen != null) {
        await h.tap('answer ${grades[h.onScreen!]!.removeAt(0)}');
        await h.tap('Next');
      }
      expect(h.shows('Done for today'), isTrue);
      const line =
          '5 answered · 3 right · 0 with help · 1 missed · 1 not counted';
      expect(h.shows(line), isTrue);
      final parts = RegExp(r'(\d+)')
          .allMatches(line)
          .map((m) => int.parse(m.group(1)!))
          .toList();
      expect(parts.skip(1).fold<int>(0, (s, n) => s + n), parts.first);
    });

    testWidgets('with no not counted part when every answer was scored',
        (tester) async {
      final h = await pumpSession(
          tester,
          planOf([
            entryOf(words[0], PlanSection.practice),
            entryOf(words[1], PlanSection.practice),
          ]));
      await h.tap('answer clear');
      await h.tap('Next');
      await h.tap('answer clear');
      await h.tap('Next');
      expect(h.shows('2 answered · 2 right · 0 with help · 0 missed'), isTrue);
      expect(find.textContaining('not counted'), findsNothing);
    });
  });
}

extension on Harness {
  /// Notes the card on screen with [note], then answers it with [grade].
  Future<void> answer(String grade, void Function() note) async {
    note();
    await tap('answer $grade');
  }
}
