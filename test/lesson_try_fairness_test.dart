// No try gives its answer away (plan 2026-12-16-lessons-and-learning-tree, Task 25, D18 to
// D20, End state 17).
//
// * Same-kana items (PIN-18): two items of a sheet with one kana and one surface merge into
//   one item with both meanings. With two surfaces they stay two, never choose each other,
//   and carry their meaning on the new card, the tree panel and the lesson end.
// * The fill-the-key blank (PIN-19): a lean fill-the-key try is typed, so it offers no
//   endings of other patterns, and the made-up course's blanks sit inside a phrase that
//   changes. lean.warnings() names a key that is a fixed tail (pipeline/jp/tests/test_lean.py).
// * A sentence's wrong meanings (PIN-20): a staff line takes them from sentences that share
//   a word with it first, then the rest of the sheet.
//
// The made-up course is the lean fixture pipeline/jp/tests/fixtures/course/ and the test
// course test/fixtures/course/. Each test adds the same records as test_lean.py's `_fair`,
// and pins the same results, so the builder and `lean._choices` keep one rule.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_end_widget.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_session_widget.dart'
    show LessonRun;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart';
import 'package:habit_craft/quiet_room/tree/session_layout.dart';

import 'course_fixture.dart';
import 'course_fixture_io.dart' as disk;

/// The records test_lean.py's `_fair` adds to sheet L02.
const List<Map<String, Object?>> _fairItems = [
  {
    'id': 'L02_shippai',
    'kind': 'vocabulary',
    'surface': '失敗します',
    'kana': 'しっぱいします',
    'en': 'to fail',
  },
  {
    'id': 'L02_shippai2',
    'kind': 'vocabulary',
    'surface': '失敗します',
    'kana': 'しっぱいします',
    'en': 'to fail an exam',
  },
  {
    'id': 'L02_miru',
    'kind': 'vocabulary',
    'surface': '見ます',
    'kana': 'みます',
    'en': 'to see',
  },
  {
    'id': 'L02_shin',
    'kind': 'vocabulary',
    'surface': '診ます',
    'kana': 'みます',
    'en': 'to examine',
  },
];

const Map<String, Object?> _fairPattern = {
  'pattern': 'Vた ほうが いいです',
  'explain': 'Gives advice.',
  'key': 'いいです',
};

const List<Map<String, Object?>> _fairExamples = [
  {'text': '早{はや}く 寝{ね}た ほうが いいです。', 'en': 'You should go to bed early.'},
  {
    'text': '病院{びょういん}へ 行{い}った ほうが いいです。',
    'en': 'You should go to the hospital.'
  },
  {
    'text': '病院{びょういん}は どこですか。',
    'en': 'Where is the hospital?',
    'speaker': 'staff'
  },
];

Map<String, Object?> _leanJson() =>
    json.decode(disk.readText(kLeanFixturePath)) as Map<String, Object?>;

/// The made-up course's lean records, with the Task 25 records added to L02 when [fair].
LessonSheet _leanL02({bool fair = true}) {
  final doc = _leanJson();
  if (fair) {
    final sheet = (doc['sheets']! as List).first as Map<String, Object?>;
    (sheet['items']! as List).addAll(_fairItems);
    (sheet['patterns']! as List).add(_fairPattern);
    (sheet['examples']! as List).addAll(_fairExamples);
  }
  return buildLeanSheets(LeanDoc.fromJson(doc)).first;
}

List<LessonItem> _items(LessonSheet s) =>
    [for (final l in s.lessons) ...l.items];

List<LessonTry> _tries(LessonSheet s) =>
    [for (final l in s.lessons) ...l.tries];

LessonItem _item(LessonSheet s, String id) =>
    _items(s).firstWhere((i) => i.id == id);

LessonTry _try(LessonSheet s, String itemId, TryKind kind) =>
    _tries(s).firstWhere((t) => t.itemId == itemId && t.kind == kind);

Lesson _lessonOf(LessonSheet s, String itemId) =>
    s.lessons.firstWhere((l) => l.items.any((i) => i.id == itemId));

/// The test course's words of lesson 2 with [extra] words added, and its grammar file.
LessonSheet _courseL02(List<Map<String, Object?>> extra) {
  final words =
      json.decode(disk.readText('$kTestCourseDir/$kCourseLessonsFile'))
          as Map<String, Object?>;
  final lesson = (words['lessons']! as List)
      .cast<Map<String, Object?>>()
      .firstWhere((l) => l['lesson'] == 2);
  (lesson['items']! as List).addAll(extra);
  final grammar = JpGrammarDoc.fromJson(
      json.decode(disk.readText('$kTestCourseDir/$kCourseGrammarFile'))
          as Map<String, Object?>);
  return buildCourseSheets(JpLessonsDoc.fromJson(words), grammar)
      .firstWhere((s) => s.id == 'L02');
}

void main() {
  group('same-kana items (PIN-18)', () {
    final sheet = _leanL02();

    test('one kana and one surface merge into one item with both meanings', () {
      final shippai = _items(sheet).where((i) => i.kana == 'しっぱいします').toList();
      expect(shippai, hasLength(1));
      expect(shippai.single.id, 'L02_shippai');
      expect(shippai.single.en, 'to fail; to fail an exam');
      expect(_items(sheet).any((i) => i.id == 'L02_shippai2'), isFalse);
      expect(_tries(sheet).any((t) => t.itemId == 'L02_shippai2'), isFalse);
      final pick = _try(sheet, 'L02_shippai', TryKind.pickMeaning);
      expect(pick.answer, 'to fail; to fail an exam');
      expect(pick.choices.first, 'to fail; to fail an exam');
      // A merged item is no longer a same-kana pair, so it keeps its plain label.
      expect(shippai.single.sameKana, isFalse);
      expect(shippai.single.listLabel, '失敗します');
    });

    test('two surfaces stay two items and never choose each other', () {
      expect(_item(sheet, 'L02_miru').en, 'to see');
      expect(_item(sheet, 'L02_shin').en, 'to examine');
      for (final kind in [TryKind.pickMeaning, TryKind.hearPick]) {
        expect(_try(sheet, 'L02_miru', kind).choices,
            isNot(contains('to examine')));
        expect(
            _try(sheet, 'L02_shin', kind).choices, isNot(contains('to see')));
      }
    });

    test('each of a pair that stays two is labeled with its meaning', () {
      final miru = _item(sheet, 'L02_miru');
      final shin = _item(sheet, 'L02_shin');
      expect(miru.sameKana, isTrue);
      expect(shin.sameKana, isTrue);
      expect(miru.listLabel, '見ます (to see)');
      expect(shin.listLabel, '診ます (to examine)');
      // Every other item keeps its plain label.
      for (final i in _items(sheet)) {
        if (i.id == 'L02_miru' || i.id == 'L02_shin') continue;
        expect(i.sameKana, isFalse, reason: i.id);
        expect(i.listLabel, i.label, reason: i.id);
      }
    });

    test('the new card shows each item with its own meaning', () {
      final miru = _try(sheet, 'L02_miru', TryKind.newCard);
      final shin = _try(sheet, 'L02_shin', TryKind.newCard);
      expect(miru.answer, shin.answer);
      expect(miru.en, 'to see');
      expect(shin.en, 'to examine');
    });

    test('the tree panel labels each with its meaning', () {
      for (final id in ['L02_miru', 'L02_shin']) {
        final lesson = _lessonOf(sheet, id);
        final labels = [
          for (final i in lessonPanelData(lesson, lookup: (_) => null).items)
            i.label
        ];
        expect(labels, contains(_item(sheet, id).listLabel));
        expect(labels, isNot(contains(_item(sheet, id).label)));
        expect(lessonItemLabel(lesson, id), _item(sheet, id).listLabel);
      }
      expect(
          lessonItemLabel(sheet.lessons.first, 'no such item'), 'no such item');
    });

    testWidgets('the lesson end labels each with its meaning', (tester) async {
      final miru = _item(sheet, 'L02_miru');
      final shin = _item(sheet, 'L02_shin');
      final lesson = Lesson(
          sheetId: 'L02',
          number: 1,
          items: [miru, shin],
          tries: const [],
          minutes: 1);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LessonEndWidget(
            run: LessonRun(
                lesson: lesson,
                repeat: false,
                answers: const [],
                doneSaved: true),
            pill:
                LessonPill(lesson: lesson, items: const [], firstRunDone: true),
            onAgain: () {},
            onSeeTree: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('見ます (to see)'), findsOneWidget);
      expect(find.text('診ます (to examine)'), findsOneWidget);
    });

    test('the course files merge and label by the same rule', () {
      final sheet = _courseL02([
        {
          'id': 'x.shippai',
          'kana': 'しっぱいします',
          'gloss': 'to fail',
          'kanji': ['失敗します']
        },
        {
          'id': 'x.shippai2',
          'kana': 'しっぱいします',
          'gloss': 'to fail an exam',
          'kanji': ['失敗します']
        },
        {
          'id': 'x.miru',
          'kana': 'みます',
          'gloss': 'to see',
          'kanji': ['見ます']
        },
        {
          'id': 'x.shin',
          'kana': 'みます',
          'gloss': 'to examine',
          'kanji': ['診ます']
        },
      ]);
      final shippai = _items(sheet).where((i) => i.kana == 'しっぱいします').toList();
      expect([for (final i in shippai) i.id], ['x.shippai']);
      expect(shippai.single.en, 'to fail; to fail an exam');
      // The course files label a word by its kana alone, so the pair needs its meaning.
      expect(_item(sheet, 'x.miru').listLabel, 'みます (to see)');
      expect(_item(sheet, 'x.shin').listLabel, 'みます (to examine)');
      expect(_try(sheet, 'x.miru', TryKind.pickMeaning).choices,
          isNot(contains('to examine')));
    });
  });

  group('the fill-the-key blank (PIN-19)', () {
    test('a lean fill-the-key try is typed and offers no other endings', () {
      for (final t in _tries(_leanL02())) {
        if (t.kind != TryKind.fillKey) continue;
        expect(t.format, AttemptFormat.write, reason: t.key);
        expect(t.choices, isEmpty, reason: t.key);
      }
    });

    test(
        'the made-up course blanks the part the rule changes, not a fixed tail',
        () {
      final fills = [
        for (final t in _tries(_leanL02(fair: false)))
          if (t.kind == TryKind.fillKey) t
      ];
      expect(fills, isNotEmpty);
      for (final t in fills) {
        final at = t.prompt.indexOf('＿＿');
        expect(at, greaterThan(0), reason: t.prompt);
        // A fixed tail stands alone as the last phrase: a space before the blank and only
        // end marks after it.
        final tail =
            t.prompt.substring(at + 2).replaceAll(RegExp('[。、？！]'), '');
        final alone = t.prompt[at - 1] == ' ' && tail.isEmpty;
        expect(alone, isFalse, reason: t.prompt);
      }
    });
  });

  group("a sentence's wrong meanings (PIN-20)", () {
    final sheet = _leanL02();

    LessonTry staff(String prompt) => _tries(sheet)
        .firstWhere((t) => t.kind == TryKind.rolePlay && t.prompt == prompt);

    test('share its words first, then the rest of the sheet', () {
      // The same lists test_lean.py pins for lean.build.
      expect(staff('病院は どこですか。').choices, [
        'Where is the hospital?',
        'You should go to the hospital.',
        'I drink water.',
        'I like dogs.',
      ]);
      expect(staff('なにを 飲みますか。').choices, [
        'What will you drink?',
        'I drink water.',
        'I like dogs.',
        'Water, please.',
      ]);
    });
  });
}
