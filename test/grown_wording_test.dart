// The word "grown" on the goal screens (plan 2026-12-30-lesson-end-and-fixes, Task 3.1, #672,
// PIN-3, PIN-8, End state 3). An item at Young tree or further is grown. The goal tree, skill
// detail and the self-check count "N of M grown". No string of the goal screens says the old
// phrase, "past Learning", and no doc line says it of items or patterns. A code comment that
// names the mastery state may keep it.
//
// No string literal in lib/ says the second old phrase, "left Learning", other than the status
// label (Task 4.4, End state 9). The status label 'Left Learning' of a Young tree item names one
// state on the item page and in the tree guide. It is not a count of grown items, so it stays.
// In item_tree_widget.dart, itemTreeStageLine and statusBandLine also start a status line with
// the label. The scan reads literals only, so it does not see those lines.
//
// The goals are made up (D4).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show LessonMoved, movedLine;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart'
    show stageName;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;

import 'jp_screen_harness.dart' show holdHttpRequests;

/// The files of the goal screens that count or name grown items.
const _goalFiles = [
  'lib/quiet_room/goals/goal_tree_widget.dart',
  'lib/quiet_room/goals/skill_detail_widget.dart',
  'lib/quiet_room/goals/self_assessment_widget.dart',
  'lib/quiet_room/goals/goal_model.dart',
  'lib/quiet_room/goals/goal_setup_widget.dart',
];

/// The docs that say what a skill counts.
const _docs = [
  'docs/learning-and-mastery-pathways.md',
  'docs/design/lessons-and-learning-tree.md',
  'docs/opm-sheet-extraction.md',
  'docs/opm-sheet-extraction.gen.js',
];

/// The old phrase. A Dart name such as `pastLearning` holds no space, so in code without its
/// comments only a string literal can match.
final _oldPhrase = RegExp(r'past\s+learning', caseSensitive: false);

/// The old phrase said of items or patterns, also across a line break of the doc.
final _oldDocPhrase =
    RegExp(r'(items|patterns)\s+past\s+Learning', caseSensitive: false);

/// [source] without its comments, with adjacent string literals joined. A `//` inside a
/// one-line string literal is not a comment.
String codeOf(String source) => source
    .replaceAll('\r\n', '\n')
    .replaceAllMapped(
        RegExp(r"""'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"|//[^\n]*"""
            r'|/\*[\s\S]*?\*/'),
        (m) => m[0]!.startsWith('/') ? '' : m[0]!)
    .replaceAll(RegExp(r"""['"]\s+['"]"""), '');

/// The second old phrase, in any case.
final _leftPhrase = RegExp(r'left\s+learning', caseSensitive: false);

/// The status label of a Young tree item: a string literal that holds these two words alone.
const _statusLabel = "'Left Learning'";

/// The files that hold the status label, once each.
const _statusLabelFiles = [
  'lib/quiet_room/tree/item_tree_widget.dart',
  'lib/quiet_room/tree/tree_guide_page.dart',
];

/// Each "left Learning" in the strings of [source], other than the status label.
List<String> leftPhrasesIn(String source) => [
      for (final m in _leftPhrase
          .allMatches(codeOf(source).replaceAll(_statusLabel, "''")))
        m[0]!
    ];

/// A goal source that holds [snapshot].
class _FakeGoals extends GoalSource {
  const _FakeGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// A skill of three items, and their states: one Mastered, one waiting, one in Learning.
const _skill = SmallGoal(
  id: 'order',
  bigGoalId: 'coffee',
  canDo: 'I can order a coffee.',
  itemIds: ['a', 'b', 'c'],
  startDay: 10,
  endDay: 40,
  milestoneDay: 40,
  keyPhrase: '',
  successQuestions: ['One?', 'Two?', 'Three?'],
);

const _states = [
  MasteryState(
      itemId: 'a',
      status: MasteryStatus.mastered,
      leftLearningOn: 12,
      masteredOn: 20,
      checks: kChecksToMaster),
  MasteryState(itemId: 'b', status: MasteryStatus.waiting, leftLearningOn: 12),
  MasteryState(itemId: 'c', status: MasteryStatus.learning),
];

void main() {
  setUpAll(holdHttpRequests);

  group('the old phrase is gone', () {
    test('the scan sees string literals and skips comments', () {
      for (final seen in [
        "final a = '2 of 3 past Learning';",
        "final a = 'Every sheet is Past learning.';",
        "final a = '2 of 3 past '\n    'Learning';",
        r"final a = '${n == 1 ? 'item' : 'items'} past Learning';",
        "final a = 'https://x.test'; final b = 'past Learning';",
        'final a = "it\'s past Learning";',
      ]) {
        expect(codeOf(seen), matches(_oldPhrase), reason: seen);
      }
      for (final skipped in [
        "/// An item past Learning, the goal's own.\nfinal a = 'x';",
        "final a = 'x'; // past Learning",
        '/* past\n Learning */',
        'final pastLearning = 1;',
      ]) {
        expect(codeOf(skipped), isNot(matches(_oldPhrase)), reason: skipped);
      }
    });

    for (final path in _goalFiles) {
      test('no string of $path says it', () {
        final hits = _oldPhrase
            .allMatches(codeOf(File(path).readAsStringSync()))
            .map((m) => m[0])
            .toList();
        expect(hits, isEmpty);
      });
    }

    for (final path in _docs) {
      test('$path does not say it of items or patterns', () {
        final hits = _oldDocPhrase
            .allMatches(File(path).readAsStringSync())
            .map((m) => m[0])
            .toList();
        expect(hits, isEmpty);
      });
    }
  });

  group('"left Learning" is gone', () {
    test('the scan sees a sentence, and skips comments and the status label',
        () {
      for (final seen in [
        r"final a = '${m.leftLearning} left Learning';",
        "final a = 'Nothing left Learning today.';",
        "final a = 'Left Learning today: 2';",
        "final a = 'Every item has left '\n    'Learning';",
      ]) {
        expect(leftPhrasesIn(seen), hasLength(1), reason: seen);
      }
      for (final skipped in [
        "/// An item that left Learning.\nfinal a = 'x';",
        "const String kLeftLearningLabel = 'Left Learning';",
        'final leftLearning = 1;',
      ]) {
        expect(leftPhrasesIn(skipped), isEmpty, reason: skipped);
      }
    });

    test('no string literal in lib/ says it, other than the status label', () {
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      final paths = {for (final f in files) f.path.replaceAll(r'\', '/')};
      expect(paths, containsAll(_goalFiles), reason: 'the scan reads lib/');

      final hits = <String>[];
      final labels = <String>[];
      for (final f in files) {
        final path = f.path.replaceAll(r'\', '/');
        final source = f.readAsStringSync();
        hits.addAll(leftPhrasesIn(source).map((hit) => '$path: $hit'));
        labels.addAll(_statusLabel.allMatches(codeOf(source)).map((_) => path));
      }
      expect(hits, isEmpty);
      expect(labels, unorderedEquals(_statusLabelFiles),
          reason: 'only the status label of a Young tree item may keep it');
    });

    test('a ready skill and the closed "I did it" say "grown"', () {
      expect(
          statusLine(const SkillBranch(
              skill: _skill, status: SkillStatus.ready, past: 3, gate: [])),
          'Every item is grown');
      expect(kNotReadyLine,
          '"I did it" opens when every item of this skill is grown.');
    });

    test('the done card counts "N grown"', () {
      expect(
          movedLine(const LessonMoved(
              onGoal: true, leftLearning: 2, checksPassed: 3, mastered: 1)),
          'On your goal: 2 grown · 3 checks passed · 1 Mastered');
      expect(movedLine(const LessonMoved(leftLearning: 2)), 'Today: 2 grown');
      expect(movedLine(const LessonMoved(onGoal: true)),
          'On your goal: nothing grown today.');
      expect(movedLine(const LessonMoved()), 'Nothing grown today.');
    });
  });

  group('the screens count "N of M grown"', () {
    test('the goal tree', () {
      expect(
          pastLine(const SkillBranch(
              skill: _skill, status: SkillStatus.growing, past: 2, gate: [])),
          '2 of 3 grown');
    });

    test('the self-check', () {
      expect(nowLine(const ThenAndNow(skill: _skill, past: 2, mastered: 1)),
          'Now: 2 of 3 grown, 1 Mastered.');
    });

    testWidgets('skill detail, which also says what grown means',
        (tester) async {
      final store = JpStoreMemory();
      await tester.runAsync(() async {
        for (final s in _states) {
          await store.putMastery(s);
        }
      });
      await tester.pumpWidget(MaterialApp(
          home: SkillDetailWidget(
              skillId: 'order',
              goals: const _FakeGoals(GoalSnapshot(smallGoals: [_skill])),
              store: store,
              catalog: ItemCatalog.fromDocs({
                'conjugation': {
                  'forms': <String>[],
                  'verbs': <Map<String, dynamic>>[]
                },
                'grammar': <Map<String, dynamic>>[],
              }, {
                'lessons': <Map<String, dynamic>>[]
              }))));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();

      expect(find.text('2 of 3 grown'), findsOneWidget);
      expect(find.text('Grown means ${stageName(ItemStage.bud)} or further.'),
          findsOneWidget);
    });
  });
}
