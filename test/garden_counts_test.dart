// Tests for the one stage count (plan 2026-12-16-sheet-upload-and-extraction, Task 14, #488,
// D15, PIN-15, End state 9): `stageCountOf` in learning_tree.dart counts items by stage, and
// both the Little tree card's stage counts on Home (`gardenCountOf`, tonight_card.dart) and
// the core skills' studied count (`coreSkillsOf`, core_skills.dart) call it. "Studied" counts
// the items past Seed: met in a lesson or practice, whether or not their lesson was marked
// studied. So Home and Progress count by one rule.
//
// The items are a small made-up course (D4).

import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show gardenCountOf;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// A made-up word on word lesson [lesson].
ItemDef word(String id, int lesson) => ItemDef(
      id: id,
      kind: ItemKind.word,
      title: id,
      lesson: lesson,
      prereqLevel: 1,
      probes: [ProbeDef(id: 'typed', template: 'typed', text: id, answer: id)],
    );

/// A word lesson on sheet [sheetId] teaching [words].
Lesson lessonOf(String sheetId, int number, List<String> words) => Lesson(
      sheetId: sheetId,
      number: number,
      items: [
        for (final w in words)
          LessonItem(id: w, kind: LessonItemKind.word, label: w),
      ],
      tries: const [],
      minutes: 10,
    );

MasteryState learning(String id) =>
    MasteryState(itemId: id, status: MasteryStatus.learning);

MasteryState fresh(String id) =>
    MasteryState(itemId: id, status: MasteryStatus.neu);

MasteryState waiting(String id, {int checks = 0}) => MasteryState(
    itemId: id,
    status: MasteryStatus.waiting,
    leftLearningOn: 10,
    checks: checks);

MasteryState mastered(String id) => MasteryState(
    itemId: id,
    status: MasteryStatus.mastered,
    masteredOn: 40,
    leftLearningOn: 20,
    checks: 3);

/// Six words: two at Seed (one with no state, one New), one at each later stage.
final words = [
  for (final (id, lesson) in [
    ('a', 1),
    ('b', 1),
    ('c', 1),
    ('d', 2),
    ('e', 2),
    ('f', 2),
  ])
    word(id, lesson),
];

final mastery = {
  'b': fresh('b'),
  'c': learning('c'),
  'd': waiting('d'),
  'e': waiting('e', checks: 1),
  'f': mastered('f'),
};

/// The same six words as the Little tree holds them: two lessons on one sheet, and `a` again on a
/// second sheet, so one item sits on two lessons.
final sheets = [
  LessonSheet(id: 'S1', number: 1, title: 'One', lessons: [
    lessonOf('S1', 1, ['a', 'b', 'c']),
    lessonOf('S1', 2, ['d', 'e', 'f']),
  ]),
  LessonSheet(id: 'S2', number: 2, title: 'Two', lessons: [
    lessonOf('S2', 1, ['a']),
  ]),
];

void main() {
  setUpAll(holdHttpRequests);

  group('stageCountOf', () {
    test('counts each item once, at its stage, with every stage present', () {
      final count = stageCountOf(['a', 'b', 'c', 'd', 'e', 'f', 'a', 'c'],
          (id) => stageOf(mastery[id]));
      expect(count, {
        ItemStage.seed: 2,
        ItemStage.leaves: 1,
        ItemStage.bud: 1,
        ItemStage.petals: 1,
        ItemStage.blossom: 1,
      });
      expect(stageCountOf(const [], (_) => ItemStage.seed),
          {for (final s in ItemStage.values) s: 0});
    });

    test('the items past Seed are every stage but Seed', () {
      expect(
          itemsPastSeed({
            ItemStage.seed: 7,
            ItemStage.leaves: 3,
            ItemStage.bud: 2,
            ItemStage.petals: 1,
            ItemStage.blossom: 4,
          }),
          10);
      expect(itemsPastSeed(const {}), 0);
    });
  });

  group('Home and Core skills count by the one rule (#488)', () {
    final tree = learningTreeOf(
      sheets: sheets,
      mastery: mastery,
      formatsOf: (_) => const {AttemptFormat.pick},
    );

    test("Home's stage counts are stageCountOf over the Little tree's items",
        () {
      final garden = gardenCountOf(tree);
      expect(
          garden,
          stageCountOf(
              ['a', 'b', 'c', 'd', 'e', 'f'], (id) => tree.item(id)!.stage));
      expect(garden[ItemStage.seed], 2, reason: 'a counts once on two lessons');
    });

    test('studied counts the items past Seed, with no lesson marked studied',
        () {
      final skills = coreSkillsOf(items: words, mastery: mastery);
      expect(skills.words.studied, 4, reason: 'c, d, e and f are past Seed');
      expect(skills.words.mastered, 1);
      expect(skills.words.total, 6);
      expect(skills.words.waiting, 3);
    });

    test('a New item and an item with no state are not studied', () {
      final skills = coreSkillsOf(items: words, mastery: {'b': fresh('b')});
      expect(skills.words.studied, 0);
    });

    test('an item met in practice alone counts as studied', () {
      final skills = coreSkillsOf(items: words, mastery: {'d': learning('d')});
      expect(skills.words.studied, 1);
    });

    test("Core skills' studied equals Home's items past Seed", () {
      final skills = coreSkillsOf(items: words, mastery: mastery);
      expect(skills.words.studied, itemsPastSeed(gardenCountOf(tree)));
    });
  });
}
