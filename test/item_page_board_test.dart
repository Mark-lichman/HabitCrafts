// The item page drawn from board LTItem, redrawn as a tree under D21 (plan
// 2026-12-16-sheet-upload-and-extraction, Task 11; #486, #487, #489, #494).
//
// The page draws the item's tree: Mastered at the top, Check 1 to 3 with their windows from
// kCheckWindows, Left Learning, the format pills with their dots in kBoardFormatOrder, and the
// seed with its lesson and date. A status band names the stage, and the heading chip and the
// tree name the same one. A play button says the item. Still to do and History sit below the
// tree, and History labels an answer that added no tick as not counted. Rule numbers come from
// the code's constants, never from literals.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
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

    testWidgets('the page reads in Nightfall too', (tester) async {
      final store = JpStoreMemory();
      await _pump(tester, store, _word(), brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('item-tree')), findsOneWidget);
    });
  });
}
