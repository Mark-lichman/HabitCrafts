// Tests for the core skill counts (plan 2026-11-30, Task 12, End state 15; spec
// docs/learning-and-mastery-pathways.md, "Points"): Words and Grammar show Mastered (the points)
// and studied, out of everything on the sheets, and more sheets raise the totals. Studied counts
// the items past Seed (plan 2026-12-16-sheet-upload-and-extraction, Task 14, #488, D15), by the
// count Home's Little tree card uses (garden_counts_test.dart). Listening and
// Conversation run to a named level. The points come from the goal model's rules (Task 23): a
// unit counts once, on the day it reached Mastered, and a can-do on the day its skill is done.
//
// The items are a small made-up course (D4). One test reads the real course files, only where
// JP_COURSE_DIR names them (backstop 6): the top Listening step must be reachable with the
// real course (operator ruling 2026-12-04).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart'
    show AttemptFormat, ItemKind;
import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show buildLeanSheets, ownSheetItems;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';

import 'course_fixture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

/// A made-up word on word lesson [lesson], with a hear card when [hear] is set.
ItemDef word(String id, int? lesson, {bool hear = true}) => ItemDef(
      id: id,
      kind: ItemKind.word,
      title: id,
      lesson: lesson,
      prereqLevel: 1,
      probes: [
        ProbeDef(id: 'typed', template: 'typed', text: id, answer: id),
        if (hear)
          ProbeDef(
              id: kWordHearId,
              template: kHearTemplate,
              text: id,
              answer: 'gloss $id'),
      ],
    );

/// A made-up grammar point on grammar lesson [lesson].
ItemDef pattern(String id, int lesson) => ItemDef(
      id: id,
      kind: ItemKind.grammar,
      title: id,
      lesson: lesson,
      prereqLevel: 2,
      probes: [ProbeDef(id: 'fill', template: 'fill', text: id, answer: id)],
    );

/// A made-up particle a grammar lesson teaches.
ItemDef particle(String id, int lesson) => ItemDef(
      id: id,
      kind: ItemKind.particle,
      title: id,
      lesson: lesson,
      prereqLevel: 0,
      probes: [ProbeDef(id: 'fill', template: 'fill', text: id, answer: id)],
    );

/// A made-up table row: on no sheet.
ItemDef tableRow(String id) => ItemDef(
      id: id,
      kind: ItemKind.tableRow,
      title: id,
      prereqLevel: 0,
      probes: [ProbeDef(id: 'cell', template: 'cell', text: id, answer: id)],
    );

/// A state Mastered on [day].
MasteryState masteredOn(String id, int day) => MasteryState(
    itemId: id,
    status: MasteryStatus.mastered,
    masteredOn: day,
    leftLearningOn: day - 20,
    checks: 3);

/// A state Mastered on [day] whose checks a later miss reset: it keeps its label and its point.
MasteryState resetAfterMastered(String id, int day) => MasteryState(
    itemId: id,
    status: MasteryStatus.mastered,
    masteredOn: day,
    leftLearningOn: day - 20,
    checkFrom: day + 5,
    checks: 0);

MasteryState waiting(String id) => MasteryState(
    itemId: id, status: MasteryStatus.waiting, leftLearningOn: 10, checks: 1);

/// Sheets one and two: 4 words, 2 grammar points and 1 particle, and a table row.
final sheets = [
  word('w1', 1),
  word('w2', 1),
  word('w3', 2),
  word('w4', 2, hear: false),
  pattern('g1', 1),
  pattern('g2', 2),
  particle('p1', 2),
  tableRow('t1'),
];

/// A third sheet: 2 more words and 1 more grammar point.
final sheetThree = [word('w5', 3), word('w6', 3), pattern('g3', 3)];

SmallGoal small(String id, {int? doneDay, String big = 'b'}) => SmallGoal(
      id: id,
      bigGoalId: big,
      canDo: 'I can $id.',
      itemIds: const ['w1'],
      startDay: 10,
      endDay: 50,
      milestoneDay: 48,
      keyPhrase: 'こんにちは',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// The lean records of an own sheet, one per item kind (plan 2026-12-26, Task 3.3).
const Map<String, Object?> _leanWord = {
  'kind': 'vocabulary',
  'surface': '水',
  'kana': 'みず',
  'en': 'water',
};
const Map<String, Object?> _leanKanji = {
  'kind': 'kanji',
  'surface': '日',
  'kana': 'ひ',
  'en': 'sun; day',
  'on': ['ニチ', 'ジツ'],
  'kun': ['ひ', 'か'],
};
const Map<String, Object?> _leanPattern = {
  'pattern': '〜を ください',
  'explain': 'Asks for a thing.',
  'key': 'を',
};
const Map<String, Object?> _leanPatternExample = {
  'text': '水{みず}を ください。',
  'en': 'Water, please.',
};
const Map<String, Object?> _leanSentence = {
  'text': '日{ひ}が 出{で}ます。',
  'en': 'The sun comes out.',
};
const Map<String, Object?> _leanTable = {
  'title': 'The te form',
  'labelCols': 1,
  'cells': [
    ['Verb', 'て form'],
    ['のむ', 'のんで'],
    ['かう', 'かって'],
  ],
  'marked': [
    [1, 1, 'む ends in んで'],
  ],
};

/// The items of a learner's own ready sheet [id] built from these lean records, as the app
/// builds them: [buildLeanSheets], marked own, then [ownSheetItems].
List<ItemDef> ownItems(
  String id, {
  List<Map<String, Object?>> items = const [],
  List<Map<String, Object?>> examples = const [],
  List<Map<String, Object?>> patterns = const [],
  List<Map<String, Object?>> tables = const [],
}) {
  final built = buildLeanSheets(LeanDoc.fromJson({
    'sheets': [
      {
        'id': id,
        'title': 'Sheet $id',
        'items': items,
        'examples': examples,
        'patterns': patterns,
        'tables': tables,
      },
    ],
  }));
  return ownSheetItems([
    for (final s in built)
      LessonSheet(
          id: s.id,
          number: null,
          title: s.title,
          lessons: s.lessons,
          own: true),
  ]);
}

BigGoal big(String id) => BigGoal(
      id: id,
      why: 'To talk.',
      endState: 'A chat.',
      startDay: 10,
      dueDay: 100,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'I am tired', action: 'do the lesson'),
    );

void main() {
  setUpAll(holdHttpRequests);

  group('Words and Grammar', () {
    test('count Mastered and studied out of the items on the sheets', () {
      final skills = coreSkillsOf(
        items: sheets,
        mastery: {
          'w1': masteredOn('w1', 40),
          'w3': waiting('w3'),
          'g2': masteredOn('g2', 41),
          // A table row is on no sheet: its Mastered is no word and no pattern.
          't1': masteredOn('t1', 42),
          'p1':
              const MasteryState(itemId: 'p1', status: MasteryStatus.learning),
        },
      );

      expect(skills.words.mastered, 1);
      expect(skills.words.studied, 2, reason: 'w1 and w3 are past Seed');
      expect(skills.words.total, 4);
      expect(skills.grammar.mastered, 1);
      expect(skills.grammar.studied, 2, reason: 'g2 and the particle p1');
      expect(skills.grammar.total, 3);
    });

    test('a Mastered item whose checks a miss reset keeps its point', () {
      final skills = coreSkillsOf(
        items: sheets,
        mastery: {'w1': resetAfterMastered('w1', 40)},
      );
      expect(skills.words.mastered, 1);
    });

    test('waiting and learning items earn no point', () {
      final skills = coreSkillsOf(
        items: sheets,
        mastery: {
          'w1': waiting('w1'),
          'w2':
              const MasteryState(itemId: 'w2', status: MasteryStatus.learning),
        },
      );
      expect(skills.words.mastered, 0);
    });

    test('meeting items adds to studied and never adds a point', () {
      final before = coreSkillsOf(items: sheets, mastery: const {});
      final after = coreSkillsOf(items: sheets, mastery: {
        for (final id in ['w1', 'w2', 'w3', 'w4', 'g1'])
          id: MasteryState(itemId: id, status: MasteryStatus.learning),
      });

      expect(before.words.studied, 0);
      expect(after.words.studied, 4);
      expect(after.grammar.studied, 1);
      expect(after.words.mastered, 0);
      expect(after.grammar.mastered, 0);
    });

    test('an item still New is not studied', () {
      final skills = coreSkillsOf(items: sheets, mastery: {
        'w1': const MasteryState(itemId: 'w1', status: MasteryStatus.neu),
      });
      expect(skills.words.studied, 0);
    });

    test('more sheets raise the totals', () {
      final two = coreSkillsOf(items: sheets, mastery: const {});
      final three =
          coreSkillsOf(items: [...sheets, ...sheetThree], mastery: const {});

      expect(two.words.total, 4);
      expect(three.words.total, 6);
      expect(two.grammar.total, 3);
      expect(three.grammar.total, 4);
    });

    test('the lines read as the spec example', () {
      expect(wordsLine(const SheetCount(mastered: 4, studied: 547, total: 632)),
          'Words: 4 Mastered. Studied: 547 of the 632 words on your sheets.');
      expect(grammarLine(const SheetCount(mastered: 1, studied: 30, total: 80)),
          'Grammar: 1 Mastered. Studied: 30 of the 80 patterns on your sheets.');
    });
  });

  group('own-sheet items count by kind (PIN-18)', () {
    /// The (Words, Kanji, Grammar) totals of [items] with no mastery.
    (int, int, int) totals(List<ItemDef> items) {
      final s = coreSkillsOf(items: items, mastery: const {});
      return (s.words.total, s.kanji.total, s.grammar.total);
    }

    test('an ItemDef is no kanji unless it says so', () {
      expect(word('w1', 1).kanji, isFalse);
      expect(sheets.where((i) => i.kanji), isEmpty);
    });

    test('a word counts toward Words', () {
      final items = ownItems('own1', items: [_leanWord]);
      expect([for (final i in items) (i.kind, i.kanji, i.sheetId)],
          [(ItemKind.word, false, 'own1')]);
      expect(totals(items), (1, 0, 0));
    });

    test('a kanji counts toward Kanji, not Words', () {
      final items = ownItems('own2', items: [_leanKanji]);
      expect(
          [for (final i in items) (i.kind, i.kanji)], [(ItemKind.word, true)],
          reason: 'ownSheetItems keeps the lean kanji kind');
      expect(totals(items), (0, 1, 0));
    });

    test('a pattern counts toward Grammar', () {
      final items = ownItems('own3', patterns: [_leanPattern]);
      expect([for (final i in items) i.kind], [ItemKind.grammar]);
      expect(totals(items), (0, 0, 1));
    });

    test('a sentence counts toward Grammar', () {
      final items = ownItems('own4', examples: [_leanSentence]);
      expect([for (final i in items) (i.id, i.kind)],
          [('own4.e0', ItemKind.grammar)]);
      expect(totals(items), (0, 0, 1));
    });

    test('a table row counts toward Grammar', () {
      final items = ownItems('own5', tables: [_leanTable]);
      expect([for (final i in items) i.kind], [ItemKind.tableRow]);
      expect(totals(items), (0, 0, 1));
    });

    test(
        'a mixed sheet counts each item by its kind beside the course, and '
        'Listening keeps its hear-card rule', () {
      final own = ownItems('mix',
          items: [_leanWord, _leanKanji],
          patterns: [_leanPattern],
          examples: [_leanPatternExample, _leanSentence],
          tables: [_leanTable]);
      final byKind = {for (final i in own) i.id: i};
      const water = 'mix.水';
      const sun = 'mix.kanji:日';
      expect(byKind.keys.toSet(), {water, sun, 'mix.p0', 'mix.e1', 'mix.t0'});
      expect(byKind[sun]!.kanji, isTrue);
      expect(byKind[water]!.kanji, isFalse);

      final skills = coreSkillsOf(items: [
        ...sheets,
        ...own
      ], mastery: {
        water: masteredOn(water, 40),
        sun: masteredOn(sun, 41),
        'mix.p0': waiting('mix.p0'),
        'mix.t0': masteredOn('mix.t0', 42),
        // A course table row still counts toward none.
        't1': masteredOn('t1', 43),
      });

      expect(skills.words.total, 4 + 1, reason: 'the course words and 水');
      expect(skills.words.mastered, 1);
      expect(skills.words.studied, 1);
      expect(skills.kanji.total, 1, reason: '日 alone');
      expect(skills.kanji.mastered, 1);
      expect(skills.kanji.studied, 1);
      expect(skills.grammar.total, 3 + 3,
          reason: 'the course grammar, the pattern, the sentence and the row');
      expect(skills.grammar.mastered, 1, reason: 'the own table row');
      expect(skills.grammar.studied, 2, reason: 'the pattern and the row');
      expect(skills.grammar.waiting, 1, reason: 'the pattern waits');

      // Listening counts the Mastered items with a hear card, whatever their kind.
      final heard = {
        for (final id in [water, sun, 'mix.t0', 't1'])
          if ([...sheets, ...own]
              .firstWhere((i) => i.id == id)
              .formats
              .contains(AttemptFormat.hear))
            id
      };
      expect(heard, contains(water), reason: 'the word has a hear card');
      expect(skills.listening.units, heard.length);
      // Conversation keeps its can-do rule: no small goal is done, so no can-do counts.
      expect(skills.conversation.units, 0);
    });
  });

  group('points', () {
    test('each Mastered item is one point, on the day it reached Mastered', () {
      final points = masteredPoints({
        'w1': masteredOn('w1', 40),
        'w2': resetAfterMastered('w2', 33),
        'w3': waiting('w3'),
      });
      expect(points.toSet(), {
        const Point(unit: 'w1', day: 40, kind: PointKind.item),
        const Point(unit: 'w2', day: 33, kind: PointKind.item),
      });
    });
  });

  group('Listening and Conversation', () {
    test('run to a named level out of 10', () {
      expect(kLevelTop, 10);
      expect(kListeningLevels, hasLength(kLevelTop));
      expect(kConversationLevels, hasLength(kLevelTop));
      // The spec's own example names level 6 of Listening.
      expect(kListeningLevels[5].name, 'slow, clear talk');
    });

    test('Listening counts Mastered items that have a hear card', () {
      final skills = coreSkillsOf(
        items: sheets,
        mastery: {
          'w1': masteredOn('w1', 40),
          // w4 has no hear card: its Mastered proves no listening.
          'w4': masteredOn('w4', 40),
          'g1': masteredOn('g1', 40),
        },
      );
      expect(skills.listening.units, 1);
      expect(skills.listening.level, 1);
    });

    test('a level is the highest whose threshold the units reach', () {
      expect(levelOf(0, kListeningLevels).level, 0);
      expect(levelOf(0, kListeningLevels).name, kNotStarted);
      for (var i = 0; i < kLevelTop; i++) {
        final at = kListeningLevels[i].units;
        expect(levelOf(at, kListeningLevels).level, i + 1);
        expect(levelOf(at, kListeningLevels).name, kListeningLevels[i].name);
        if (at > 1) expect(levelOf(at - 1, kListeningLevels).level, i);
      }
      expect(levelOf(1 << 20, kListeningLevels).level, kLevelTop);
    });

    test('the thresholds rise level by level', () {
      for (final ladder in [kListeningLevels, kConversationLevels]) {
        for (var i = 1; i < ladder.length; i++) {
          expect(ladder[i].units, greaterThan(ladder[i - 1].units));
        }
        expect(ladder.first.units, 1);
      }
    });

    /// The items of [course] with a hear card.
    List<ItemDef> hearItemsOf(ItemCatalog course) => [
          for (final i in course.items)
            if (i.formats.contains(AttemptFormat.hear)) i
        ];

    /// The item catalog of the course whose two files sit in [dir].
    ItemCatalog catalogIn(String dir) {
      Map<String, dynamic> read(String name) =>
          json.decode(File('$dir/$name').readAsStringSync())
              as Map<String, dynamic>;
      return ItemCatalog.fromDocs(
          read('jp_grammar.json'), read('jp_lessons.json'));
    }

    test('every mastered item with a hear card is one Listening unit', () {
      final course = catalogIn(kTestCourseDir);
      final hearItems = hearItemsOf(course);
      expect(hearItems, isNotEmpty);
      final skills = coreSkillsOf(
        items: course.items,
        mastery: {for (final i in hearItems) i.id: masteredOn(i.id, 40)},
      );
      expect(skills.listening.units, hearItems.length);
    });

    // Operator ruling 2026-12-04: the top Listening step must sit within the real course, so
    // a learner who masters every word with a hear card reaches level 10. The repo holds
    // no real course (D4), so this runs only where JP_COURSE_DIR names one (backstop 6).
    test('the top Listening step is reachable with the real course', () {
      final course = catalogIn(realCourseDir!);
      final hearItems = hearItemsOf(course);
      expect(kListeningLevels.last.units, lessThanOrEqualTo(hearItems.length),
          reason: 'real course items with a hear card: ${hearItems.length}');
      final skills = coreSkillsOf(
        items: course.items,
        mastery: {for (final i in hearItems) i.id: masteredOn(i.id, 40)},
      );
      expect(skills.listening.units, hearItems.length);
      expect(skills.listening.level, kLevelTop);
    }, skip: skipWithoutRealCourse);

    test('Conversation counts each done can-do once, never one not done', () {
      final goals = GoalSnapshot(bigGoals: [
        big('b'),
        big('c'),
      ], smallGoals: [
        small('greet', doneDay: 30),
        small('order', doneDay: 31),
        small('ask'),
        small('chat', doneDay: 32, big: 'c'),
      ]);
      final skills =
          coreSkillsOf(items: sheets, mastery: const {}, goals: goals);
      expect(skills.conversation.units, 3);
      expect(skills.conversation.level, 2);
    });

    test('the level line names the level', () {
      expect(
          levelLine('Listening',
              const SkillLevel(units: 210, level: 6, name: 'slow, clear talk')),
          'Listening 6 / 10: slow, clear talk');
      expect(
          levelLine('Conversation',
              const SkillLevel(units: 0, level: 0, name: kNotStarted)),
          'Conversation 0 / 10: $kNotStarted');
    });
  });

  group('the panel', () {
    testWidgets('shows the four core skill lines', (tester) async {
      const skills = CoreSkills(
        words: SheetCount(mastered: 4, studied: 547, total: 632),
        grammar: SheetCount(mastered: 1, studied: 30, total: 80),
        listening: SkillLevel(units: 210, level: 6, name: 'slow, clear talk'),
        conversation: SkillLevel(units: 0, level: 0, name: kNotStarted),
      );
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: CoreSkillsPanel(skills: skills)),
      ));

      expect(
          find.text(
              'Words: 4 Mastered. Studied: 547 of the 632 words on your sheets.'),
          findsOneWidget);
      expect(
          find.text(
              'Grammar: 1 Mastered. Studied: 30 of the 80 patterns on your sheets.'),
          findsOneWidget);
      expect(find.text('Listening 6 / 10: slow, clear talk'), findsOneWidget);
      expect(find.text('Conversation 0 / 10: $kNotStarted'), findsOneWidget);
    });
  });

  test(
      'docs/japanese-lessons.md names All goals as the core skills reader of the '
      'merged own-sheet catalog, as its source does, and Today loads none', () {
    // The oracle is the widget sources: All goals loads the core skills over the catalog it
    // merged with withOwnSheetItems. The old Japanese home, the other reader, is deleted (plan
    // 2026-12-19-navigation-and-journeys, Task 3), and the files that draw Today load no core
    // skills. Line breaks are folded, so a rewrap does not move this.
    const sources = {
      'All goals': 'lib/quiet_room/goals/all_goals_widget.dart',
    };
    for (final today in const [
      'lib/components/pages/quiet_room_today/quiet_room_today_widget.dart',
      'lib/components/pages/quiet_room_mastery/tonight_card.dart',
    ]) {
      expect(File(today).readAsStringSync(), isNot(contains('loadCoreSkills')),
          reason: '$today draws Today and loads no core skills');
    }
    for (final entry in sources.entries) {
      final code = File(entry.value).readAsStringSync();
      expect(code, contains('withOwnSheetItems(course, lessons)'),
          reason: '${entry.key} merges the own-sheet items');
      expect(code, contains('loadCoreSkills(store, catalog'),
          reason: '${entry.key} loads the core skills over the merged catalog');
    }

    final doc = File('docs/japanese-lessons.md').readAsStringSync();
    const heading = '### Items and the record';
    final start = doc.indexOf(heading);
    expect(start, isNonNegative, reason: 'the items section heading');
    final end = doc.indexOf('\n### ', start + heading.length);
    expect(end, greaterThan(start), reason: 'the heading after it');
    final section = doc.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');
    expect(
        section,
        contains('All goals loads the core skills over that merged '
            'catalog, and an own-sheet item counts by its kind: a word toward '
            'Words, a kanji (`ItemDef.kanji`) toward Kanji, and a pattern, '
            'sentence or table row toward Grammar. Listening counts a Mastered '
            'one with a hear card, as it counts a course item.'));
    expect(section, isNot(contains('count them too')),
        reason: 'the old sentence said every core skill counts them');
    expect(section, isNot(contains('adds to neither')),
        reason: 'the old sentence said Words and Grammar skip own-sheet items '
            '(plan 2026-12-26, Task 3.3)');
    expect(section, isNot(contains('Home and All goals')),
        reason: 'the Japanese home that loaded them too is deleted');
  });
}
