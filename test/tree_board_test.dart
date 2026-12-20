// Your tree and the tree panel drawn from board LTSheets as redrawn under D21 (plan
// 2026-12-16-sheet-upload-and-extraction, Task 13; #489, #490, #493).
//
// Your tree draws the goal as the crown, one trunk, each sheet as a limb, each lesson as a
// leaf cluster on a twig that alternates left and right, the four cluster states with a
// legend, a gold halo on the lesson just done, a status line per cluster, sheet bands with
// name and date, and the goal gap with Add a sheet. A cluster reads one label with no bare
// percent. The panel draws its leaves in kBoardFormatOrder and names stages with Task 11's
// stageName() and stageIcon().
//
// Tick counts come from kFormatCreditsNeeded and check counts from kChecksToMaster, never
// from literals: code owns every rule number.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/flutter_flow/quiet_room.dart' show QuietRoomTokens;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart'
    show DashedBorderPainter;
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show pillTicksLine, stageIcon, stageName;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart'
    show kBoardFormatOrder;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart';
import 'package:habit_craft/quiet_room/tree/your_tree_widget.dart';

const _pick = AttemptFormat.pick;
const _hear = AttemptFormat.hear;

/// Every item has two formats, so one pick tick leaves it in Learning.
const Set<AttemptFormat> _formats = {_pick, _hear};

class _Item implements ItemDefLike {
  const _Item(this.id);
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
  Set<AttemptFormat> get formats => _formats;
}

ItemDefLike? _lookup(String id) => _Item(id);

LessonItem _word(String id) =>
    LessonItem(id: id, kind: LessonItemKind.word, label: id, kana: id);

Lesson _lesson(String sheetId, int number, String itemId) => Lesson(
      sheetId: sheetId,
      number: number,
      items: [_word(itemId)],
      tries: [
        LessonTry(
            kind: TryKind.newCard,
            itemId: itemId,
            format: null,
            prompt: itemId,
            answer: itemId),
      ],
      minutes: 1,
    );

/// Sheet L01's lessons, one per cluster state: n1 not met, g1 in Learning, r1 waiting for its
/// first check, d1 Mastered. Sheet L02 has one lesson of a not met item.
final List<LessonSheet> _sheets = [
  LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
    _lesson('L01', 1, 'n1'),
    _lesson('L01', 2, 'g1'),
    _lesson('L01', 3, 'r1'),
    _lesson('L01', 4, 'd1'),
  ]),
  LessonSheet(id: 'L02', number: 2, title: 'Food', lessons: [
    _lesson('L02', 1, 'x1'),
    _lesson('L02', 2, 'x2'),
  ]),
];

ClearRef _credit(int day) =>
    ClearRef(day: day, template: 'choose', production: false, probeId: 'p$day');

/// The states that give each L01 lesson its cluster state.
final Map<String, MasteryState> _mastery = {
  'g1': MasteryState(
      itemId: 'g1', status: MasteryStatus.learning, credits: [_credit(100)]),
  'r1': MasteryState(
      itemId: 'r1',
      status: MasteryStatus.waiting,
      credits: [_credit(100)],
      leftLearningOn: 110,
      checkFrom: 110),
  'd1': MasteryState(
      itemId: 'd1',
      status: MasteryStatus.mastered,
      credits: [_credit(100)],
      checks: kChecksToMaster),
};

const _big = BigGoal(
  id: 'big',
  why: 'to meet friends',
  endState: 'Order coffee in Japanese',
  startDay: 0,
  dueDay: 100,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

const _gapGoal = SmallGoal(
  id: 'k2',
  bigGoalId: 'big',
  canDo: 'Ask for the bill',
  itemIds: ['zz'],
  startDay: 0,
  endDay: 100,
  milestoneDay: 90,
  keyPhrase: '',
  successQuestions: [],
);

class _Goals extends GoalSource {
  const _Goals();
  @override
  Future<GoalSnapshot> load() async =>
      const GoalSnapshot(bigGoals: [_big], smallGoals: [_gapGoal]);
}

final DateTime _now = DateTime.utc(2026, 3, 2, 12);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

LearningTree _tree({Set<String> lessonsDone = const {}}) => learningTreeOf(
      sheets: _sheets,
      mastery: _mastery,
      formatsOf: (id) => _lookup(id)?.formats,
      lessonsDone: lessonsDone,
      smallGoals: const [_gapGoal],
    );

/// Pumps the view over [_tree], counting Add a sheet taps in [adds]. [suggested] is the
/// lesson suggested for tomorrow.
Future<void> _pumpView(WidgetTester tester,
    {List<int>? adds,
    TreeLessonDates dates = TreeLessonDates.none,
    String? suggested}) async {
  _tall(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: YourTreeView(
        tree: _tree(),
        goal: _big,
        onOpenLesson: (_) {},
        onAddSheet: () => adds?.add(1),
        dates: dates,
        suggested: suggested,
      ),
    ),
  ));
}

/// Pumps the loaded tree over [store], which holds [_mastery].
Future<JpStoreMemory> _pumpTree(WidgetTester tester,
    {JpStoreMemory? store}) async {
  _tall(tester);
  final s = store ?? JpStoreMemory(clock: () => _now);
  for (final m in _mastery.values) {
    await s.putMastery(m);
  }
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: YourTree(
        store: s,
        sheets: _sheets,
        lookup: _lookup,
        goals: const _Goals(),
        clock: FixedClock(_now),
        uploadReady: false,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return s;
}

Finder _key(String k) => find.byKey(ValueKey(k));

Finder _pill(String lessonId) => _key('tree-lesson-pill $lessonId');

String _status(WidgetTester tester, String lessonId) =>
    tester.widget<Text>(_key('tree-cluster-status $lessonId')).data!;

LessonPill _pillOf(String lessonId) => _tree()
    .branches
    .expand((b) => b.pills)
    .firstWhere((p) => p.lesson.id == lessonId);

/// The lesson of each cluster state on sheet L01.
const Map<ClusterState, String> _lessonOf = {
  ClusterState.notStarted: 'L01.1',
  ClusterState.growing: 'L01.2',
  ClusterState.ready: 'L01.3',
  ClusterState.done: 'L01.4',
};

void main() {
  group('the four cluster states with a legend (#493)', () {
    test('each lesson takes its state from the tree model', () {
      for (final MapEntry(key: state, value: id) in _lessonOf.entries) {
        expect(clusterStateOf(_pillOf(id)), state, reason: id);
      }
    });

    test('a lesson whose first run ended is growing though it holds no tick',
        () {
      final pill = _tree(lessonsDone: {'L01.1'})
          .branches
          .first
          .pills
          .firstWhere((p) => p.lesson.id == 'L01.1');
      expect(pill.ticks, 0);
      expect(clusterStateOf(pill), ClusterState.growing);
    });

    testWidgets('a not started cluster is dashed and reads Not started · open',
        (tester) async {
      await _pumpView(tester);
      const id = 'L01.1';
      expect(_key('tree-cluster-state $id notStarted'), findsOneWidget);
      final dashed = _key('tree-cluster-dashed $id');
      expect(dashed, findsOneWidget);
      expect(tester.widget<CustomPaint>(dashed).foregroundPainter,
          isA<DashedBorderPainter>());
      expect(_status(tester, id),
          '${clusterStateName(ClusterState.notStarted)} · $kClusterOpen');
    });

    testWidgets('a growing cluster reads its ticks and is not dashed',
        (tester) async {
      await _pumpView(tester);
      const id = 'L01.2';
      expect(_key('tree-cluster-state $id growing'), findsOneWidget);
      expect(_key('tree-cluster-dashed $id'), findsNothing);
      final need = kFormatCreditsNeeded[_pick]! + kFormatCreditsNeeded[_hear]!;
      expect(_status(tester, id), 'Growing · 1 of $need ticks');
      expect(
          tester
              .widget<LinearProgressIndicator>(_key('tree-pill-fill $id'))
              .value,
          closeTo(1 / need, 1e-9));
    });

    testWidgets('a ready cluster reads ready for checks', (tester) async {
      await _pumpView(tester);
      const id = 'L01.3';
      expect(_key('tree-cluster-state $id ready'), findsOneWidget);
      expect(_key('tree-cluster-dashed $id'), findsNothing);
      expect(_status(tester, id), 'Ready · $kClusterReadyLine');
    });

    testWidgets('a done cluster names the Full tree stage (D21)',
        (tester) async {
      await _pumpView(tester);
      const id = 'L01.4';
      expect(_key('tree-cluster-state $id done'), findsOneWidget);
      expect(_key('tree-cluster-dashed $id'), findsNothing);
      expect(stageName(ItemStage.blossom), 'Full tree');
      expect(_status(tester, id), 'Done · Full tree');
      expect(tester.widget<Icon>(_key('tree-cluster-state $id done')).icon,
          stageIcon(ItemStage.blossom));
    });

    testWidgets('the legend names the four states under the trunk',
        (tester) async {
      await _pumpView(tester);
      final legend = _key('tree-legend');
      expect(legend, findsOneWidget);
      for (final s in ClusterState.values) {
        expect(
            find.descendant(
                of: _key('tree-legend ${s.name}'),
                matching: find.text(clusterStateName(s))),
            findsOneWidget,
            reason: s.name);
      }
      expect([for (final s in ClusterState.values) clusterStateName(s)],
          ['Not started', 'Growing', 'Ready', 'Done']);
      expect(tester.getTopLeft(legend).dy,
          greaterThan(tester.getTopLeft(_key('tree-sheet-band L01')).dy));
    });
  });

  group('the crown, the trunk and the twigs (#493)', () {
    testWidgets('the goal is the crown, above every limb', (tester) async {
      await _pumpView(tester);
      final crown = _key('tree-crown');
      expect(find.descendant(of: crown, matching: find.text(_big.endState)),
          findsOneWidget);
      expect(
          find.descendant(
              of: crown,
              matching: find.byWidgetPredicate(
                  (w) => w is Icon && w.icon == stageIcon(ItemStage.blossom))),
          findsOneWidget);
      for (final id in ['L02.2', 'L01.4']) {
        expect(tester.getTopLeft(crown).dy,
            lessThan(tester.getTopLeft(_pill(id)).dy));
      }
    });

    testWidgets(
        'twigs alternate left and right of the trunk, oldest at the bottom, over the '
        'sheet band', (tester) async {
      await _pumpView(tester);
      final trunkX = tester.getCenter(_key('your-tree')).dx;
      final sheet = _sheets.first;
      for (final (i, l) in sheet.lessons.indexed) {
        final x = tester.getCenter(_pill(l.id)).dx;
        if (i.isEven) {
          expect(x, lessThan(trunkX), reason: '${l.id} on the left');
        } else {
          expect(x, greaterThan(trunkX), reason: '${l.id} on the right');
        }
        if (i > 0) {
          expect(tester.getTopLeft(_pill(l.id)).dy,
              lessThan(tester.getTopLeft(_pill(sheet.lessons[i - 1].id)).dy),
              reason: '${l.id} above the lesson before it');
        }
      }
      // The band sits under its sheet's lowest cluster, and the newer limb sits above.
      final band = _key('tree-sheet-band L01');
      expect(tester.getTopLeft(band).dy,
          greaterThan(tester.getTopLeft(_pill('L01.1')).dy));
      expect(tester.getTopLeft(_key('tree-sheet-band L02')).dy,
          lessThan(tester.getTopLeft(_pill('L01.4')).dy));
      expect(find.descendant(of: band, matching: find.text('Greetings')),
          findsOneWidget);
    });
  });

  group('the sheet band, the halo and the status line', () {
    testWidgets(
        "the band shows the day the sheet's first lesson ended, and a sheet not "
        'started says so', (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      final first = _now.subtract(const Duration(days: 3));
      await store.markLessonDone('L01.2', atUtc: first);
      await store.markLessonDone('L01.3',
          atUtc: _now.subtract(const Duration(days: 1)));
      await _pumpTree(tester, store: store);

      expect(tester.widget<Text>(_key('tree-sheet-date L01')).data,
          DateFormat('MMM d').format(first.toLocal()));
      expect(tester.widget<Text>(_key('tree-sheet-date L02')).data,
          kSheetNotStarted);
      expect(
          find.descendant(
              of: _key('tree-sheet-band L02'), matching: find.text('Food')),
          findsOneWidget);
    });

    testWidgets(
        'the latest lesson done wears the gold halo, and the next lesson reads suggested '
        'tomorrow when it ended today', (tester) async {
      final store = JpStoreMemory(clock: () => _now);
      await store.markLessonDone('L01.2',
          atUtc: _now.subtract(const Duration(days: 2)));
      await store.markLessonDone('L02.1', atUtc: _now);
      await _pumpTree(tester, store: store);

      expect(_key('tree-just-done L02.1'), findsOneWidget);
      expect(find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('tree-just-done ');
      }), findsOneWidget);
      final halo = tester.widget<Container>(_key('tree-just-done L02.1'));
      final border = (halo.decoration! as BoxDecoration).border! as Border;
      final t = QuietRoomTokens.of(tester.element(_pill('L02.1')));
      expect(border.top.color, t.gold500);
      expect(_status(tester, 'L02.1'), endsWith(' · $kClusterJustDone'));
      expect(_status(tester, 'L02.2'),
          '${clusterStateName(ClusterState.notStarted)} · $kClusterSuggestedTomorrow');
      // An older lesson done keeps no halo and suggests nothing.
      expect(_key('tree-just-done L01.2'), findsNothing);
      expect(
          _status(tester, 'L01.3'), isNot(contains(kClusterSuggestedTomorrow)));
    });

    test('a lesson done on an earlier day suggests no lesson', () {
      final dates = TreeLessonDates(
          justDone: 'L02.1',
          justDoneAt: _now.subtract(const Duration(days: 1)));
      expect(dates.suggestedAfter(_sheets, localDay(_now)), isNull);
      final today = TreeLessonDates(justDone: 'L02.1', justDoneAt: _now);
      expect(today.suggestedAfter(_sheets, localDay(_now)), 'L02.2');
      final last = TreeLessonDates(justDone: 'L02.2', justDoneAt: _now);
      expect(last.suggestedAfter(_sheets, localDay(_now)), isNull,
          reason: 'the last lesson of a sheet has no next one');
    });
  });

  group('the goal gap (#493)', () {
    testWidgets('a goal with no sheet is a dashed gap that offers Add a sheet',
        (tester) async {
      final adds = <int>[];
      await _pumpView(tester, adds: adds);
      final gap = _key('tree-gap k2');
      expect(
          tester.widget<CustomPaint>(gap).painter, isA<DashedBorderPainter>());
      expect(find.descendant(of: gap, matching: find.text(_gapGoal.canDo)),
          findsOneWidget);
      expect(find.descendant(of: gap, matching: find.text(kGapLine)),
          findsOneWidget);
      await tester.tap(_key('tree-gap-add k2'));
      await tester.pump();
      expect(adds, [1]);
      expect(find.text(kGapAddSheet), findsOneWidget);
      // The gap sits on the trunk under the crown, above the limbs.
      expect(tester.getTopLeft(gap).dy,
          lessThan(tester.getTopLeft(_pill('L02.2')).dy));
    });
  });

  group('one label with no bare percent (#490)', () {
    testWidgets('each cluster reads one label, with no value before it',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpView(tester);
      for (final id in _lessonOf.values) {
        final pill = _pillOf(id);
        final node = tester.getSemantics(_pill(id));
        expect(
            node.label,
            'Lesson ${pill.lesson.number}, ${pillTicksLine(pill)}, '
            '${clusterStateName(clusterStateOf(pill))}',
            reason: id);
        expect(node.value, isEmpty, reason: id);
        expect(node.label, isNot(matches(r'^\d')), reason: id);
        // excludeSemantics drops the InkWell's own tap, so the node must carry it.
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
            reason: id);
        expect(tester.getSemantics(_key('tree-pill-fill $id')).id, node.id,
            reason: 'the fill merges into the one label of $id');
      }
      _expectNoBareValue(tester);
      handle.dispose();
    });

    testWidgets(
        'the label carries just done, and suggested tomorrow only on a lesson not '
        'started', (tester) async {
      final handle = tester.ensureSemantics();
      String base(String id) {
        final pill = _pillOf(id);
        return 'Lesson ${pill.lesson.number}, ${pillTicksLine(pill)}, '
            '${clusterStateName(clusterStateOf(pill))}';
      }

      await _pumpView(tester,
          dates: TreeLessonDates(justDone: 'L02.1', justDoneAt: _now),
          suggested: 'L02.2');
      expect(clusterStateOf(_pillOf('L02.2')), ClusterState.notStarted);
      expect(tester.getSemantics(_pill('L02.1')).label,
          '${base('L02.1')}, just done');
      expect(tester.getSemantics(_pill('L02.2')).label,
          '${base('L02.2')}, suggested tomorrow');
      expect(tester.getSemantics(_pill('L01.1')).label, base('L01.1'),
          reason: 'a lesson neither just done nor suggested reads no cue');

      // A suggested lesson that is already Done reads no suggested cue.
      await _pumpView(tester,
          dates: TreeLessonDates(justDone: 'L01.3', justDoneAt: _now),
          suggested: 'L01.4');
      expect(clusterStateOf(_pillOf('L01.4')), ClusterState.done);
      expect(tester.getSemantics(_pill('L01.3')).label,
          '${base('L01.3')}, just done');
      expect(tester.getSemantics(_pill('L01.4')).label, base('L01.4'));
      handle.dispose();
    });

    testWidgets('the panel pill reads one label, with no value before it',
        (tester) async {
      final handle = tester.ensureSemantics();
      final lesson = _sheets.first.lessons[1];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: TreePanelWidget(
              data: TreePanelData(
                lesson: lesson,
                pillLabel: lessonPillLabel(lesson, sheetTitle: 'Greetings'),
                items: [
                  TreePanelItem(
                      label: 'g1',
                      growth: itemGrowthOf('g1', _mastery['g1'], _formats)),
                ],
              ),
            ),
          ),
        ),
      ));
      final node = tester.getSemantics(_key('tree-panel-pill'));
      final need = kFormatCreditsNeeded[_pick]! + kFormatCreditsNeeded[_hear]!;
      expect(node.label, 'Greetings · Lesson 2, 1 of $need ticks');
      expect(node.value, isEmpty);
      // The panel pill is not a control, so its node offers no tap.
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      expect(tester.getSemantics(_key('tree-panel-pill-fill')).id, node.id);
      _expectNoBareValue(tester);
      handle.dispose();
    });
  });

  group('the panel reads the format order and the D21 stages (#489, D21)', () {
    Future<void> pumpPanel(WidgetTester tester, ItemGrowth growth) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 600,
            child: TreePanelWidget(
              data: TreePanelData(
                  items: [TreePanelItem(label: 'w1', growth: growth)]),
            ),
          ),
        ),
      ));
    }

    testWidgets("the item's leaves follow kBoardFormatOrder", (tester) async {
      await pumpPanel(
          tester, itemGrowthOf('w1', null, AttemptFormat.values.toSet()));
      final leaves = [
        for (final f in kBoardFormatOrder) _key('tree-leaf w1 ${f.name}'),
      ];
      for (var i = 1; i < leaves.length; i++) {
        final a = tester.getTopLeft(leaves[i - 1]),
            b = tester.getTopLeft(leaves[i]);
        expect(b.dy > a.dy || (b.dy == a.dy && b.dx > a.dx), isTrue,
            reason: '${kBoardFormatOrder[i].name} after '
                '${kBoardFormatOrder[i - 1].name}');
      }
      expect([
        for (final l in leavesInBoardOrder(
            itemGrowthOf('w1', null, AttemptFormat.values.toSet()).leaves))
          l.format
      ], kBoardFormatOrder);
    });

    testWidgets(
        'an item in Learning shows as Sapling with its D21 icon, and no flower word shows',
        (tester) async {
      await pumpPanel(tester, itemGrowthOf('w1', _mastery['g1'], _formats));
      expect(stageName(ItemStage.leaves), 'Sapling');
      expect(tester.widget<Text>(_key('tree-stage-name w1')).data, 'Sapling');
      expect(tester.widget<Icon>(_key('tree-stage w1 leaves')).icon,
          stageIcon(ItemStage.leaves));
      for (final word in ['Leaves', 'Bud', 'Petals', 'Blossom']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('an item between checks shows as Fruit with its checks',
        (tester) async {
      await pumpPanel(
          tester,
          itemGrowthOf(
              'w1',
              MasteryState(
                  itemId: 'w1',
                  status: MasteryStatus.waiting,
                  credits: [_credit(100)],
                  leftLearningOn: 110,
                  checks: 1,
                  checkFrom: 110),
              _formats));
      expect(tester.widget<Text>(_key('tree-stage-name w1')).data,
          startsWith('${stageName(ItemStage.petals)} · '));
      expect(stageName(ItemStage.petals), 'Fruit');
    });
  });
}

/// No semantics node on screen holds a value, such as a progress bar's bare percent.
void _expectNoBareValue(WidgetTester tester) {
  final values = <String>[];
  void visit(SemanticsNode n) {
    if (n.value.isNotEmpty) values.add('${n.label} = ${n.value}');
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  final root = tester.getSemantics(find.byType(MaterialApp));
  visit(root);
  expect(values, isEmpty);
}
