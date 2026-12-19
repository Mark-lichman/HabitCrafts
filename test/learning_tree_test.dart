// The tree model (plan 2026-12-16-lessons-and-learning-tree, Task 6, End state 3).
//
// From the fold's item states and the lessons, each item gets its stage (PIN-6) and its leaf
// dots, each lesson pill its tick fill (D5), each skill pill its past-Learning fill, each sheet
// its branch, and each goal with no sheet a gap. The model is pure and reads no store.
//
// Tick counts come from kFormatCreditsNeeded and check counts from kChecksToMaster, never from
// literals: code owns every rule number.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

const _pick = AttemptFormat.pick;
const _hear = AttemptFormat.hear;
const _say = AttemptFormat.say;
const _write = AttemptFormat.write;

int _need(AttemptFormat f) => kFormatCreditsNeeded[f]!;

/// A template of each format, so a credit reads back as that format.
const Map<AttemptFormat, String> _templateOf = {
  _pick: 'choose',
  _hear: 'hear',
  _say: 'sayCard',
  _write: 'fill',
};

/// [n] credits in [f], each on its own day.
List<ClearRef> _credits(AttemptFormat f, int n) => [
      for (var d = 0; d < n; d++)
        ClearRef(
            day: 100 + d,
            template: _templateOf[f]!,
            production: f != _pick,
            probeId: '${f.name}$d'),
    ];

MasteryState _learning(String id, Map<AttemptFormat, int> ticks) =>
    MasteryState(
      itemId: id,
      status: MasteryStatus.learning,
      credits: [for (final e in ticks.entries) ..._credits(e.key, e.value)],
    );

/// An item past Learning with every needed tick of [formats] and [checks] right checks.
MasteryState _past(String id, Set<AttemptFormat> formats,
        {int checks = 0, MasteryStatus status = MasteryStatus.waiting}) =>
    MasteryState(
      itemId: id,
      status: status,
      credits: [for (final f in formats) ..._credits(f, _need(f))],
      leftLearningOn: 110,
      checks: checks,
      checkFrom: 110,
    );

/// A try of [kind] on [itemId] in [format] (null for a try with no answer).
LessonTry _try(TryKind kind, String itemId, AttemptFormat? format) => LessonTry(
    kind: kind, itemId: itemId, format: format, prompt: '', answer: '');

/// A word lesson: each word gets a new card and one try in each of pick, hear and say.
Lesson _wordLesson(String sheetId, int number, List<String> words) => Lesson(
      sheetId: sheetId,
      number: number,
      items: [
        for (final w in words)
          LessonItem(id: w, kind: LessonItemKind.word, label: w),
      ],
      tries: [
        for (final w in words) ...[
          _try(TryKind.newCard, w, null),
          _try(TryKind.pickMeaning, w, _pick),
          _try(TryKind.hearPick, w, _hear),
          _try(TryKind.sayIt, w, _say),
        ],
      ],
      minutes: 10,
    );

const Set<AttemptFormat> _wordFormats = {_pick, _hear, _say};

int get _wordNeed => _wordFormats.map(_need).reduce((a, b) => a + b);

/// A catalog stand-in where every item is a word of [_wordFormats].
Set<AttemptFormat>? _wordFormatsOf(String _) => _wordFormats;

Map<String, Object?> _readJson(String path) =>
    json.decode(disk.readText(path)) as Map<String, Object?>;

/// The item catalog of the made-up course, as the app builds it.
final ItemCatalog _catalog = ItemCatalog.fromDocs(
    _readJson('$kTestCourseDir/jp_grammar.json'),
    _readJson('$kTestCourseDir/jp_lessons.json'));

/// The made-up course cut into lessons, as the app cuts it.
final List<LessonSheet> _courseSheets = buildCourseSheets(
    JpLessonsDoc.fromJson(_readJson('$kTestCourseDir/jp_lessons.json')),
    JpGrammarDoc.fromJson(_readJson('$kTestCourseDir/jp_grammar.json')));

/// The catalog's formats of item [id], as callers pass them.
Set<AttemptFormat>? _catalogFormatsOf(String id) => _catalog.byId(id)?.formats;

SmallGoal _skill(String id, List<String> itemIds,
        {List<String> gate = const [], int? doneDay}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'big',
      canDo: 'can do $id',
      itemIds: itemIds,
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: '',
      successQuestions: const [],
      gate: gate,
      doneDay: doneDay,
    );

void main() {
  group('the stage of an item (PIN-6)', () {
    test('seed is Not met: no state, or New', () {
      expect(stageOf(null), ItemStage.seed);
      expect(stageOf(const MasteryState.initial('a')), ItemStage.seed);
    });

    test('leaves is Learning, with or without ticks', () {
      expect(stageOf(_learning('a', const {})), ItemStage.leaves);
      expect(stageOf(_learning('a', {_pick: 1})), ItemStage.leaves);
    });

    test('bud is past Learning with no check yet', () {
      expect(stageOf(_past('a', _wordFormats)), ItemStage.bud);
    });

    test('petals is past Learning with a check passed', () {
      for (var c = 1; c < kChecksToMaster; c++) {
        final s = _past('a', _wordFormats, checks: c);
        expect(stageOf(s), ItemStage.petals, reason: 'checks $c');
        expect(itemGrowthOf('a', s, _wordFormats).petals, c);
      }
    });

    test('blossom is Mastered, and stays after a miss resets the checks', () {
      expect(
          stageOf(_past('a', _wordFormats,
              checks: kChecksToMaster, status: MasteryStatus.mastered)),
          ItemStage.blossom);
      final reset =
          _past('a', _wordFormats, checks: 0, status: MasteryStatus.mastered);
      expect(stageOf(reset), ItemStage.blossom);
      expect(itemGrowthOf('a', reset, _wordFormats).petals, kChecksToMaster);
    });

    test('an old-rule Shaky state reads as a blossom', () {
      expect(stageOf(_past('a', _wordFormats, status: MasteryStatus.shaky)),
          ItemStage.blossom);
    });

    test('a missed check sends the item back to leaves, all empty', () {
      const s = MasteryState(itemId: 'a', status: MasteryStatus.learning);
      final g = itemGrowthOf('a', s, _wordFormats);
      expect(g.stage, ItemStage.leaves);
      expect(g.leaves.every((l) => l.have == 0), isTrue);
      expect(g.petals, 0);
    });
  });

  group('the leaf dots of an item', () {
    test('one leaf per format the item has, in format order', () {
      final g = itemGrowthOf('a', null, {_say, _pick, _hear});
      expect(g.leaves.map((l) => l.format), [_pick, _hear, _say]);
      expect(g.leaves.map((l) => l.need),
          [_need(_pick), _need(_hear), _need(_say)]);
      expect(g.leaves.every((l) => l.have == 0), isTrue);
    });

    test('a leaf fills as its format earns ticks, capped at its need', () {
      final s = _learning('a', {_hear: 1, _pick: _need(_pick) + 2});
      final g = itemGrowthOf('a', s, _wordFormats);
      final byFormat = {for (final l in g.leaves) l.format: l};
      expect(byFormat[_pick]!.have, _need(_pick));
      expect(byFormat[_pick]!.full, isTrue);
      expect(byFormat[_hear]!.have, 1);
      expect(byFormat[_hear]!.full, isFalse);
      expect(byFormat[_say]!.have, 0);
      expect(g.ticks, _need(_pick) + 1);
      expect(g.need, _wordNeed);
    });

    test('a tick in a format the item lacks grows no leaf', () {
      final g = itemGrowthOf('a', _learning('a', {_write: 2}), _wordFormats);
      expect(g.leaves.map((l) => l.format), isNot(contains(_write)));
      expect(g.ticks, 0);
    });

    test('an item past Learning has every leaf full', () {
      const s = MasteryState(
          itemId: 'a', status: MasteryStatus.waiting, leftLearningOn: 1);
      final g = itemGrowthOf('a', s, _wordFormats);
      expect(g.leaves.every((l) => l.full), isTrue);
      expect(g.ticks, g.need);
    });
  });

  group('a lesson pill fills by its items\' Learning ticks (D5, PIN-5)', () {
    final lesson = _wordLesson('S1', 1, ['a', 'b']);
    final sheet =
        LessonSheet(id: 'S1', number: 1, title: 'One', lessons: [lesson]);

    LessonPill pillOf(Map<String, MasteryState> mastery,
            {Set<String> done = const {}}) =>
        learningTreeOf(
                sheets: [sheet],
                mastery: mastery,
                formatsOf: _wordFormatsOf,
                lessonsDone: done)
            .branches
            .single
            .pills
            .single;

    test('an unmet lesson is empty and growing', () {
      final p = pillOf(const {});
      expect(p.ticks, 0);
      expect(p.need, 2 * _wordNeed);
      expect(p.fill, 0);
      expect(p.status, SkillStatus.growing);
      expect(p.firstRunDone, isFalse);
      expect(p.items.map((i) => i.stage), [ItemStage.seed, ItemStage.seed]);
    });

    test('each tick grows the fill, though no item has left Learning', () {
      final one = pillOf({
        'a': _learning('a', {_pick: 1})
      });
      expect(one.ticks, 1);
      expect(one.fill, closeTo(1 / (2 * _wordNeed), 1e-9));
      final more = pillOf({
        'a': _learning('a', {_pick: 1, _hear: 2}),
        'b': _learning('b', {_say: 1}),
      });
      expect(more.ticks, 4);
      expect(more.fill, greaterThan(one.fill));
      expect(more.status, SkillStatus.growing);
    });

    test('the leaves come from the caller\'s formats, never the tries', () {
      // The lesson tries pick, hear and say for both words. Item a has pick and write,
      // and the catalog knows no b, so b grows no leaf.
      final tree = learningTreeOf(
        sheets: [sheet],
        mastery: const {},
        formatsOf: (id) => id == 'a' ? {_pick, _write} : null,
      );
      final p = tree.branches.single.pills.single;
      expect(p.items.first.leaves.map((l) => l.format), [_pick, _write]);
      expect(p.items.last.leaves, isEmpty);
      expect(p.need, _need(_pick) + _need(_write));
    });

    test('every item past Learning fills the pill and makes it ready', () {
      final p = pillOf({
        'a': _past('a', _wordFormats),
        'b': _past('b', _wordFormats, checks: 1),
      });
      expect(p.fill, 1);
      expect(p.status, SkillStatus.ready);
    });

    test('every item Mastered makes the pill done', () {
      final p = pillOf({
        'a': _past('a', _wordFormats,
            checks: kChecksToMaster, status: MasteryStatus.mastered),
        'b': _past('b', _wordFormats,
            checks: kChecksToMaster, status: MasteryStatus.mastered),
      });
      expect(p.status, SkillStatus.done);
    });

    test('the first run reads from the lessons done, and moves no fill', () {
      final p = pillOf(const {}, done: {lesson.id});
      expect(p.firstRunDone, isTrue);
      expect(p.fill, 0);
    });
  });

  group('a skill pill fills by its items past Learning', () {
    test('ticks fill a lesson pill but not a skill pill on the same items', () {
      final lesson = _wordLesson('S1', 1, ['a', 'b']);
      final mastery = {
        'a': _learning('a', {_pick: 1, _hear: 1}),
        'b': _learning('b', {_say: 1}),
      };
      final tree = learningTreeOf(
        sheets: [
          LessonSheet(id: 'S1', number: 1, title: '', lessons: [lesson])
        ],
        mastery: mastery,
        formatsOf: _wordFormatsOf,
        smallGoals: [
          _skill('k', ['a', 'b'])
        ],
      );
      expect(tree.branches.single.pills.single.fill, greaterThan(0));
      final skill = tree.skills.single;
      expect(skill.past, 0);
      expect(skill.total, 2);
      expect(skill.fill, 0);
      expect(skill.status, SkillStatus.growing);
    });

    test('an item past Learning moves the skill pill, Mastered or not', () {
      final tree = learningTreeOf(
        sheets: const [],
        mastery: {
          'a': _past('a', _wordFormats),
          'b': _past('b', _wordFormats,
              checks: kChecksToMaster, status: MasteryStatus.mastered),
        },
        formatsOf: _wordFormatsOf,
        smallGoals: [
          _skill('k', ['a', 'b', 'c'])
        ],
      );
      final skill = tree.skills.single;
      expect(skill.past, 2);
      expect(skill.fill, closeTo(2 / 3, 1e-9));
      expect(skill.status, SkillStatus.growing);
    });

    test('skill pills keep the skill tree\'s four states', () {
      final all = [
        _skill('done', ['a'], doneDay: 5),
        _skill('ready', ['a']),
        _skill('growing', ['a', 'b']),
        _skill('locked', ['b'], gate: ['growing']),
      ];
      final tree = learningTreeOf(
        sheets: const [],
        mastery: {'a': _past('a', _wordFormats)},
        formatsOf: _wordFormatsOf,
        smallGoals: all,
      );
      expect({
        for (final s in tree.skills) s.skill.id: s.status
      }, {
        'done': SkillStatus.done,
        'ready': SkillStatus.ready,
        'growing': SkillStatus.growing,
        'locked': SkillStatus.locked,
      });
    });

    test('a skill with no items has an empty fill', () {
      final tree = learningTreeOf(
          sheets: const [],
          mastery: const {},
          formatsOf: _wordFormatsOf,
          smallGoals: [_skill('k', [])]);
      expect(tree.skills.single.fill, 0);
    });
  });

  group('branches and gaps', () {
    test('each sheet is one branch, its lessons as pills in sheet order', () {
      final s1 = LessonSheet(id: 'S1', number: 1, title: 'One', lessons: [
        _wordLesson('S1', 1, ['a']),
        _wordLesson('S1', 2, ['b']),
      ]);
      final s2 = LessonSheet(id: 'S2', number: 2, title: 'Two', lessons: [
        _wordLesson('S2', 1, ['c']),
      ]);
      final tree = learningTreeOf(
          sheets: [s1, s2], mastery: const {}, formatsOf: _wordFormatsOf);
      expect(tree.branches.map((b) => b.sheet.id), ['S1', 'S2']);
      expect(
          tree.branches.first.pills.map((p) => p.lesson.id), ['S1.1', 'S1.2']);
      expect(tree.branches.last.pills.map((p) => p.lesson.id), ['S2.1']);
    });

    test('the branch fill sums its pills\' ticks', () {
      final s1 = LessonSheet(id: 'S1', number: 1, title: '', lessons: [
        _wordLesson('S1', 1, ['a']),
        _wordLesson('S1', 2, ['b']),
      ]);
      final tree = learningTreeOf(
        sheets: [s1],
        mastery: {
          'a': _learning('a', {_pick: 1}),
          'b': _past('b', _wordFormats)
        },
        formatsOf: _wordFormatsOf,
      );
      final b = tree.branches.single;
      expect(b.ticks, 1 + _wordNeed);
      expect(b.need, 2 * _wordNeed);
    });

    test('a goal with no sheet is a gap, and a goal with one is not', () {
      final sheet = LessonSheet(id: 'S1', number: 1, title: '', lessons: [
        _wordLesson('S1', 1, ['a', 'b'])
      ]);
      final tree = learningTreeOf(
        sheets: [sheet],
        mastery: const {},
        formatsOf: _wordFormatsOf,
        smallGoals: [
          _skill('covered', ['a', 'x']),
          _skill('uncovered', ['x', 'y']),
          _skill('empty', []),
        ],
      );
      expect(tree.gaps.map((g) => g.skill.id), ['uncovered', 'empty']);
      expect(tree.isEmpty, isFalse);
    });

    test('with no sheet, every goal is a gap and the tree is empty', () {
      final tree = learningTreeOf(
          sheets: const [],
          mastery: const {},
          formatsOf: _wordFormatsOf,
          smallGoals: [
            _skill('k', ['a'])
          ]);
      expect(tree.branches, isEmpty);
      expect(tree.gaps.map((g) => g.skill.id), ['k']);
      expect(tree.isEmpty, isTrue);
    });

    test('an item looks up its growth on the tree', () {
      final sheet = LessonSheet(id: 'S1', number: 1, title: '', lessons: [
        _wordLesson('S1', 1, ['a'])
      ]);
      final tree = learningTreeOf(
          sheets: [sheet],
          mastery: {'a': _past('a', _wordFormats)},
          formatsOf: _wordFormatsOf);
      expect(tree.item('a')!.stage, ItemStage.bud);
      expect(tree.item('nope'), isNull);
    });
  });

  group('the made-up course', () {
    /// The ticks the catalog says [itemIds] need: one leaf per catalog format.
    int catalogNeed(Iterable<String> itemIds) => [
          for (final id in itemIds)
            for (final f in _catalogFormatsOf(id) ?? const <AttemptFormat>{})
              _need(f)
        ].fold(0, (a, b) => a + b);

    test('every lean sheet is a branch of seed items in lesson order', () {
      final doc = LeanDoc.fromJson(_readJson(kLeanFixturePath));
      final sheets = buildLeanSheets(doc);
      final tree = learningTreeOf(
          sheets: sheets, mastery: const {}, formatsOf: _catalogFormatsOf);
      expect(tree.branches.map((b) => b.sheet.id), sheets.map((s) => s.id));
      for (final (k, b) in tree.branches.indexed) {
        expect(b.pills.map((p) => p.lesson.id),
            sheets[k].lessons.map((l) => l.id));
        for (final p in b.pills) {
          expect(p.items.map((i) => i.itemId), p.lesson.items.map((i) => i.id));
          expect(p.items.every((i) => i.stage == ItemStage.seed), isTrue);
          expect(p.fill, 0);
          // The leaves follow the catalog, never the lesson's tries.
          expect(p.need, catalogNeed(p.lesson.items.map((i) => i.id)),
              reason: p.lesson.id);
        }
      }
    });

    test('every course lesson pill needs the ticks its catalog formats need',
        () {
      final tree = learningTreeOf(
          sheets: _courseSheets,
          mastery: const {},
          formatsOf: _catalogFormatsOf);
      expect(tree.branches, isNotEmpty);
      for (final b in tree.branches) {
        for (final p in b.pills) {
          expect(p.need, catalogNeed(p.lesson.items.map((i) => i.id)),
              reason: p.lesson.id);
          expect(p.need, greaterThan(0), reason: p.lesson.id);
        }
      }
    });

    test('a word with a typed probe in the catalog shows a write leaf', () {
      // The word lesson tries pick, hear and say, but the catalog's typed probe gives the
      // word a write format, and the fold's Learning exit asks for it.
      final pill = [
        for (final b in learningTreeOf(
                sheets: _courseSheets,
                mastery: const {},
                formatsOf: _catalogFormatsOf)
            .branches)
          ...b.pills
      ].firstWhere((p) => p.lesson.items.any((i) {
            final def = _catalog.byId(i.id);
            return def != null &&
                def.kind == ItemKind.word &&
                def.formats.contains(_write);
          }));
      final word = pill.items.firstWhere((i) {
        final def = _catalog.byId(i.itemId);
        return def != null && def.kind == ItemKind.word;
      });
      final formats = _catalog.byId(word.itemId)!.formats;
      expect(formats, contains(_write));
      expect(word.leaves.map((l) => l.format), contains(_write));
      expect(word.leaves.map((l) => l.format).toSet(), formats);

      // A write tick grows the word's write leaf and the lesson pill's fill.
      final before = pill.fill;
      final after = learningTreeOf(
        sheets: _courseSheets,
        mastery: {
          word.itemId: _learning(word.itemId, {_write: 1})
        },
        formatsOf: _catalogFormatsOf,
      );
      final grown = after.item(word.itemId)!;
      expect(grown.leaves.firstWhere((l) => l.format == _write).have, 1);
      final grownPill = [for (final b in after.branches) ...b.pills]
          .firstWhere((p) => p.lesson.id == pill.lesson.id);
      expect(grownPill.ticks, 1);
      expect(grownPill.fill, closeTo(1 / pill.need, 1e-9));
      expect(grownPill.fill, greaterThan(before));
    });
  });

  test('the model is pure: it imports no store and reads no clock', () {
    final src =
        File('lib/quiet_room/tree/learning_tree.dart').readAsStringSync();
    expect(src, isNot(contains('jp_store')));
    expect(src, isNot(contains('DateTime.now')));
    expect(src, isNot(contains('Random')));
    expect(src, isNot(contains("package:flutter/")));
  });
}
