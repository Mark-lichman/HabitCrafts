// The tree panel drawn from board LTSheets as redrawn under D21 (plan
// 2026-12-16-sheet-upload-and-extraction, Task 13; #489, #490).
//
// The panel draws its leaves in kBoardFormatOrder, names stages with Task 11's stageName() and
// stageIcon(), and its pill reads one label with no bare percent. The Library's old tree page,
// with its crown, trunk, leaf clusters, sheet bands and goal gap, is retired (plan 2026-12-26,
// Task 3.1): the goal's Little tree draws the lessons now, and test/goal_tree_test.dart covers it.
//
// Tick counts come from kFormatCreditsNeeded and check counts from kChecksToMaster, never
// from literals: code owns every rule number.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show stageIcon, stageName;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart'
    show kBoardFormatOrder;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/tree_panel_widget.dart';

const _pick = AttemptFormat.pick;
const _hear = AttemptFormat.hear;

/// Every item has two formats, so one pick tick leaves it in Learning.
const Set<AttemptFormat> _formats = {_pick, _hear};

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

/// Sheet L01's lessons: n1 not met, g1 in Learning.
final List<LessonSheet> _sheets = [
  LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
    _lesson('L01', 1, 'n1'),
    _lesson('L01', 2, 'g1'),
  ]),
];

ClearRef _credit(int day) =>
    ClearRef(day: day, template: 'choose', production: false, probeId: 'p$day');

/// g1 holds one pick tick, so it is in Learning.
final Map<String, MasteryState> _mastery = {
  'g1': MasteryState(
      itemId: 'g1', status: MasteryStatus.learning, credits: [_credit(100)]),
};

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  group('one label with no bare percent (#490)', () {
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
