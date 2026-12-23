// The item page drawn from board LTItem, redrawn as a tree under D21 (plan
// 2026-12-16-sheet-upload-and-extraction, Task 11; #486, #487, #489, #494).
//
// The page draws the item's tree: Mastered at the top, Check 1 to 3 with their windows from
// kCheckWindows, Left Learning, the format pills with their dots in kBoardFormatOrder, and the
// seed with its lesson and date. A status band names the stage, and the heading chip and the
// tree name the same one. A play button says a Japanese title, or a table row's row text
// alone, and a text with no Japanese draws none. Still to do and History sit below the tree, and History labels an answer that
// added no tick as not counted. Rule numbers come from the code's constants, never from
// literals.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/lesson_label.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show stageIcon, stageName;
import 'package:habit_craft/quiet_room/progress_dots_info.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';
import 'package:habit_craft/quiet_room/tree/item_tree_widget.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final _catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// A course word with every format and a lesson, so every pill and the seed's lesson show.
ItemDef _word() => _catalog.ofKind(ItemKind.word).firstWhere(
    (i) => i.lesson != null && i.formats.length == AttemptFormat.values.length);

const int _today = 300;

DateTime _at(int day) => dayStart(day).add(const Duration(hours: 6));

Attempt _answer(ItemDef item, int day, Grade grade, {ProbeDef? probe}) {
  final p = probe ?? item.scoredProbes.first;
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: _at(day).toUtc(),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: grade == Grade.hinted ? 1 : 0,
    wasDue: true,
    source: Source.review,
    sessionId: 'test',
  );
}

ProbeDef _probeIn(ItemDef item, AttemptFormat format) =>
    item.scoredProbes.firstWhere((p) => formatOfTemplate(p.template) == format);

/// The right answers that finish Learning, each format's credits on days [from] onward.
List<Attempt> _learnAll(ItemDef item, int from) => [
      for (final f in AttemptFormat.values)
        if (item.formats.contains(f))
          for (var k = 0; k < kFormatCreditsNeeded[f]!; k++)
            _answer(item, from + k, Grade.clear, probe: _probeIn(item, f)),
    ];

Future<void> _record(JpStore store, Attempt a) => store.recordAnswer(a,
    item: _catalog.byId(a.itemId), scheduler: const FsrsScheduler());

Widget _noProbe(BuildContext context, SessionProbeRequest r) =>
    const SizedBox.shrink();

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<List<String>> _pump(WidgetTester tester, JpStore store, ItemDef item,
    {Brightness brightness = Brightness.light}) async {
  tester.view.physicalSize = const Size(1000, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final said = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: ItemDetailWidget(
      itemId: item.id,
      store: store,
      catalog: _catalog,
      clock: FixedClock(_at(_today)),
      probeBuilder: _noProbe,
      speak: (text) async {
        said.add(text);
        return null;
      },
    ),
  ));
  await _settle(tester);
  return said;
}

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;
double _left(WidgetTester tester, Finder f) => tester.getTopLeft(f).dx;

Finder _stage(ItemStage s) => find.byKey(ValueKey('item-tree-stage ${s.name}'));

Finder _nowOn(ItemStage s) => find.descendant(
    of: _stage(s), matching: find.byKey(const ValueKey('item-tree-now')));

String _chipText(WidgetTester tester) => tester
    .widget<Text>(find.descendant(
        of: find.byKey(const ValueKey('item-stage-chip')),
        matching: find.byType(Text)))
    .data!;

String _bandText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('item-state'))).data!;

/// The flower words D21 retires from the screen, in any case.
final _flower = RegExp(
    r'\b(leaves|bud|buds|petal|petals|blossom|blossoms|'
    r'garden|flower)\b',
    caseSensitive: false);

/// Every text on screen that names a flower stage.
List<String> _flowerTexts(WidgetTester tester) => [
      for (final w in tester.widgetList<Text>(find.byType(Text)))
        if (w.data != null && _flower.hasMatch(w.data!)) w.data!,
    ];

/// Checks the board's tree on the page: Mastered at the top, then Check 3 down to Check 1,
/// Left Learning, the pills and the seed at the bottom.
void _expectTreeOrder(WidgetTester tester) {
  final order = [
    _stage(ItemStage.blossom),
    find.byKey(const ValueKey('item-tree-check 3')),
    find.byKey(const ValueKey('item-tree-check 2')),
    find.byKey(const ValueKey('item-tree-check 1')),
    _stage(ItemStage.bud),
    _stage(ItemStage.leaves),
    _stage(ItemStage.seed),
  ];
  for (var i = 1; i < order.length; i++) {
    expect(_top(tester, order[i]), greaterThan(_top(tester, order[i - 1])),
        reason: 'row $i sits below row ${i - 1}');
  }
}

void main() {
  setUpAll(holdHttpRequests);

  group('one format order (#489)', () {
    test('inBoardOrder sorts any formats by kBoardFormatOrder', () {
      expect(inBoardOrder(AttemptFormat.values), kBoardFormatOrder);
      expect(inBoardOrder(AttemptFormat.values.reversed), kBoardFormatOrder);
      expect(inBoardOrder({AttemptFormat.pick, AttemptFormat.say}), [
        for (final f in kBoardFormatOrder)
          if (f == AttemptFormat.pick || f == AttemptFormat.say) f
      ]);
      expect(kBoardFormatOrder.toSet(), AttemptFormat.values.toSet(),
          reason: 'the order names every format once');
      expect(kBoardFormatOrder, hasLength(AttemptFormat.values.length));
    });

    testWidgets(
        'the dots card and the item tree draw the formats in that order',
        (tester) async {
      final growth = itemGrowthOf('w1', null, AttemptFormat.values.toSet());
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              const ProgressDotsInfoCard(),
              ItemTreeWidget(growth: growth),
            ]),
          ),
        ),
      ));
      // The card's row lays the formats out left to right.
      final card = find.byKey(const ValueKey('progress-dots-card'));
      final cardDots = [
        for (final f in kBoardFormatOrder)
          find.descendant(
              of: card,
              matching: find.byWidgetPredicate(
                  (w) => w is FormatTickDots && w.format == f)),
      ];
      for (var i = 1; i < cardDots.length; i++) {
        expect(_left(tester, cardDots[i]),
            greaterThan(_left(tester, cardDots[i - 1])),
            reason: '${kBoardFormatOrder[i].name} after '
                '${kBoardFormatOrder[i - 1].name} on the card');
      }
      // The tree's pills follow the same order, read as a line.
      final pills = [
        for (final f in kBoardFormatOrder)
          find.byKey(ValueKey('item-tree-leaf ${f.name}')),
      ];
      Offset at(Finder f) => tester.getTopLeft(f);
      for (var i = 1; i < pills.length; i++) {
        final a = at(pills[i - 1]), b = at(pills[i]);
        expect(b.dy > a.dy || (b.dy == a.dy && b.dx > a.dx), isTrue,
            reason: '${kBoardFormatOrder[i].name} after '
                '${kBoardFormatOrder[i - 1].name} in the tree');
      }
    });
  });

  group('D21 stage names and icons', () {
    test('stageName reads the tree words, and each stage has its own icon', () {
      expect([for (final s in ItemStage.values) stageName(s)],
          ['Seed', 'Sapling', 'Young tree', 'Fruit', 'Full tree']);
      expect({for (final s in ItemStage.values) stageIcon(s)},
          hasLength(ItemStage.values.length));
      expect(stageIcon(ItemStage.blossom), isNot(Icons.local_florist));
      expect(stageIcon(ItemStage.petals), isNot(Icons.local_florist_outlined));
    });
  });

  group('History counts only an answer that added a tick (#486)', () {
    test('a right answer in a full format reads not counted', () {
      final word = _word();
      final pick = _probeIn(word, AttemptFormat.pick);
      expect(kFormatCreditsNeeded[AttemptFormat.pick], 1,
          reason: 'one right pick fills the pick format');
      final d = itemDetailOf(word, [
        _answer(word, _today - 3, Grade.clear, probe: pick),
        _answer(word, _today - 2, Grade.clear, probe: pick),
      ]);
      // Newest first: the second pick found the format full.
      expect([for (final r in d.history) r.counted], [false, true]);
      expect(d.state.ticks(AttemptFormat.pick), 2,
          reason: 'the fold keeps the credit, the page counts no tick');
    });

    testWidgets('the page labels that answer not counted', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      final pick = _probeIn(word, AttemptFormat.pick);
      await _record(store, _answer(word, _today - 3, Grade.clear, probe: pick));
      await _record(store, _answer(word, _today - 2, Grade.clear, probe: pick));
      await _pump(tester, store, word);
      expect(find.text('not counted'), findsOneWidget);
      expect(find.text('counted'), findsOneWidget);
    });

    /// Practice now over [word] on [day], with a probe that answers its pick card right.
    Future<void> practicePick(
        WidgetTester tester, JpStore store, ItemDef word, int day) async {
      final pick = _probeIn(word, AttemptFormat.pick);
      tester.view.physicalSize = const Size(1000, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PracticeSessionWidget(
            items: [word],
            store: store,
            catalog: _catalog,
            clock: FixedClock(_at(day)),
            probeBuilder: (context, r) => TextButton(
                onPressed: () => r.onAnswer(DrillAnswer(
                    itemId: word.id,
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
      await tester.tap(find.text('answer pick right'));
      await _settle(tester);
    }

    testWidgets(
        'Practice now on a due item shows no +1 for a right pick in a full pick format, '
        'and History reads that answer not counted', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      final pick = _probeIn(word, AttemptFormat.pick);
      await _record(store, _answer(word, _today - 3, Grade.clear, probe: pick));
      expect((await store.mastery(word.id))!.ticks(AttemptFormat.pick),
          kFormatCreditsNeeded[AttemptFormat.pick],
          reason: 'the pick format is full before the practice answer');
      final due = (await store.srs(word.id))!.dueDay;
      final day = due > _today ? due : _today;

      await practicePick(tester, store, word, day);
      final written = (await store.attempts(itemId: word.id)).last;
      expect(written.source, Source.review,
          reason: 'a due item, so the answer is a review');
      expect(written.grade, Grade.clear);
      expect(find.byKey(const ValueKey('right-answer-check')), findsOneWidget);
      expect(find.byKey(const ValueKey('progress-gain')), findsNothing);
      // The fold's own read of the same attempts: the row for that answer is not counted.
      final d = itemDetailOf(word, await store.attempts(itemId: word.id));
      expect(d.history.first.attempt.localDay, day);
      expect(d.history.first.counted, isFalse);
    });

    testWidgets(
        'Practice now on a due item shows the +1 for the right pick that fills the pick '
        'format, and History reads that answer counted', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      await store.appendSeed(word.id, _today, atUtc: _at(_today - 1).toUtc());

      await practicePick(tester, store, word, _today);
      final written = (await store.attempts(itemId: word.id)).single;
      expect(written.source, Source.review);
      expect(find.byKey(const ValueKey('right-answer-check')), findsOneWidget);
      expect(find.byKey(const ValueKey('progress-gain')), findsOneWidget);
      final d = itemDetailOf(word, await store.attempts(itemId: word.id));
      expect(d.history.single.counted, isTrue);
    });
  });

  group('the heading chip, the band and the tree name one stage (#487)', () {
    testWidgets('a never-answered item reads Seed everywhere', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      await _pump(tester, store, word);
      expect(_chipText(tester), stageName(ItemStage.seed));
      expect(_nowOn(ItemStage.seed), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-now')), findsOneWidget);
      expect(_bandText(tester), kSeedNotMetLine);
      for (final stale in ['New', 'Learning']) {
        expect(find.text(stale), findsNothing, reason: stale);
      }
      expect(find.byType(StateChip), findsNothing,
          reason: 'the page names its stage in one chip');
    });
  });

  group('the item page draws board LTItem (#494)', () {
    testWidgets('an item at Sapling (ItemStage.leaves)', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      const first = _today - 12;
      await _record(
          store,
          _answer(word, first, Grade.clear,
              probe: _probeIn(word, AttemptFormat.pick)));
      await _record(
          store,
          _answer(word, _today - 5, Grade.clear,
              probe: _probeIn(word, AttemptFormat.write)));
      final said = await _pump(tester, store, word);

      final growth =
          itemGrowthOf(word.id, await store.mastery(word.id), word.formats);
      expect(growth.stage, ItemStage.leaves);

      // The status band and the chip name one stage.
      expect(_chipText(tester), 'Sapling');
      expect(_bandText(tester),
          'Learning, ${growth.ticks} of ${growth.need} ticks');
      expect(_bandText(tester), statusBandLine(growth));
      final chipIcon = tester.widget<Icon>(find.descendant(
          of: find.byKey(const ValueKey('item-stage-chip')),
          matching: find.byType(Icon)));
      expect(chipIcon.icon, stageIcon(ItemStage.leaves));
      expect(_nowOn(ItemStage.leaves), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-now')), findsOneWidget);

      // The tree, Mastered at the top and the seed at the bottom.
      _expectTreeOrder(tester);
      // One pill per format with its dots, in kBoardFormatOrder.
      for (final f in kBoardFormatOrder) {
        final pill = find.byKey(ValueKey('item-tree-leaf ${f.name}'));
        expect(pill, findsOneWidget, reason: f.name);
        expect(
            find.descendant(
                of: pill,
                matching: find.byWidgetPredicate(
                    (w) => w is FormatTickDots && w.format == f && !w.lacks)),
            findsOneWidget,
            reason: '${f.name} draws its dots');
      }
      final pick = tester.widget<FormatTickDots>(find.descendant(
          of: find.byKey(const ValueKey('item-tree-leaf pick')),
          matching: find.byType(FormatTickDots)));
      expect(pick.ticks, 1);
      // Check 1 to 3, each with its window from kCheckWindows, none passed yet.
      for (var i = 0; i < kCheckWindows.length; i++) {
        final row = find.byKey(ValueKey('item-tree-check ${i + 1}'));
        expect(row, findsOneWidget);
        expect(
            find.descendant(of: row, matching: find.text(checkWindowLine(i))),
            findsOneWidget);
        expect(
            checkWindowLine(i),
            contains(
                '${kCheckWindows[i].min} to ${kCheckWindows[i].max} days'));
        expect(
            find.descendant(
                of: row,
                matching:
                    find.byKey(ValueKey('item-tree-check-ahead ${i + 1}'))),
            findsOneWidget);
      }
      // The seed's lesson and the day it was met.
      final seedLine = itemSeedLine(
          growth: growth,
          lesson: lessonLabel(word.lesson!),
          metOn: dateOfDay(first));
      expect(seedLine, contains(lessonLabel(word.lesson!)));
      expect(seedLine, contains(DateFormat('MMM d').format(dateOfDay(first))));
      expect(
          find.descendant(
              of: _stage(ItemStage.seed), matching: find.text(seedLine)),
          findsOneWidget);

      // The play button says the item.
      final play = find.byKey(const ValueKey('item-play'));
      expect(play, findsOneWidget);
      await tester.tap(play);
      await _settle(tester);
      expect(said, [word.title]);

      // Still to do and History sit below the tree.
      final tree = find.byKey(const ValueKey('item-tree'));
      final treeBottom = tester.getBottomLeft(tree).dy;
      expect(_top(tester, find.text('Still to do')), greaterThan(treeBottom));
      expect(_top(tester, find.text('History')), greaterThan(treeBottom));
      expect(_flowerTexts(tester), isEmpty);
    });

    testWidgets('an item at Fruit (ItemStage.petals)', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      const from = _today - 40;
      final learning = _learnAll(word, from);
      for (final a in learning) {
        await _record(store, a);
      }
      final left =
          learning.map((a) => a.localDay).reduce((a, b) => a > b ? a : b);
      await _record(
          store,
          _answer(word, left + kCheckWindows[0].min, Grade.clear,
              probe: _probeIn(word, AttemptFormat.write)));
      final state = (await store.mastery(word.id))!;
      expect([state.status, state.checks], [MasteryStatus.waiting, 1],
          reason: 'the fixture passes check 1');
      await _pump(tester, store, word);

      final growth = itemGrowthOf(word.id, state, word.formats);
      expect(growth.stage, ItemStage.petals);
      expect(_chipText(tester), 'Fruit');
      expect(_bandText(tester), statusBandLine(growth));
      expect(_bandText(tester), contains('1 of $kChecksToMaster'));
      expect(_nowOn(ItemStage.petals), findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-now')), findsOneWidget);
      _expectTreeOrder(tester);
      // Check 1 passed, checks 2 and 3 still to come.
      expect(find.byKey(const ValueKey('item-tree-check-passed 1')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-check-ahead 2')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('item-tree-check-ahead 3')),
          findsOneWidget);
      // Every pill is full past Learning.
      for (final f in kBoardFormatOrder) {
        final dots = tester.widget<FormatTickDots>(find.descendant(
            of: find.byKey(ValueKey('item-tree-leaf ${f.name}')),
            matching: find.byType(FormatTickDots)));
        expect(dots.ticks, kFormatCreditsNeeded[f], reason: f.name);
      }
      // The seed names its lesson and the day it was met.
      expect(
          find.descendant(
              of: _stage(ItemStage.seed),
              matching: find.text(itemSeedLine(
                  growth: growth,
                  lesson: lessonLabel(word.lesson!),
                  metOn: dateOfDay(from)))),
          findsOneWidget);
      expect(find.byKey(const ValueKey('item-play')), findsOneWidget);
      final treeBottom =
          tester.getBottomLeft(find.byKey(const ValueKey('item-tree'))).dy;
      expect(_top(tester, find.text('Still to do')), greaterThan(treeBottom));
      expect(_top(tester, find.text('History')), greaterThan(treeBottom));
      expect(_flowerTexts(tester), isEmpty);
    });

    /// Records [word] up to Mastered from day [from]: Learning, then one right write answer at
    /// the first day of each check window. Returns the day of the last check.
    Future<int> masterFrom(JpStore store, ItemDef word, int from) async {
      final learning = _learnAll(word, from);
      for (final a in learning) {
        await _record(store, a);
      }
      var day = learning.map((a) => a.localDay).reduce((a, b) => a > b ? a : b);
      for (final w in kCheckWindows) {
        day += w.min;
        await _record(
            store,
            _answer(word, day, Grade.clear,
                probe: _probeIn(word, AttemptFormat.write)));
      }
      final m = (await store.mastery(word.id))!;
      expect([m.status, m.checks], [MasteryStatus.mastered, kChecksToMaster],
          reason: 'the fixture must reach Mastered');
      return day;
    }

    Finder passedMark(int n) =>
        find.byKey(ValueKey('item-tree-check-passed $n'));
    Finder aheadMark(int n) => find.byKey(ValueKey('item-tree-check-ahead $n'));

    /// The line under the Fruit row's name.
    Finder fruitLine(String line) => find.descendant(
        of: _stage(ItemStage.petals), matching: find.text(line));

    testWidgets(
        'a Mastered item whose checks a miss reset draws no check passed, as its band '
        'counts (#487)', (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      final last = await masterFrom(store, word, _today - 60);
      await _record(
          store,
          _answer(word, last + 3, Grade.wrong,
              probe: _probeIn(word, AttemptFormat.write)));
      final state = (await store.mastery(word.id))!;
      expect([state.status, state.checks], [MasteryStatus.mastered, 0],
          reason: 'a miss after Mastered resets the checks');
      await _pump(tester, store, word);

      expect(_chipText(tester), 'Full tree');
      expect(_nowOn(ItemStage.blossom), findsOneWidget);
      expect(_bandText(tester), 'Mastered, 0 of $kChecksToMaster checks');
      for (var n = 1; n <= kChecksToMaster; n++) {
        expect(aheadMark(n), findsOneWidget, reason: 'check $n is to come');
        expect(passedMark(n), findsNothing, reason: 'check $n is not passed');
      }
      expect(
          fruitLine('0 of $kChecksToMaster surprise checks'), findsOneWidget);
      expect(find.text(kPassedEveryCheckLine), findsNothing);
      expect(_flowerTexts(tester), isEmpty);
      // The page withholds "for good" while the checks are to come, so the Full tree row does.
      expect(find.textContaining('known for good'), findsNothing);
      expect(
          find.descendant(
              of: _stage(ItemStage.blossom), matching: find.text('Mastered')),
          findsOneWidget);
      // The checks count again from the miss (mastery_rule.dart), so Check 1 says so.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('item-tree-check 1')),
              matching: find.text('2 to 5 days after the miss')),
          findsOneWidget);
      expect(find.textContaining('after Learning ends'), findsNothing);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('item-tree-check 2')),
              matching: find.text('5 to 12 days after check 1')),
          findsOneWidget);
    });

    testWidgets(
        'a Mastered item with every check draws them all passed, with no count',
        (tester) async {
      final store = JpStoreMemory();
      final word = _word();
      await masterFrom(store, word, _today - 60);
      await _pump(tester, store, word);

      expect(_chipText(tester), 'Full tree');
      expect(_bandText(tester), 'Mastered');
      for (var n = 1; n <= kChecksToMaster; n++) {
        expect(passedMark(n), findsOneWidget, reason: 'check $n is passed');
        expect(aheadMark(n), findsNothing, reason: 'check $n is not to come');
      }
      expect(kPassedEveryCheckLine, 'Passed every surprise check');
      expect(fruitLine(kPassedEveryCheckLine), findsOneWidget);
      expect(find.textContaining('surprise checks'), findsNothing,
          reason: 'every check held: no count to show');
      expect(find.textContaining('known for good'), findsOneWidget);
      // Every check held, so no miss: Check 1 still counts from the end of Learning.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('item-tree-check 1')),
              matching: find.text('2 to 5 days after Learning ends')),
          findsOneWidget);
    });

    /// A state with [checks] of its surprise checks held, at [status].
    MasteryState held(MasteryStatus status, int checks) =>
        MasteryState(itemId: 'w1', status: status, checks: checks);

    test(
        'checksPassedOf, the band and the Fruit line give one count for every Mastered '
        'state', () {
      final formats = AttemptFormat.values.toSet();
      for (final status in [MasteryStatus.mastered, MasteryStatus.shaky]) {
        for (var checks = 0; checks <= kChecksToMaster; checks++) {
          final state = held(status, checks);
          final g = itemGrowthOf('w1', state, formats);
          final why = '${status.name} with $checks';
          expect(g.stage, ItemStage.blossom, reason: why);
          expect(g.petals, kChecksToMaster,
              reason: 'the growth alone cannot tell a miss: $why');
          expect(checksPassedOf(g, state: state), checks, reason: why);
          final full = checks == kChecksToMaster;
          expect(
              statusBandLine(g, state: state),
              full
                  ? 'Mastered'
                  : 'Mastered, $checks of $kChecksToMaster checks',
              reason: why);
          expect(
              itemTreeStageLine(g, ItemStage.petals, state: state),
              full
                  ? 'Passed every surprise check'
                  : '$checks of $kChecksToMaster surprise checks',
              reason: why);
          expect(itemTreeStageLine(g, ItemStage.blossom, state: state),
              full ? 'Mastered, known for good' : 'Mastered',
              reason: why);
        }
      }
      // No state: the growth's own count, so a blossom reads every check passed.
      final missed = held(MasteryStatus.mastered, 0);
      final blossom = itemGrowthOf('w1', missed, formats);
      expect(checksPassedOf(blossom), kChecksToMaster);
      expect(statusBandLine(blossom), 'Mastered');
      expect(itemTreeStageLine(blossom, ItemStage.petals),
          'Passed every surprise check');
      // Below Mastered the state changes nothing: the growth already counts its checks.
      final waiting = held(MasteryStatus.waiting, 1);
      final fruit = itemGrowthOf('w1', waiting, formats);
      expect(fruit.stage, ItemStage.petals);
      expect(checksPassedOf(fruit, state: waiting), 1);
      expect(checksPassedOf(fruit), 1);
      expect(checksPassedOf(itemGrowthOf('w1', null, formats)), 0);
      // A Full tree row not reached yet names what the stage means, whatever the count.
      expect(itemTreeStageLine(blossom, ItemStage.blossom),
          'Mastered, known for good');
      expect(itemTreeStageLine(fruit, ItemStage.blossom, state: waiting),
          'Mastered, known for good');
      expect(
          itemTreeStageLine(
              itemGrowthOf('w1', null, formats), ItemStage.blossom),
          'Mastered, known for good');
      // Check 1 counts from the miss only when asked; checks 2 and 3 never change.
      expect(checkWindowLine(0), '2 to 5 days after Learning ends');
      expect(checkWindowLine(0, afterMiss: true), '2 to 5 days after the miss');
      for (var i = 1; i < kCheckWindows.length; i++) {
        expect(checkWindowLine(i, afterMiss: true), checkWindowLine(i));
      }
      // The state counts only for a Mastered growth, and only while it waits for a check.
      expect(checksPassedOf(fruit, state: held(MasteryStatus.waiting, 2)), 1,
          reason: 'a growth below Mastered keeps its own count');
      expect(checksPassedOf(blossom, state: held(MasteryStatus.learning, 1)),
          kChecksToMaster,
          reason: 'a state that waits for no check gives no count');
    });

    testWidgets(
        'the tree draws the checks a Mastered item holds after a miss, and all of them '
        'with no state', (tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final formats = AttemptFormat.values.toSet();
      Future<void> pumpTree(MasteryState state, {required bool pass}) =>
          tester.pumpWidget(MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ItemTreeWidget(
                    growth: itemGrowthOf('w1', state, formats),
                    state: pass ? state : null),
              ),
            ),
          ));

      for (var checks = 0; checks <= kChecksToMaster; checks++) {
        await pumpTree(held(MasteryStatus.mastered, checks), pass: true);
        for (var n = 1; n <= kChecksToMaster; n++) {
          final passed = n <= checks;
          expect(passedMark(n), passed ? findsOneWidget : findsNothing,
              reason: 'check $n of a Mastered item with $checks');
          expect(aheadMark(n), passed ? findsNothing : findsOneWidget,
              reason: 'check $n of a Mastered item with $checks');
        }
        expect(_nowOn(ItemStage.blossom), findsOneWidget);
      }
      await pumpTree(held(MasteryStatus.mastered, 0), pass: false);
      for (var n = 1; n <= kChecksToMaster; n++) {
        expect(passedMark(n), findsOneWidget, reason: 'no state, check $n');
      }
    });

    testWidgets(
        'the play button shows only on a Japanese title and reads a slash as a pause',
        (tester) async {
      // A conjugation's title is its form key and group, e.g. 'te, group 1'.
      final conj = _catalog.ofKind(ItemKind.conjugation).first;
      expect(RegExp(r'^[a-z_]+, group \d$').hasMatch(conj.title), isTrue,
          reason: conj.title);
      await _pump(tester, JpStoreMemory(), conj);
      expect(find.byKey(const ValueKey('item-play')), findsNothing);

      // A grammar title with two forms is said with a pause between them.
      final pair = _catalog
          .ofKind(ItemKind.grammar)
          .firstWhere((i) => i.title == 'みえます／きこえます');
      final said = await _pump(tester, JpStoreMemory(), pair);
      await tester.tap(find.byKey(const ValueKey('item-play')));
      await _settle(tester);
      expect(said, ['みえます、きこえます']);
    });

    testWidgets(
        'a table row says its row text alone, and a numeral row draws no button',
        (tester) async {
      final rows = _catalog.ofKind(ItemKind.tableRow);
      // The fixture's Counters table holds a Japanese row and numeral rows.
      final japanese = rows.firstWhere((i) => i.id == 'ref.counters.何');
      expect(japanese.title, 'Counters: 何');
      final said = await _pump(tester, JpStoreMemory(), japanese);
      await tester.tap(find.byKey(const ValueKey('item-play')));
      await _settle(tester);
      expect(said, ['何']);

      final numeral = rows.firstWhere((i) => i.id == 'ref.counters.1');
      expect(numeral.title, 'Counters: 1');
      await _pump(tester, JpStoreMemory(), numeral);
      expect(find.byKey(const ValueKey('item-play')), findsNothing);
      expect(itemSpokenText(numeral), isNull);
    });

    group('a play failure on a reused route', () {
      const failure = 'The voice did not play.';
      final first = _catalog
          .ofKind(ItemKind.grammar)
          .firstWhere((i) => i.title == 'みえます／きこえます');
      final second = _word();
      final store = JpStoreMemory();
      final play = find.byKey(const ValueKey('item-play'));

      // One route, pumped again for another item, so the same state object serves both.
      Future<void> pumpItem(WidgetTester tester, ItemDef item,
          Future<String?> Function(String text) speak) async {
        tester.view.physicalSize = const Size(1000, 6000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          home: ItemDetailWidget(
            itemId: item.id,
            store: store,
            catalog: _catalog,
            clock: FixedClock(_at(_today)),
            probeBuilder: _noProbe,
            speak: speak,
          ),
        ));
        await _settle(tester);
      }

      testWidgets('the next item does not show the old message',
          (tester) async {
        expect(second.id, isNot(first.id));
        expect(itemSpokenText(second), isNotNull);
        Future<String?> fail(String text) async => failure;

        await pumpItem(tester, first, fail);
        final state = tester.state(find.byType(ItemDetailWidget));
        await tester.tap(play);
        await _settle(tester);
        expect(find.text(failure), findsOneWidget);

        // The same item pumped again keeps its message.
        await pumpItem(tester, first, fail);
        expect(find.text(failure), findsOneWidget);

        await pumpItem(tester, second, fail);
        expect(tester.state(find.byType(ItemDetailWidget)), same(state),
            reason: 'the route was reused, not rebuilt');
        // A word's heading is its own title.
        expect(find.text(second.title), findsWidgets);
        expect(find.text(failure), findsNothing);

        // The next item still shows its own failure.
        await tester.tap(play);
        await _settle(tester);
        expect(find.text(failure), findsOneWidget);
      });

      testWidgets('a play that fails after the route moved shows no message',
          (tester) async {
        final results = <Completer<String?>>[];
        Future<String?> held(String text) {
          results.add(Completer<String?>());
          return results.last.future;
        }

        await pumpItem(tester, first, held);
        await tester.tap(play);
        await tester.pump();
        expect(results, hasLength(1));

        await pumpItem(tester, second, held);
        results.single.complete(failure);
        await _settle(tester);
        // A word's heading is its own title.
        expect(find.text(second.title), findsWidgets);
        expect(find.text(failure), findsNothing);

        // A play that fails while its own item still shows does show the message.
        await tester.tap(play);
        await tester.pump();
        results.last.complete(failure);
        await _settle(tester);
        expect(find.text(failure), findsOneWidget);
      });
    });

    testWidgets('the page reads in Nightfall too', (tester) async {
      final store = JpStoreMemory();
      await _pump(tester, store, _word(), brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('item-tree')), findsOneWidget);
    });
  });
}
