// The session layout and the live tree panel (plan 2026-12-16-lessons-and-learning-tree,
// Task 9, End state 6, D12, PIN-12).
//
// At the breakpoint and up, the tree panel sits beside the phone-width session and updates
// after each answer: the item's leaf fills, the gain shows and the "now" mark sits on the
// try's item and leaf. The test reads `kWideLayoutBreakpoint` and covers 1000 px and 1280 px.
// Below the breakpoint, the panel is hidden and the tree button opens it as a sheet. Both the
// lesson session (`LessonSessionScreen`) and daily practice (`SessionWidget`) use the layout.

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
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show kSecondsPerTry;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart' show FormatTickDots;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/session_layout.dart';
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

class _Item implements ItemDefLike {
  const _Item(this.id, this.formats);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 2;
  @override
  bool get hasProductionProbe => true;
  @override
  int get probeCount => 2;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  final Set<AttemptFormat> formats;
}

const _cat = _Item('w1', {AttemptFormat.pick, AttemptFormat.hear});
const _dog = _Item('w2', {AttemptFormat.pick, AttemptFormat.hear});

ItemDefLike? _lookup(String id) => switch (id) {
      'w1' => _cat,
      'w2' => _dog,
      _ => null,
    };

const _w1 = LessonItem(
    id: 'w1', kind: LessonItemKind.word, label: 'ねこ', kana: 'ねこ', en: 'cat');
const _w2 = LessonItem(
    id: 'w2', kind: LessonItemKind.word, label: 'いぬ', kana: 'いぬ', en: 'dog');

const _newCard = LessonTry(
  kind: TryKind.newCard,
  itemId: 'w1',
  format: null,
  prompt: 'ねこ',
  answer: 'ねこ',
  en: 'cat',
);
const _pickCat = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w1',
  format: AttemptFormat.pick,
  prompt: 'ねこ',
  answer: 'cat',
  choices: ['cat', 'dog'],
  choiceMode: ChoiceMode.english,
);
const _pickDog = LessonTry(
  kind: TryKind.pickMeaning,
  itemId: 'w2',
  format: AttemptFormat.pick,
  prompt: 'いぬ',
  answer: 'dog',
  choices: ['dog', 'cat'],
  choiceMode: ChoiceMode.english,
);

const _tries = [_newCard, _pickCat, _pickDog];

final _lesson = Lesson(
  sheetId: 'L01',
  number: 1,
  items: const [_w1, _w2],
  tries: _tries,
  minutes: _tries.length * kSecondsPerTry / 60,
);

final _sheet =
    LessonSheet(id: 'L01', number: 1, title: 'Test sheet', lessons: [_lesson]);

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

Future<void> _size(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<JpStore> _pumpLesson(WidgetTester tester, double width) async {
  await _size(tester, width);
  final store = JpStoreMemory(clock: () => _now);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: LessonSessionScreen(
        lesson: _lesson,
        sheet: _sheet,
        store: store,
        lookup: _lookup,
        clock: FixedClock(_now),
        sessionId: 'layout-test',
        speak: (_) async => null,
        picture: (context, file) => Text('[$file]'),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

/// The ticks the panel draws on [itemId]'s leaf in [format], now or not.
int _leafTicks(WidgetTester tester, String itemId, AttemptFormat format) {
  final leaf = find.byWidgetPredicate((w) =>
      w.key == ValueKey('tree-leaf $itemId ${format.name}') ||
      w.key == ValueKey('tree-now-leaf $itemId ${format.name}'));
  expect(leaf, findsOneWidget, reason: 'the $format leaf of $itemId');
  return tester
      .widget<FormatTickDots>(
          find.descendant(of: leaf, matching: find.byType(FormatTickDots)))
      .ticks;
}

double _pillFill(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('tree-panel-pill-fill')))
    .value!;

// --- daily practice ---------------------------------------------------------------------

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int _today = 300;

DateTime _at(int day) => dayStart(day).add(const Duration(hours: 6));

DayPlan _plan(List<ItemDef> items) => DayPlan(
      day: _today,
      builtAtUtc: _at(_today).toUtc(),
      entries: [
        for (final i in items)
          QueueEntry(
              itemId: i.id,
              kind: i.kind,
              section: PlanSection.practice,
              costSeconds: 10,
              wasDue: true,
              lesson: i.lesson),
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

/// A probe that shows its item and hands on a clear on its first scored probe.
Widget _clearProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  return TextButton(
    key: ValueKey('clear ${r.item.id}'),
    onPressed: () => r.onAnswer(DrillAnswer(
        itemId: r.item.id,
        probeId: probe.id,
        template: probe.template,
        production: probe.production,
        selfGraded: probe.selfGraded,
        grade: Grade.clear)),
    child: Text('probe ${r.item.id}'),
  );
}

Future<JpStoreMemory> _pumpPractice(
    WidgetTester tester, double width, DayPlan plan) async {
  await _size(tester, width);
  final store = JpStoreMemory();
  await store.putDay(DayRecord(day: _today, plan: plan.encode(), position: 0));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        plan: plan,
        store: store,
        clock: FixedClock(_at(_today)),
        catalog: _catalog,
        probeBuilder: _clearProbe,
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
  return store;
}

void main() {
  setUpAll(holdHttpRequests);

  test(
      'the breakpoint sits in the 900 to 1100 px band, and 1000 and 1280 px are wide',
      () {
    expect(kWideLayoutBreakpoint, inInclusiveRange(900, 1100));
    expect(kWideLayoutBreakpoint, lessThanOrEqualTo(1000));
    expect(isWideLayout(1000), isTrue);
    expect(isWideLayout(1280), isTrue);
    expect(isWideLayout(kWideLayoutBreakpoint), isTrue);
    expect(isWideLayout(kWideLayoutBreakpoint - 1), isFalse);
  });

  for (final width in [1000.0, 1280.0]) {
    testWidgets(
        'at $width px the tree panel sits beside the phone-width lesson and grows after '
        'each answer', (tester) async {
      expect(width, greaterThanOrEqualTo(kWideLayoutBreakpoint));
      final store = await _pumpLesson(tester, width);

      // Beside, not under: the panel starts right of the session column.
      final panel = find.byKey(const ValueKey('tree-panel'));
      final column = find.byKey(const ValueKey('session-column'));
      expect(panel, findsOneWidget);
      expect(find.byKey(const ValueKey('tree-button')), findsNothing);
      expect(tester.getSize(column).width, kSessionPhoneWidth);
      expect(tester.getTopLeft(panel).dx,
          greaterThanOrEqualTo(tester.getTopRight(column).dx));
      expect(tester.getSize(panel).width, lessThanOrEqualTo(kTreePanelWidth));

      // The pill, the items as seeds, the new card's item marked now with no leaf.
      expect(find.byKey(const ValueKey('tree-panel-pill')), findsOneWidget);
      expect(find.text('Test sheet · Lesson 1'), findsOneWidget);
      expect(_pillFill(tester), 0);
      expect(find.byKey(const ValueKey('tree-stage w1 seed')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w1')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w2')), findsNothing);
      expect(find.byKey(const ValueKey('tree-no-gains')), findsOneWidget);

      // The pick try: the now mark moves onto the pick leaf.
      await _tap(tester, const ValueKey('lesson-next'));
      expect(
          find.byKey(const ValueKey('tree-now-leaf w1 pick')), findsOneWidget);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 0);

      // A right answer fills the leaf, grows the stage, fills the pill and shows the gain.
      await _tap(tester, const ValueKey('choice cat'));
      final state = await tester.runAsync(() => store.mastery('w1'));
      expect(state, isNotNull);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick),
          itemGrowthOf('w1', state, _cat.formats).leaves.first.have);
      expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 1);
      expect(
          find.byKey(const ValueKey('tree-stage w1 leaves')), findsOneWidget);
      expect(_pillFill(tester), greaterThan(0));
      expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);
      expect(
          (tester.widget<Text>(find.byKey(const ValueKey('tree-gain 0')))).data,
          startsWith('ねこ · '));

      // The next try moves the now mark to its item; a wrong answer grows nothing.
      await _tap(tester, const ValueKey('lesson-next'));
      expect(find.byKey(const ValueKey('tree-now w2')), findsOneWidget);
      expect(find.byKey(const ValueKey('tree-now w1')), findsNothing);
      expect(
          find.byKey(const ValueKey('tree-now-leaf w2 pick')), findsOneWidget);
      await _tap(tester, const ValueKey('choice cat'));
      expect(_leafTicks(tester, 'w2', AttemptFormat.pick), 0);
      expect(find.byKey(const ValueKey('tree-gain 1')), findsNothing);
    });
  }

  testWidgets(
      'below the breakpoint the panel is hidden, and the tree button opens it as a sheet '
      '(PIN-12)', (tester) async {
    await _pumpLesson(tester, 400);
    expect(isWideLayout(400), isFalse);
    expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
    expect(find.byKey(const ValueKey('tree-button')), findsOneWidget);
    expect(find.text(kTreeButtonLabel), findsOneWidget);

    // Answer the pick, then open the sheet: it shows the grown leaf and the gain.
    await _tap(tester, const ValueKey('lesson-next'));
    await _tap(tester, const ValueKey('choice cat'));
    await _tap(tester, const ValueKey('tree-button'));
    expect(find.byKey(const ValueKey('tree-panel')), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byKey(const ValueKey('tree-now-leaf w1 pick')), findsOneWidget);
    expect(_leafTicks(tester, 'w1', AttemptFormat.pick), 1);
    expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);
  });

  testWidgets('just below the breakpoint the layout is the phone one',
      (tester) async {
    await _pumpLesson(tester, kWideLayoutBreakpoint - 1);
    expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
    expect(find.byKey(const ValueKey('tree-button')), findsOneWidget);
  });

  group('daily practice', () {
    final words = _catalog.ofKind(ItemKind.word);

    for (final width in [1000.0, 1280.0]) {
      testWidgets(
          'at $width px the panel sits beside practice, marks the card now and grows '
          'after each answer', (tester) async {
        final plan = _plan([words[0], words[1]]);
        final store = await _pumpPractice(tester, width, plan);
        final panel = find.byKey(const ValueKey('tree-panel'));
        expect(panel, findsOneWidget);
        expect(find.byKey(const ValueKey('tree-button')), findsNothing);
        expect(
            tester.getTopLeft(panel).dx,
            greaterThanOrEqualTo(tester
                .getTopRight(find.byKey(const ValueKey('session-column')))
                .dx));
        // Practice spans many lessons, so it shows no lesson pill.
        expect(find.byKey(const ValueKey('tree-panel-pill')), findsNothing);
        for (final w in [words[0], words[1]]) {
          expect(find.byKey(ValueKey('tree-item ${w.id}')), findsOneWidget);
        }
        expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsOneWidget);

        final before = await tester.runAsync(() => store.mastery(words[0].id));
        await tester.tap(find.byKey(ValueKey('clear ${words[0].id}')));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final after = await tester.runAsync(() => store.mastery(words[0].id));
        final growth = itemGrowthOf(words[0].id, after, words[0].formats);
        for (final leaf in growth.leaves) {
          expect(_leafTicks(tester, words[0].id, leaf.format), leaf.have,
              reason: 'the ${leaf.format} leaf reads the stored state');
        }
        // The first clear moves the word: its leaves hold a tick and the gain shows.
        final progress = answerProgressOf(
            before ?? MasteryState.initial(words[0].id), after!);
        expect(progress, isNotNull);
        expect(growth.ticks, greaterThan(0));
        expect(find.byKey(const ValueKey('tree-gain 0')), findsOneWidget);

        await tester.tap(find.text('Next'));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        expect(find.byKey(ValueKey('tree-now ${words[1].id}')), findsOneWidget);
        expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsNothing);
      });
    }

    testWidgets(
        'on a phone practice shows the tree button, which opens the panel',
        (tester) async {
      await _pumpPractice(tester, 400, _plan([words[0]]));
      expect(find.byKey(const ValueKey('tree-panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tree-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tree-panel')), findsOneWidget);
      expect(find.byKey(ValueKey('tree-item ${words[0].id}')), findsOneWidget);
      expect(find.byKey(ValueKey('tree-now ${words[0].id}')), findsOneWidget);
    });
  });

  test('the panel keeps the newest gains first, at most kTreePanelGains', () {
    final c = TreePanelController(const TreePanelData());
    for (var i = 1; i <= kTreePanelGains + 1; i++) {
      c.addGain(
          TreePanelGain(label: 'item $i', progress: AnswerProgress.check(i)));
    }
    expect(c.value.gains.length, kTreePanelGains);
    expect(c.value.gains.first.label, 'item ${kTreePanelGains + 1}');
    c.dispose();
  });
}
