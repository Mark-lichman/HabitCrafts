// Lesson building (plan 2026-12-16-lessons-and-learning-tree, Task 4, End state 2).
//
// Every made-up course sheet cuts into lessons in sheet order, each estimate aimed at the
// lesson minutes target, no lesson past 15 minutes, a pattern split only when it is too big
// for one lesson (#568), and a text try in place of every missing picture (PIN-2, PIN-8). The made-up course is the test course in
// test/fixtures/course/ and the lean records in pipeline/jp/tests/fixtures/course/.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_tries.dart'
    show ruleCardsOf;

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

/// The test course's words and grammar files, read from disk.
(JpLessonsDoc, JpGrammarDoc) _testCourse() => (
      JpLessonsDoc.fromJson(
          json.decode(disk.readText('$kTestCourseDir/$kCourseLessonsFile'))
              as Map<String, Object?>),
      JpGrammarDoc.fromJson(
          json.decode(disk.readText('$kTestCourseDir/$kCourseGrammarFile'))
              as Map<String, Object?>),
    );

/// The test course's grammar file with the choose questions of point mari.L26.1 edited
/// to the option shapes in [_thinOptions], keyed by prompt. A hand-edited course file:
/// no fixture has these shapes.
JpGrammarDoc _thinChooseGrammar() {
  final raw = json.decode(disk.readText('$kTestCourseDir/$kCourseGrammarFile'))
      as Map<String, Object?>;
  final lesson = (raw['grammar']! as List)
      .cast<Map<String, Object?>>()
      .firstWhere((l) => l['lesson'] == 26);
  final point = (lesson['points']! as List)
      .cast<Map<String, Object?>>()
      .firstWhere((p) => p['id'] == 'mari.L26.1');
  final practice = (point['practice']! as List).cast<Map<String, Object?>>();
  final choose = practice.firstWhere((q) => q['kind'] == 'choose');
  practice
    ..removeWhere((q) => q['kind'] == 'choose')
    ..addAll([
      for (final e in _thinOptions.entries)
        {
          for (final f in choose.entries)
            if (f.key != 'options' && f.key != 'prompt') f.key: f.value,
          'prompt': e.key,
          if (e.value != null) 'options': e.value,
        },
    ]);
  return JpGrammarDoc.fromJson(raw);
}

/// Choose questions by prompt, each with its options value; null means no options key.
const Map<String, Object?> _thinOptions = {
  'one ＿＿': ['のむ'],
  'none ＿＿': <String>[],
  'one string ＿＿': ['のむ', 7],
  'no key ＿＿': null,
  'not a list ＿＿': 'のむ',
  'two ＿＿': ['のむ', 'のみます'],
};

LeanDoc _leanFixture() => LeanDoc.fromJson(
    json.decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>);

/// The made-up course with the contract v2 records of `test_lean.py` (V2_KANJI,
/// V2_CORRECTION, V2_TABLE) added to its sheet L02 (plan 2026-12-16-sheet-upload-and-
/// extraction, Task 15, D13): a kanji item, a correction and a table with three label
/// columns. Both builders pin the same choices on them.
LeanDoc _v2Fixture() {
  final raw =
      json.decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>;
  final sheet = (raw['sheets']! as List).first as Map<String, Object?>;
  (sheet['items']! as List).add({
    'id': 'L02_k_hi',
    'kind': 'kanji',
    'surface': '日',
    'kana': 'ひ',
    'en': 'sun; day',
    'on': ['ニチ', 'ジツ'],
    'kun': ['ひ', 'か'],
    'strokes': 4,
  });
  (sheet['examples']! as List).add({
    'text': '映画館{えいがかん}へ 行{い}きました。',
    'en': 'I went to the cinema.',
    'wrong': '映画館{えいがかん}を 行{い}きました。',
    'why': '行く takes へ or に, not を.',
  });
  (sheet['tables']! as List).add({
    'title': 'The te form',
    'labelCols': 3,
    'cells': [
      ['Group', 'Ending', 'Verb', 'て form', 'た form'],
      ['u-verb', 'う・つ・る', 'かう', 'かって', 'かった'],
      ['u-verb', 'む・ぶ・ぬ', 'のむ', 'のんで', 'のんだ'],
      ['u-verb', 'く', 'かく', 'かいて', 'かいた'],
      ['exception', 'く', '行{い}く', '行{い}って', '行{い}った'],
    ],
    'marked': [
      [4, 3, '行く is the one く verb that takes って'],
    ],
  });
  return LeanDoc.fromJson(raw);
}

/// A made-up sheet of [words] words, then one pattern whose examples use the words
/// numbered in [patternWords].
LeanSheet _bigSheet(int words, {List<int> patternWords = const []}) {
  final items = [
    for (var i = 0; i < words; i++)
      {
        'id': 'B_$i',
        'kind': 'vocabulary',
        'surface': 'ことば${'あいうえおかきくけこさしすせそたちつてとなにぬねの'[i % 25]}$i',
        'kana': 'ことば${'あいうえおかきくけこさしすせそたちつてとなにぬねの'[i % 25]}',
        'en': 'word $i',
      },
  ];
  return LeanSheet.fromJson({
    'id': 'B01',
    'title': 'Made-up big sheet',
    'items': items,
    'examples': [
      if (patternWords.isNotEmpty)
        {
          'text':
              '${patternWords.map((i) => items[i]['surface']).join(' ')} を みます。',
          'en': 'I see them.',
        },
    ],
    'patterns': [
      if (patternWords.isNotEmpty)
        {'pattern': 'N を みます', 'explain': 'を marks the thing.', 'key': 'を'},
    ],
    'tables': [],
  });
}

/// The three-kana form of made-up word [i]: no form holds another, so an example uses a
/// word only when it prints it.
String _fitKana(int i) {
  const k = 'あいうえおかきくけこさしすせそたちつてと';
  return '${k[i ~/ k.length]}${k[i % k.length]}ぽ';
}

/// A made-up sheet of [words] words, each with its own form ([_fitKana]), then one pattern
/// with one example per entry of [examples], each example using the words it lists.
LeanSheet _fitSheet(int words, {List<List<int>> examples = const []}) =>
    LeanSheet.fromJson({
      'id': 'F01',
      'title': 'Made-up fit sheet',
      'items': [
        for (var i = 0; i < words; i++)
          {
            'id': 'F_$i',
            'kind': 'vocabulary',
            'surface': _fitKana(i),
            'kana': _fitKana(i),
            'en': 'word $i',
          },
      ],
      'examples': [
        for (final (n, used) in examples.indexed)
          {
            'text': '${used.map(_fitKana).join(' ')} を みます。',
            'en': 'I see them, $n.',
          },
      ],
      'patterns': [
        if (examples.isNotEmpty)
          {'pattern': 'N を みます', 'explain': 'を marks the thing.', 'key': 'を'},
      ],
      'tables': [],
    });

/// The keys of [_crossSheet]'s patterns, by pattern number: no [_fitKana] form holds one.
const List<String> _crossKeys = ['を', 'が', 'に', 'で'];

/// A made-up sheet of [words] words ([_fitKana]), then one pattern per entry of
/// [patterns], pattern `p$k` keyed by `_crossKeys[k]` with one example using the words
/// its entry lists.
LeanSheet _crossSheet(int words, List<List<int>> patterns) =>
    LeanSheet.fromJson({
      'id': 'F01',
      'title': 'Made-up crossed sheet',
      'items': [
        for (var i = 0; i < words; i++)
          {
            'id': 'F_$i',
            'kind': 'vocabulary',
            'surface': _fitKana(i),
            'kana': _fitKana(i),
            'en': 'word $i',
          },
      ],
      'examples': [
        for (final (k, used) in patterns.indexed)
          {
            'text': '${used.map(_fitKana).join(' ')} ${_crossKeys[k]} みます。',
            'en': 'I see them, $k.',
          },
      ],
      'patterns': [
        for (final (k, _) in patterns.indexed)
          {
            'pattern': 'N ${_crossKeys[k]} みます',
            'explain': '${_crossKeys[k]} marks it.',
            'key': _crossKeys[k],
          },
      ],
      'tables': [],
    });

/// Checks that no try of pattern `F01.p$k` runs in a lesson before the lesson that holds
/// each word of [patterns]' entry k.
void _expectWordsFirst(LessonSheet sheet, List<List<int>> patterns) {
  final ls = sheet.lessons;
  int lessonOf(String word) =>
      ls.indexWhere((l) => l.items.any((i) => i.id == word));
  for (final (k, used) in patterns.indexed) {
    final first =
        ls.indexWhere((l) => l.tries.any((t) => t.itemId == 'F01.p$k'));
    expect(first, isNot(-1), reason: 'p$k has tries');
    for (final w in used) {
      final at = lessonOf('F_$w');
      expect(at, isNot(-1), reason: 'F_$w is taught');
      expect(at, lessThanOrEqualTo(first),
          reason: 'p$k runs in lesson ${first + 1} before F_$w');
    }
  }
}

/// A made-up sheet that is one table and nothing else, with [marked] marked cells, each
/// with other choices in its column: a 1-item sheet such as number.pdf (#568).
LeanSheet _tableSheet(int marked) {
  final rows = marked;
  return LeanSheet.fromJson({
    'id': 'T01',
    'title': 'Made-up table sheet',
    'items': [],
    'examples': [],
    'patterns': [],
    'tables': [
      {
        'title': 'Numbers',
        'cells': [
          ['', 'A', 'B'],
          for (var i = 1; i <= rows; i++) ['r$i', 'a$i', 'b$i'],
        ],
        'marked': [
          for (var i = 1; i <= marked; i++) [i, 1 + (i % 2)],
        ],
      },
    ],
  });
}

/// The fewest tries a lesson of the lesson minutes target holds.
const int _minTries = kLessonMinMinutes * 60 ~/ kSecondsPerTry;

/// The most tries a lesson of the lesson minutes target holds.
const int _maxTries = kLessonMaxMinutes * 60 ~/ kSecondsPerTry;

/// Checks the cut's merge rule on [sheet]: a lesson under the target that is not the last
/// stands only because the next lesson would run past [_maxTries] with it.
void _expectMergeRule(LessonSheet sheet) {
  final ls = sheet.lessons;
  for (var i = 0; i + 1 < ls.length; i++) {
    if (ls[i].tries.length >= _minTries) continue;
    expect(ls[i].tries.length + ls[i + 1].tries.length, greaterThan(_maxTries),
        reason: '${ls[i].id} is short and fits into ${ls[i + 1].id}');
  }
}

/// Checks that no lesson of [sheet] runs past the lesson minutes target.
void _expectNoneLong(LessonSheet sheet) {
  for (final l in sheet.lessons) {
    expect(l.minutes, lessThanOrEqualTo(kLessonMaxMinutes), reason: l.id);
    expect(l.shownMinutes, lessThanOrEqualTo(kLessonMaxMinutes), reason: l.id);
  }
}

/// Every try of [sheet]'s lessons, lesson by lesson.
List<LessonTry> _allTries(LessonSheet sheet) =>
    [for (final l in sheet.lessons) ...l.tries];

/// The item ids of [sheet]'s lessons in order, each id once, as the lessons first meet them.
List<String> _itemOrder(LessonSheet sheet) {
  final seen = <String>[];
  for (final l in sheet.lessons) {
    for (final i in l.items) {
      if (!seen.contains(i.id)) seen.add(i.id);
    }
  }
  return seen;
}

void main() {
  group('the lesson minutes target', () {
    test('is 10 to 15 minutes, and a try takes its share of a minute', () {
      expect(kLessonMinMinutes, 10);
      expect(kLessonMaxMinutes, 15);
      expect(kSecondsPerTry, greaterThan(0));
      // The docs name the target by this constant, so a rename fails to compile here.
      expect(kLessonTargetMinutes, (kLessonMinMinutes, kLessonMaxMinutes));
    });

    test('a lesson estimate is its try count times the seconds per try', () {
      final sheet = buildLeanSheets(_leanFixture()).first;
      for (final l in sheet.lessons) {
        expect(l.minutes, l.tries.length * kSecondsPerTry / 60);
      }
    });
  });

  group('the test course, from the existing course files', () {
    late List<LessonSheet> sheets;
    late JpLessonsDoc words;
    late JpGrammarDoc grammar;

    setUp(() {
      (words, grammar) = _testCourse();
      sheets = buildCourseSheets(words, grammar);
    });

    test('gives one sheet per lesson number, in number order', () {
      final numbers = {
        ...words.lessons.map((l) => l.lesson),
        ...grammar.lessons.map((l) => l.lesson),
      }.toList()
        ..sort();
      expect(sheets.map((s) => s.number), numbers);
      expect(sheets.map((s) => s.id),
          numbers.map((n) => 'L${n.toString().padLeft(2, '0')}'));
    });

    test('every sheet has lessons, each with tries', () {
      for (final s in sheets) {
        expect(s.lessons, isNotEmpty, reason: s.id);
        for (final l in s.lessons) {
          expect(l.tries, isNotEmpty, reason: l.id);
          expect(l.sheetId, s.id);
        }
        expect(s.lessons.map((l) => l.number),
            List.generate(s.lessons.length, (i) => i + 1));
      }
    });

    test('every word of a sheet is taught, in sheet order', () {
      for (final w in words.lessons) {
        final sheet = sheets.firstWhere((s) => s.number == w.lesson);
        final taught =
            _itemOrder(sheet).where((id) => !id.startsWith('mari.')).toList();
        expect(taught, w.items.map((i) => i.itemId), reason: sheet.id);
      }
    });

    test('a sheet over the target cuts into lessons, none past it but the last',
        () {
      final big = sheets.firstWhere((s) => s.number == 6);
      expect(big.lessons.length, greaterThan(1),
          reason: 'lesson 6 holds 14 words, past 15 minutes as one lesson');
      for (final l in big.lessons.take(big.lessons.length - 1)) {
        expect(l.minutes, lessThanOrEqualTo(kLessonMaxMinutes), reason: l.id);
        expect(l.minutes, greaterThanOrEqualTo(kLessonMinMinutes),
            reason: l.id);
      }
    });

    test('a grammar point stays in one lesson with the words its examples use',
        () {
      for (final s in sheets) {
        for (final l in s.lessons) {
          for (final item
              in l.items.where((i) => i.kind == LessonItemKind.pattern)) {
            // Every try of the pattern sits in this lesson.
            final elsewhere = s.lessons
                .where((o) => o != l)
                .expand((o) => o.tries)
                .where((t) => t.itemId == item.id);
            expect(elsewhere, isEmpty, reason: '${item.id} split');
          }
        }
      }
    });

    test('a grammar point gets its rule card and its fill tries', () {
      final s = sheets.firstWhere((s) => s.number == 26);
      final point = grammar.lessons
          .firstWhere((g) => g.lesson == 26)
          .points
          .firstWhere((p) => p.id == 'mari.L26.1');
      final tries = _allTries(s).where((t) => t.itemId == point.id).toList();
      expect(tries.first.kind, TryKind.ruleCard);
      expect(tries.first.format, isNull);
      final fills = tries.where((t) => t.kind == TryKind.fillKey).toList();
      expect(fills.map((t) => t.answer), point.practice.map((p) => p.answer));
      expect(fills.first.format, AttemptFormat.write,
          reason: 'a fill question is typed');
      expect(fills.first.accepted, ['なんですよ'],
          reason: 'an accepted answer of the practice item counts as right');
      expect(fills.first.inMissesRound().accepted, ['なんですよ'],
          reason: 'the misses round keeps the accepted answers');
      expect(
          fills.map((t) => t.accepted), point.practice.map((p) => p.accepted));
      expect(fills[1].format, AttemptFormat.pick,
          reason: 'a choose question is picked');
      expect(fills[1].choices, ['のむ', 'のみます', 'のんで']);
      final builds = tries.where((t) => t.kind == TryKind.buildTiles).toList();
      expect(builds.map((t) => t.tiles),
          point.examples.map((e) => e.jp.split(' ')));
    });

    test('a word without a picture gets text tries in its place (PIN-8)', () {
      final s = sheets.firstWhere((s) => s.number == 33);
      final ochiru = _allTries(s).where((t) => t.itemId == 'w.ochiru');
      final card = ochiru.firstWhere((t) => t.kind == TryKind.newCard);
      expect(card.picture, isNull);
      expect(card.choiceMode, ChoiceMode.text,
          reason: 'the new card shows the word large');
      final hear = ochiru.firstWhere((t) => t.kind == TryKind.hearPick);
      expect(hear.choiceMode, ChoiceMode.english);
      expect(hear.choices.first, 'to fall');
    });

    test('a word with a picture shows it on its new card and hear choices', () {
      final s = sheets.firstWhere((s) => s.number == 2);
      final cat = _allTries(s).where((t) => t.itemId == 'L02_00');
      final card = cat.firstWhere((t) => t.kind == TryKind.newCard);
      expect(card.picture, 'L02_00.webp');
      expect(card.choiceMode, ChoiceMode.picture);
      final hear = cat.firstWhere((t) => t.kind == TryKind.hearPick);
      expect(hear.choiceMode, ChoiceMode.picture);
      expect(hear.choicePictures, everyElement(isNotNull));
      expect(hear.choicePictures.first, 'L02_00.webp');
    });
  });

  group('the lean records of the made-up pipeline course', () {
    late List<LessonSheet> sheets;

    setUp(() => sheets = buildLeanSheets(_leanFixture()));

    test('keep their sheet order', () {
      expect(sheets.map((s) => s.id), ['L02', 'L03']);
      expect(sheets.first.title, 'Made-up sheet: pets and drinks');
    });

    test('teach every item in sheet order', () {
      final doc = _leanFixture();
      for (final s in sheets) {
        final lean = doc.sheets.firstWhere((l) => l.id == s.id);
        final words = _itemOrder(s)
            .where((id) => lean.items.any((i) => i.itemId(lean.id) == id));
        expect(words, lean.items.map((i) => i.itemId(lean.id)));
      }
    });

    test('a word gets a new card, pick the meaning, hear and pick, and say it',
        () {
      final tries =
          _allTries(sheets.first).where((t) => t.itemId == 'L02_00').toList();
      expect(tries.map((t) => t.kind), [
        TryKind.newCard,
        TryKind.pickMeaning,
        TryKind.hearPick,
        TryKind.sayIt,
      ]);
      expect(tries.map((t) => t.format), [
        null,
        AttemptFormat.pick,
        AttemptFormat.hear,
        AttemptFormat.say,
      ]);
      // The same choices lean.py builds: the item, then the same kind from the item on.
      expect(tries[1].choices, ['cat', 'it hurts', 'to drink', 'dog']);
    });

    test('a word without a picture gets text tries (PIN-8)', () {
      final tries =
          _allTries(sheets.first).where((t) => t.itemId == 'L02_inu').toList();
      final card = tries.firstWhere((t) => t.kind == TryKind.newCard);
      expect(card.picture, isNull);
      expect(card.choiceMode, ChoiceMode.text);
      expect(card.prompt, '犬');
      final hear = tries.firstWhere((t) => t.kind == TryKind.hearPick);
      expect(hear.choiceMode, ChoiceMode.english);
      expect(hear.choices.first, 'dog');
    });

    test('hear and pick shows English when any choice has no picture', () {
      // L02_00 has a picture, but its choices hold words with none.
      final hear = _allTries(sheets.first).firstWhere(
          (t) => t.itemId == 'L02_00' && t.kind == TryKind.hearPick);
      expect(hear.choiceMode, ChoiceMode.english);
    });

    test('a pattern keeps its rule card, fill-the-key and build tries together',
        () {
      final s = sheets.first;
      final o = _allTries(s).where((t) => t.itemId == 'L02.p0').toList();
      expect(o.first.kind, TryKind.ruleCard);
      expect(o.first.prompt, 'N を V ます');
      final fills = o.where((t) => t.kind == TryKind.fillKey).toList();
      expect(fills, isNotEmpty);
      expect(fills.every((t) => t.answer == 'を'), isTrue);
      expect(fills.first.prompt, '水＿＿ 飲みます。');
      final build = o.firstWhere((t) => t.kind == TryKind.buildTiles);
      expect(build.tiles, ['水を', '飲みます。']);
      expect(build.answer, '水を飲みます。');
      final role = o.firstWhere((t) => t.kind == TryKind.rolePlay);
      expect(role.speaker, isNotNull);
    });

    test('a role-play line says or hears by its speaker', () {
      final roles = _allTries(sheets.first)
          .where((t) => t.kind == TryKind.rolePlay)
          .toList();
      expect(roles.map((t) => t.speaker), containsAll(['staff', 'you']));
      for (final t in roles) {
        expect(t.format,
            t.speaker == 'you' ? AttemptFormat.say : AttemptFormat.hear);
      }
    });

    test('a marked table cell gets a pick the marked cell try', () {
      final cells = _allTries(sheets.first)
          .where((t) => t.kind == TryKind.pickCell)
          .toList();
      expect(cells.map((t) => t.answer), ['いっぽん', 'さんぼん']);
      // The marked cell's own column only (D13): いちまい sits in the まい column.
      expect(cells.first.choices, ['いっぽん', 'にほん']);
      expect(cells.first.prompt, '1 · ほん');
      expect(cells.every((t) => t.format == AttemptFormat.pick), isTrue);
    });

    test('a short sheet makes one short lesson that stands', () {
      final weather = sheets.last;
      expect(weather.lessons, hasLength(1));
      expect(weather.lessons.single.minutes, lessThan(kLessonMinMinutes));
    });
  });

  group('the cut', () {
    test('fills each lesson toward the target and lets a short last one stand',
        () {
      final sheet = buildLeanSheets(LeanDoc(sheets: [_bigSheet(30)])).single;
      expect(sheet.lessons.length, greaterThan(1));
      for (final l in sheet.lessons.take(sheet.lessons.length - 1)) {
        expect(
            l.minutes, inInclusiveRange(kLessonMinMinutes, kLessonMaxMinutes),
            reason: l.id);
      }
      expect(sheet.lessons.last.minutes, lessThanOrEqualTo(kLessonMaxMinutes));
      expect(_itemOrder(sheet), List.generate(30, (i) => 'B_$i'));
    });

    test('never splits a pattern from its words', () {
      // Words 9 to 12 sit across the first cut, and the pattern uses 9 and 12.
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        _bigSheet(30, patternWords: [9, 12])
      ])).single;
      final holding = sheet.lessons
          .where((l) => l.items.any((i) => i.id == 'B01.p0'))
          .toList();
      expect(holding, hasLength(1));
      final ids = holding.single.items.map((i) => i.id);
      expect(ids, containsAll(['B_9', 'B_10', 'B_11', 'B_12']));
      expect(_itemOrder(sheet).where((id) => id.startsWith('B_')),
          List.generate(30, (i) => 'B_$i'));
    });

    test(
        'splits a block past the target: a pattern keeps only the words it uses',
        () {
      // One pattern spans all 20 words, past 15 minutes as one block, and its
      // example uses words 0 and 19 only.
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        _bigSheet(20, patternWords: [0, 19])
      ])).single;
      expect(sheet.lessons.length, greaterThan(1));
      _expectNoneLong(sheet);
      final holding = sheet.lessons
          .where((l) => l.items.any((i) => i.id == 'B01.p0'))
          .toList();
      expect(holding, hasLength(1));
      final ids = holding.single.items.map((i) => i.id);
      expect(ids, containsAll(['B_0', 'B_19']));
      expect(_itemOrder(sheet).where((id) => id.startsWith('B_')).toSet(),
          {for (var i = 0; i < 20; i++) 'B_$i'});
    });

    test('cuts the 4, 29, 3 sheet of #568 into lessons of the target', () {
      // As talk-01: one pattern spans words 4 to 31, so the old cut gave lessons of
      // 4, 29 and 3 items, the middle one about 40 minutes.
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        _fitSheet(35, examples: [
          [4, 31]
        ])
      ])).single;
      _expectNoneLong(sheet);
      for (final l in sheet.lessons.take(sheet.lessons.length - 1)) {
        expect(l.minutes, greaterThanOrEqualTo(kLessonMinMinutes),
            reason: l.id);
      }
      _expectMergeRule(sheet);
      final holding = sheet.lessons
          .where((l) => l.tries.any((t) => t.itemId == 'F01.p0'))
          .toList();
      expect(holding, hasLength(1), reason: 'the pattern is not split');
      expect(
          holding.single.items.map((i) => i.id), containsAll(['F_4', 'F_31']));
      // Every word is taught once, in one lesson.
      final words = [
        for (final l in sheet.lessons)
          for (final i in l.items)
            if (i.kind == LessonItemKind.word) i.id
      ];
      expect(words.toSet(), {for (var i = 0; i < 35; i++) 'F_$i'});
      expect(words, hasLength(35));
    });

    test('a split never runs a pattern before a shared word it uses', () {
      // Pattern 0 uses words 20 and 30, and pattern 1 uses words 5 and 20: pattern 1's
      // first word is not shared, its second word is.
      for (final patterns in [
        [
          [20, 30],
          [5, 20],
        ],
        // The mirror order, which shares on the first word.
        [
          [5, 20],
          [20, 30],
        ],
        // A chain: pattern 2 shares a word with each of patterns 0 and 1.
        [
          [20, 30],
          [10, 25],
          [5, 10, 20],
        ],
        // A chain whose later shared word an unmerged lower set owns.
        [
          [10, 30],
          [20, 25],
          [5, 10, 20],
        ],
      ]) {
        final sheet =
            buildLeanSheets(LeanDoc(sheets: [_crossSheet(35, patterns)]))
                .single;
        expect(sheet.lessons.length, greaterThan(1), reason: '$patterns');
        _expectNoneLong(sheet);
        _expectWordsFirst(sheet, patterns);
        final words = [
          for (final l in sheet.lessons)
            for (final i in l.items)
              if (i.kind == LessonItemKind.word) i.id
        ];
        expect(words, hasLength(35), reason: '$patterns');
        expect(words.toSet(), {for (var i = 0; i < 35; i++) 'F_$i'});
      }
    });

    test('splits the 1-item 16 minute table of #568 across lessons', () {
      // As number.pdf: one table of 48 marked cells, 16 minutes as one lesson.
      final sheet = buildLeanSheets(LeanDoc(sheets: [_tableSheet(48)])).single;
      expect(sheet.lessons.length, greaterThan(1));
      _expectNoneLong(sheet);
      _expectMergeRule(sheet);
      for (final l in sheet.lessons) {
        expect(l.items.map((i) => i.id), ['T01.t0'], reason: l.id);
      }
      final tries = _allTries(sheet);
      expect(tries, hasLength(48));
      expect(tries.map((t) => t.key).toSet(), hasLength(48));
      expect(tries.every((t) => t.kind == TryKind.pickCell), isTrue);
    });

    test('splits a big example set across lessons, its rule card first', () {
      // One pattern with 30 examples: its rule card, then a fill and a build each.
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        _fitSheet(4, examples: List.generate(30, (_) => [0, 1]))
      ])).single;
      _expectNoneLong(sheet);
      _expectMergeRule(sheet);
      final holding = sheet.lessons
          .where((l) => l.tries.any((t) => t.itemId == 'F01.p0'))
          .toList();
      expect(holding.length, greaterThan(1));
      expect(holding.first.tries.where((t) => t.itemId == 'F01.p0').first.kind,
          TryKind.ruleCard);
      final pattern = _allTries(sheet).where((t) => t.itemId == 'F01.p0');
      expect(pattern, hasLength(61));
      expect(pattern.where((t) => t.kind == TryKind.ruleCard), hasLength(1));
      // An example's fill and build sit in one lesson.
      for (final l in holding) {
        final mine = l.tries.where((t) => t.itemId == 'F01.p0').toList();
        expect(mine.where((t) => t.kind == TryKind.fillKey).length,
            mine.where((t) => t.kind == TryKind.buildTiles).length,
            reason: l.id);
      }
      // Each lesson that holds the pattern reaches its rule card through the sheet, though
      // only the first holds the card itself.
      for (final l in holding) {
        expect(
            ruleCardsOf(l, sheet: sheet)
                .where((t) => t.itemId == 'F01.p0')
                .map((t) => t.kind),
            [TryKind.ruleCard],
            reason: l.id);
      }
      expect(ruleCardsOf(holding.last).where((t) => t.itemId == 'F01.p0'),
          isEmpty);
    });

    test('keeps a short lesson that would run past the target with the next',
        () {
      // Words 0 to 3 make 16 tries, and the pattern block of words 4 to 13 makes 43.
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        _fitSheet(14, examples: [
          [4, 13]
        ])
      ])).single;
      expect(sheet.lessons, hasLength(2));
      expect(sheet.lessons.first.minutes, lessThan(kLessonMinMinutes));
      expect(sheet.lessons.first.items.map((i) => i.id),
          ['F_0', 'F_1', 'F_2', 'F_3']);
      _expectMergeRule(sheet);
      _expectNoneLong(sheet);
    });

    test('every cut of the made-up course keeps the merge rule', () {
      final (words, grammar) = _testCourse();
      for (final s in [
        ...buildLeanSheets(_leanFixture()),
        ...buildCourseSheets(words, grammar),
      ]) {
        _expectMergeRule(s);
        _expectNoneLong(s);
      }
    });

    test('is pure: the same records give the same lessons', () {
      final a = buildLeanSheets(_leanFixture());
      final b = buildLeanSheets(_leanFixture());
      expect(a.map((s) => s.lessons.map((l) => l.tries.map((t) => t.key))),
          b.map((s) => s.lessons.map((l) => l.tries.map((t) => t.key))));
    });
  });

  group('every missing picture (PIN-8)', () {
    test('gets a text new card and English hear choices, in both sources', () {
      final (words, grammar) = _testCourse();
      final sheets = [
        ...buildCourseSheets(words, grammar),
        ...buildLeanSheets(_leanFixture()),
      ];
      var checked = 0;
      for (final s in sheets) {
        for (final l in s.lessons) {
          for (final item in l.items.where(
              (i) => i.kind == LessonItemKind.word && i.picture == null)) {
            final tries = l.tries.where((t) => t.itemId == item.id).toList();
            final card = tries.firstWhere((t) => t.kind == TryKind.newCard);
            expect(card.picture, isNull, reason: item.id);
            expect(card.choiceMode, ChoiceMode.text, reason: item.id);
            final hear = tries.firstWhere((t) => t.kind == TryKind.hearPick);
            expect(hear.choiceMode, ChoiceMode.english, reason: item.id);
            checked++;
          }
        }
      }
      expect(checked, greaterThan(2),
          reason: 'the sweep covers more than the two spot-checked words');
    });
  });

  group('fill the key', () {
    LessonTry fillOf(String text, String key) {
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        LeanSheet.fromJson({
          'id': 'K01',
          'title': 'Made-up key sheet',
          'items': [],
          'examples': [
            {'text': text, 'en': 'A made-up line.'},
          ],
          'patterns': [
            {'pattern': 'made-up', 'explain': 'A made-up key.', 'key': key},
          ],
          'tables': [],
        }),
      ])).single;
      return _allTries(sheet).firstWhere((t) => t.kind == TryKind.fillKey);
    }

    test('blanks the phrase that ends with the key, not a word that holds it',
        () {
      // The first に sits inside にほん, and the particle に ends that phrase.
      expect(fillOf('にほんに いきます。', 'に').prompt, 'にほん＿＿ いきます。');
    });

    test('blanks a key before an end mark', () {
      expect(fillOf('あたまが いたいんです。', 'んです').prompt, 'あたまが いたい＿＿。');
    });

    test('blanks the first match when no phrase ends with the key', () {
      expect(fillOf('にほんごを はなします。', 'ほん').prompt, 'に＿＿ごを はなします。');
    });
  });

  group('a one-word sheet', () {
    late LessonSheet sheet;

    setUp(() => sheet = buildLeanSheets(LeanDoc(sheets: [
          LeanSheet.fromJson({
            'id': 'O01',
            'title': 'Made-up one-word sheet',
            'items': [
              {
                'id': 'O_0',
                'kind': 'vocabulary',
                'surface': 'ねこ',
                'kana': 'ねこ',
                'en': 'cat'
              },
            ],
            'examples': [
              {'text': 'ねこが います。', 'en': 'There is a cat.', 'speaker': 'staff'},
            ],
            'patterns': [],
            'tables': [],
          }),
        ])).single);

    test('gives its word no pick with a single choice', () {
      final tries = _allTries(sheet).where((t) => t.itemId == 'O_0');
      expect(tries.map((t) => t.kind), [TryKind.newCard, TryKind.sayIt]);
    });

    test('gives a staff line with a single meaning no role-play', () {
      expect(
          _allTries(sheet).where((t) => t.kind == TryKind.rolePlay), isEmpty);
    });

    test('every pick try of every source has two or more choices', () {
      final (words, grammar) = _testCourse();
      final all = [
        ...buildCourseSheets(words, grammar),
        ...buildCourseSheets(words, _thinChooseGrammar()),
        ...buildLeanSheets(_leanFixture()),
        sheet,
      ].expand(_allTries);
      for (final t in all.where((t) =>
          t.format == AttemptFormat.pick ||
          t.kind == TryKind.pickMeaning ||
          t.kind == TryKind.hearPick ||
          (t.kind == TryKind.rolePlay && t.speaker == 'staff'))) {
        expect(t.choices.length, greaterThanOrEqualTo(2), reason: t.key);
      }
    });
  });

  group('a course choose question with fewer than two options', () {
    late List<LessonTry> fills;

    setUp(() {
      final (words, _) = _testCourse();
      final s = buildCourseSheets(words, _thinChooseGrammar())
          .firstWhere((s) => s.number == 26);
      fills = _allTries(s)
          .where((t) => t.itemId == 'mari.L26.1' && t.kind == TryKind.fillKey)
          .toList();
    });

    test('gets no pick, and a two-option question keeps its pick', () {
      final picks = fills.where((t) => t.format == AttemptFormat.pick);
      // Spelled out here, not read from the builder: only the two-option prompt picks.
      expect(picks.map((t) => t.prompt), ['two ＿＿']);
      expect(picks.single.choices, ['のむ', 'のみます']);
    });

    test('gets no typed try either, so it is left out', () {
      final prompts = fills.map((t) => t.prompt).toSet();
      for (final thin in _thinOptions.keys.where((p) => p != 'two ＿＿')) {
        expect(prompts, isNot(contains(thin)), reason: thin);
      }
      expect(fills.where((t) => t.format == AttemptFormat.write), isNotEmpty,
          reason: 'the fill question stays a typed try');
    });
  });

  group('a ragged table', () {
    // Hand-edited lean records the pipeline refuses: a label row shorter than a marked
    // row, a blank marked cell, a marked cell past its own row, and a row too short for the
    // marked column.
    List<LessonTry> cellTries() => _allTries(buildLeanSheets(LeanDoc(sheets: [
          LeanSheet.fromJson({
            'id': 'R01',
            'title': 'Made-up ragged sheet',
            'items': [],
            'examples': [],
            'patterns': [],
            'tables': [
              {
                'title': 'Ragged',
                'cells': [
                  ['', 'a'],
                  ['1', 'x', 'y', 'z'],
                  ['2', '', 'w'],
                  ['3'],
                  ['4', 'v'],
                ],
                'marked': [
                  [1, 1],
                  [1, 2],
                  [2, 1],
                  [2, 3],
                ],
              },
            ],
          }),
        ])).single)
            .where((t) => t.kind == TryKind.pickCell)
            .toList();

    test('builds without a throw', () {
      expect(cellTries, returnsNormally);
    });

    test('gives a try only to the marked cell inside the label row', () {
      final tries = cellTries();
      expect(tries.map((t) => t.answer), ['x']);
      expect(tries.single.prompt, '1 · a');
      // Its own column only: z and y sit in its row, and row 3 has no cell in the column.
      expect(tries.single.choices, ['x', 'v']);
    });

    test('gives a blank marked cell no try', () {
      expect(cellTries().where((t) => t.answer.trim().isEmpty), isEmpty);
    });
  });

  group('contract v2 on the made-up course (D13, PIN-13)', () {
    late List<LessonTry> tries;

    setUp(() => tries = _allTries(buildLeanSheets(_v2Fixture()).first));

    test('a table try takes its choices from the marked cell\'s column only',
        () {
      // TRIAL-2: the 行って try offered the cells of its row, so it gave its answer away.
      final t = tries.singleWhere(
          (t) => t.kind == TryKind.pickCell && t.itemId == 'L02.t1');
      expect(t.prompt, 'exception · く · 行く · て form');
      expect(t.answer, '行って');
      expect(t.choices, ['行って', 'かって', 'のんで', 'かいて']);
      expect(t.choices, isNot(contains('行った')));
      expect(t.format, AttemptFormat.pick);
    });

    test('a kanji item gets a meaning pick and a reading pick, and no say try',
        () {
      final kanji = tries.where((t) => t.itemId == 'L02_k_hi').toList();
      expect(kanji.map((t) => t.kind), [
        TryKind.newCard,
        TryKind.pickMeaning,
        TryKind.hearPick,
        TryKind.pickReading,
      ]);
      final reading = kanji.last;
      expect(reading.prompt, '日');
      expect(reading.answer, 'ひ');
      // The same choices lean.py builds: its kana, then its other on and kun readings.
      expect(reading.choices, ['ひ', 'ニチ', 'ジツ', 'か']);
      expect(reading.format, AttemptFormat.pick);
      expect(kanji.first.answer, 'ひ',
          reason: 'the kanji reads one reading, never the whole list');
    });

    test('a correction gets a pick between its right and its wrong sentence',
        () {
      final t = tries.singleWhere((t) => t.kind == TryKind.pickCorrection);
      expect(t.prompt, 'I went to the cinema.');
      expect(t.answer, '映画館へ 行きました。');
      expect(t.choices, ['映画館へ 行きました。', '映画館を 行きました。']);
      expect(t.en, '行く takes へ or に, not を.');
      expect(t.format, AttemptFormat.pick);
      // Its build try stays.
      expect(
          tries.where(
              (o) => o.itemId == t.itemId && o.kind == TryKind.buildTiles),
          hasLength(1));
    });

    test('the v1 records build the tries they built before', () {
      final v1 = _allTries(buildLeanSheets(_leanFixture()).first);
      final added = {'L02_k_hi', 'L02.e5', 'L02.t1'};
      expect(tries.where((t) => !added.contains(t.itemId)).map((t) => t.key),
          containsAll(v1.map((t) => t.key)));
      expect(tries.where((t) => t.kind == TryKind.pickReading), hasLength(1));
    });

    test('a kanji and a word of one surface and kana stay two', () {
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        LeanSheet.fromJson({
          'id': 'K02',
          'items': [
            {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
            {
              'kind': 'kanji',
              'surface': '水',
              'kana': 'みず',
              'en': 'water (kanji)',
              'on': ['スイ'],
              'kun': ['みず'],
            },
          ],
        }),
      ])).single;
      expect(_itemOrder(sheet), ['K02.水', 'K02.kanji:水']);
    });

    test('a table with two label rows joins both in the prompt', () {
      final t = _allTries(buildLeanSheets(LeanDoc(sheets: [
        LeanSheet.fromJson({
          'id': 'T02',
          'tables': [
            {
              'labelRows': 2,
              'cells': [
                ['', 'long'],
                ['', 'ほん'],
                ['1', 'いっぽん'],
                ['2', 'にほん'],
              ],
              'marked': [
                [2, 1]
              ],
            },
          ],
        }),
      ])).single)
          .single;
      expect(t.prompt, '1 · long · ほん');
      expect(t.choices, ['いっぽん', 'にほん']);
    });

    test('a pattern try accepts any of its key and keys', () {
      final sheet = buildLeanSheets(LeanDoc(sheets: [
        LeanSheet.fromJson({
          'id': 'P02',
          'examples': [
            {'text': 'かいて ください。', 'en': 'Please write.'},
            {'text': 'よんで ください。', 'en': 'Please read.'},
          ],
          'patterns': [
            {
              'pattern': 'Vて ください',
              'explain': 'Asks for something.',
              'key': 'て',
              'keys': ['で'],
            },
          ],
        }),
      ])).single;
      final fills = _allTries(sheet).where((t) => t.kind == TryKind.fillKey);
      expect(fills.map((t) => t.answer), ['て', 'で']);
      expect(fills.map((t) => t.prompt), ['かい＿＿ ください。', 'よん＿＿ ください。']);
    });
  });

  group('the misses round', () {
    late Lesson lesson;

    setUp(() => lesson = buildLeanSheets(_leanFixture()).first.lessons.first);

    test('adds each missed try once, at the end, marked as the misses round',
        () {
      final answerable = lesson.tries.where((t) => t.answerable).toList();
      final missed = [answerable[3], answerable[1], answerable[3]];
      final run = withMissesRound(lesson.tries, missed);
      expect(run.take(lesson.tries.length), lesson.tries);
      final round = run.skip(lesson.tries.length).toList();
      expect(round.map((t) => t.key), [answerable[1].key, answerable[3].key]);
      expect(round.every((t) => t.round == TryRound.misses), isTrue);
      expect(lesson.tries.every((t) => t.round == TryRound.first), isTrue);
    });

    test('skips a try with no answer, and adds nothing when none was missed',
        () {
      final card = lesson.tries.firstWhere((t) => t.kind == TryKind.newCard);
      expect(missesRound([card]), isEmpty);
      expect(withMissesRound(lesson.tries, const []), lesson.tries);
    });
  });

  group('the course loader', () {
    test('reads the lean file when present', () async {
      final sheets = await loadLessonSheets(
        readFile: (name) async {
          expect(name, kCourseLeanFile);
          return disk.readText(kLeanFixturePath);
        },
        words: () => throw StateError('the words file is not read'),
        grammar: () => throw StateError('the grammar file is not read'),
      );
      expect(sheets.map((s) => s.id), ['L02', 'L03']);
    });

    test('reads the existing course files when there is no lean file',
        () async {
      final (words, grammar) = _testCourse();
      final sheets = await loadLessonSheets(
        readFile: (name) async => throw StateError('$name: not in the course'),
        words: () async => words,
        grammar: () async => grammar,
      );
      expect(sheets.map((s) => s.id), contains('L06'));
    });

    test('refuses a lean file that is present but not lean records', () {
      expect(
        loadLessonSheets(
          readFile: (_) async => '{"sheets": 3}',
          words: () => throw StateError('not read'),
          grammar: () => throw StateError('not read'),
        ),
        throwsFormatException,
      );
    });
  });
}
