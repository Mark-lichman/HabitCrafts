// The daily practice's gain line and header (plan 2026-12-16-sheet-upload-and-extraction,
// Task 12; #486, #489).
//
// A right answer in a format that is already full adds no tick the learner sees. The fold
// still keeps the credit, so the session reads `countedProgressOf` (item_detail_widget.dart),
// the same rule the item page's History and Practice now read. The verdict card and the tree
// panel's newest gains then show no "+1" line for it. A right answer that fills a format
// still shows its +1 on both.
//
// The practice header (the probe card's state pill) lists the formats in Task 11's one order,
// `kBoardFormatOrder`, as the item page and the tree panel do.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/probe_widgets.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/right_answer.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart'
    show kBoardFormatOrder;
import 'package:habit_craft/quiet_room/tree/session_layout.dart'
    show kWideLayoutBreakpoint;

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// A course word with every format, so the pill lists all four.
ItemDef _word() => _catalog
    .ofKind(ItemKind.word)
    .firstWhere((i) => i.formats.length == AttemptFormat.values.length);

const int _today = 300;

DateTime _at(int day) => dayStart(day).add(const Duration(hours: 6));

ProbeDef _probeIn(ItemDef item, AttemptFormat format) =>
    item.scoredProbes.firstWhere((p) => formatOfTemplate(p.template) == format);

Attempt _rightPick(ItemDef item, int day) {
  final p = _probeIn(item, AttemptFormat.pick);
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: _at(day).toUtc(),
    localDay: day,
    grade: Grade.clear,
    rating: fsrsRatingFor(Grade.clear),
    hintLevel: 0,
    wasDue: true,
    source: Source.review,
    sessionId: 'earlier',
  );
}

DayPlan _planOf(ItemDef item) => DayPlan(
      day: _today,
      builtAtUtc: _at(_today).toUtc(),
      entries: [
        QueueEntry(
            itemId: item.id,
            kind: item.kind,
            section: PlanSection.practice,
            costSeconds: 10,
            wasDue: true,
            lesson: item.lesson),
      ],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.none,
      stretchOffer: false,
      stretchEntries: const [],
      catchUpOffer: false,
      catchUpEntries: const [],
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
}

/// Pumps the daily practice over one entry for [item], wide enough to show the tree panel,
/// with a probe that answers its pick card right, and taps it.
Future<void> _answerPickRight(
    WidgetTester tester, JpStoreMemory store, ItemDef item) async {
  tester.view.physicalSize = const Size(kWideLayoutBreakpoint + 400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final plan = _planOf(item);
  await store.putDay(DayRecord(day: _today, plan: plan.encode(), position: 0));
  final pick = _probeIn(item, AttemptFormat.pick);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        plan: plan,
        store: store,
        clock: FixedClock(_at(_today)),
        catalog: _catalog,
        probeBuilder: (context, r) => TextButton(
            onPressed: () => r.onAnswer(DrillAnswer(
                itemId: item.id,
                probeId: pick.id,
                template: pick.template,
                production: pick.production,
                selfGraded: pick.selfGraded,
                grade: Grade.clear,
                hintLevel: 0)),
            child: const Text('answer pick right')),
      ),
    ),
  ));
  await _settle(tester);
  final button = find.text('answer pick right');
  expect(button, findsOneWidget);
  await tester.tap(button);
  await _settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);

  group('a right answer in a full format shows no +1 line (#486)', () {
    testWidgets(
        'the verdict card and the tree panel show no +1 toward Learning for a right pick '
        'in a full pick format', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      await store.recordAnswer(_rightPick(word, _today - 3),
          item: word, scheduler: const FsrsScheduler());
      expect((await store.mastery(word.id))!.ticks(AttemptFormat.pick),
          kFormatCreditsNeeded[AttemptFormat.pick],
          reason: 'the pick format is full before the answer');

      await _answerPickRight(tester, store, word);

      final written = (await store.attempts(itemId: word.id)).last;
      expect(written.localDay, _today);
      expect(written.grade, Grade.clear);
      expect(find.text(kRightTitle), findsOneWidget,
          reason: 'the right answer still gets its cheer');
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
      expect(find.textContaining(kTowardLearning), findsNothing,
          reason: 'neither the card nor the newest gains say +1');
      expect(find.textContaining('+1'), findsNothing);
    });

    testWidgets(
        'the right pick that fills the pick format still shows its +1 on the card and '
        'in the tree panel', (tester) async {
      final store = JpStoreMemory();
      final word = _word();

      await _answerPickRight(tester, store, word);

      expect((await store.mastery(word.id))!.ticks(AttemptFormat.pick), 1);
      expect(find.byKey(const ValueKey('progress-gain')), findsOneWidget);
      final gain = '$kTowardLearning · ${kFormatNames[AttemptFormat.pick]}';
      expect(find.text(gain), findsOneWidget, reason: 'the verdict card');
      expect(find.textContaining(gain), findsNWidgets(2),
          reason: 'the card and the tree panel newest gains');
    });
  });

  group('the practice header reads the one format order (#489)', () {
    final all = AttemptFormat.values.toSet();
    final order = [for (final f in kBoardFormatOrder) kFormatNames[f]!];

    test('the state pill lists the formats in kBoardFormatOrder', () {
      final label =
          probeStateLabel(const MasteryState.initial('x'), formats: all);
      final names = [
        for (final part in label.split(' · ')) part.split(' ').first
      ];
      expect(names, order);
      expect(
          names, isNot([for (final f in AttemptFormat.values) kFormatNames[f]]),
          reason: 'not the enum order the header used before');
      expect(label, 'Write ○○○ · Say ○○○ · Hear ○○○ · Pick ○');
    });

    test('a format the item lacks drops out and the rest keep the order', () {
      expect(
          probeStateLabel(const MasteryState.initial('x'),
              formats: {AttemptFormat.pick, AttemptFormat.write}),
          'Write ○○○ · Pick ○');
    });

    testWidgets('the pill on a probe card draws that order', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ProbeStatePill(
                  state: const MasteryState.initial('x'), formats: all))));
      expect(
          find.text('Write ○○○ · Say ○○○ · Hear ○○○ · Pick ○'), findsOneWidget);
    });
  });
}
