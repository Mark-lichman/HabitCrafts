// The skill map and the subject field (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1,
// D2, D3, D13, PIN-2, PIN-3, PIN-13, OPM SD4, End states 2 and 16).
//
// A lesson takes the skill most of its items share. An own-sheet item takes the small goal
// the AI sort saved for it in its material's `skillOf`, else its upload's sheet skill. A
// course item takes the first small goal whose `itemIds` hold its catalog id, and an
// unmatched one does not vote. The goal offer's Link runs the sort for a vetted subject and
// saves the map beside the goal ids; a failed or slow sort saves an empty map. The build
// reads records and saves nothing.
//
// Firestore is fake_cloud_firestore. Storage is a map of files. The sort client is a fake.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/quiet_room/course_source.dart'
    show CourseNoMaterial;
import 'package:habit_craft/quiet_room/course_source_firebase.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart';
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart';
import 'package:habit_craft/quiet_room/lessons/skill_mapping.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';
import 'package:habit_craft/quiet_room/materials.dart';
import 'package:habit_craft/quiet_room/sheets/goal_linking_widget.dart';

import 'caught_capture.dart';

const _uid = 'u1';
final DateTime _t0 = DateTime.utc(2026, 12, 27, 9);

/// One lean sheet record of two words, a pattern and its example.
Map<String, Object?> _record(String id, {String title = 'At the cafe'}) => {
      'id': id,
      'title': title,
      'items': [
        {'kind': 'vocabulary', 'surface': '水', 'kana': 'みず', 'en': 'water'},
        {'kind': 'vocabulary', 'surface': 'ねこ', 'kana': 'ねこ', 'en': 'cat'},
      ],
      'examples': [
        {'text': '水{みず}を ください。', 'en': 'Water, please.'},
      ],
      'patterns': [
        {'pattern': '〜を ください', 'explain': 'Asks for a thing.', 'key': 'を'},
      ],
    };

LeanSheet _lean(String id, {String title = 'At the cafe'}) => LeanDoc.fromJson({
      'sheets': [_record(id, title: title)]
    }).sheets.single;

Uint8List _encode(Object doc) =>
    Uint8List.fromList(utf8.encode(json.encode(doc)));

Map<String, Object?> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, Object?>;

SmallGoal _goal(String id, List<String> itemIds,
        {String canDo = 'Order a drink', String keyPhrase = '水をください'}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'big',
      canDo: canDo,
      itemIds: itemIds,
      startDay: 0,
      endDay: 100,
      milestoneDay: 90,
      keyPhrase: keyPhrase,
      successQuestions: const [],
    );

LessonItem _item(String id, [LessonItemKind kind = LessonItemKind.word]) =>
    LessonItem(id: id, kind: kind, label: id);

Lesson _lesson(String sheetId, int n, List<LessonItem> items) => Lesson(
    sheetId: sheetId, number: n, items: items, tries: const [], minutes: 1);

class _Files {
  final Map<String, Uint8List> files = {};
  Future<Uint8List?> read(String path) async => files[path];
}

/// An account's materials and sheet files, read through [ReadySheets].
class _Account {
  final firestore = FakeFirebaseFirestore();
  final files = _Files();

  late final ReadySheets ready =
      ReadySheets(uid: _uid, firestore: firestore, read: files.read);

  Future<void> sheet(String id, List<Map<String, Object?>> records,
      {Map<String, Object?> extra = const {}}) async {
    files.files[sheetLeanPath(_uid, id)] = _encode({'sheets': records});
    await firestore.doc('users/$_uid/jp_materials/$id').set({
      'kind': 'sheet',
      'status': kSheetReady,
      'addedAt': _t0,
      ...extra,
    });
  }

  Future<String> dump() async {
    final snap = await firestore.collection('users/$_uid/jp_materials').get();
    return json.encode({
      for (final d in snap.docs)
        d.id: {
          for (final e in d.data().entries) e.key: '${e.value}',
        },
    });
  }
}

/// A sort client that records each call and answers with [answer].
class _Sort {
  _Sort(this.answer);

  final FutureOr<List<String?>> Function(
      List<SmallGoal> goals, List<SheetSortItem> items) answer;
  final List<(List<SmallGoal>, List<SheetSortItem>)> calls = [];

  Future<List<String?>> call(
      List<SmallGoal> goals, List<SheetSortItem> items) async {
    calls.add((goals, items));
    return answer(goals, items);
  }
}

/// The saves of a [SheetGoalLinks] whose update is captured.
class _Saves {
  final List<(String, Map<String, Object?>)> list = [];

  late final SheetGoalLinks links = SheetGoalLinks(
    uid: _uid,
    firestore: FakeFirebaseFirestore(),
    update: (id, fields) async => list.add((id, fields)),
  );
}

const _items = [
  SheetSortItem(id: 'm1.水', surface: '水', meaning: 'water', kind: 'word'),
  SheetSortItem(id: 'm1.ねこ', surface: 'ねこ', meaning: 'cat', kind: 'word'),
];

Finder _key(String k) => find.byKey(ValueKey(k));

/// Opens the goal offer from a plain page, links [chosen], and settles.
Future<void> _link(WidgetTester tester, _Saves saves,
    {required SkillSort? sort,
    String subject = kSubjectJapanese,
    List<String> chosen = const ['k1'],
    Duration sortTimeout = kSkillSortTimeout,
    List<SheetSortItem> items = _items,
    bool settle = true}) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => GoalOfferPage(
                links: saves.links,
                materialId: 'm1',
                leanSheetIds: const ['m1'],
                goals: [
                  _goal('k1', const []),
                  _goal('k2', const [], canDo: 'Ask for the bill'),
                ],
                items: items,
                subject: subject,
                sort: sort,
                sortTimeout: sortTimeout,
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  for (final g in chosen) {
    await tester.tap(_key('goal-offer $g'));
    await tester.pumpAndSettle();
  }
  await tester.tap(_key('goal-offer-link'));
  if (settle) await tester.pumpAndSettle();
}

void main() {
  group('A lesson takes the skill most of its items share (D2, PIN-2)', () {
    test('a tie in the [a, b, b, c, c] shape goes to b, the first tied skill',
        () {
      final items = [
        for (final i in ['i1', 'i2', 'i3', 'i4', 'i5']) _item(i)
      ];
      expect(
          lessonSkill(
              items, {'i1': 'a', 'i2': 'b', 'i3': 'b', 'i4': 'c', 'i5': 'c'}),
          'b');
      // The order of the items decides, never the order of the map.
      expect(
          lessonSkill(items.reversed,
              {'i1': 'a', 'i2': 'b', 'i3': 'b', 'i4': 'c', 'i5': 'c'}),
          'c');
    });

    test('the sheet skill votes like any skill', () {
      final items = [
        for (final i in ['i1', 'i2', 'i3']) _item(i)
      ];
      expect(
          lessonSkill(items, {'i1': 'k1'}, sheetSkill: 'sheet:m1'), 'sheet:m1');
      expect(
          lessonSkill(items, {'i2': 'k1', 'i3': 'k1'}, sheetSkill: 'sheet:m1'),
          'k1');
    });

    test('an item with no skill and no sheet skill does not vote', () {
      final items = [
        for (final i in ['i1', 'i2', 'i3']) _item(i)
      ];
      expect(lessonSkill(items, {'i3': 'k2'}), 'k2');
      expect(lessonSkill(items, const {}), isNull);
    });
  });

  group(
      'An own-sheet item takes its sorted skill, else the sheet skill (PIN-3)',
      () {
    test('a sorted item puts its lesson under the small goal the sort named',
        () {
      final sheet = buildLeanSheets(LeanDoc(sheets: [_lean('m1')]),
              skillOf: {'m1.水': 'k1', 'm1.ねこ': 'k1'},
              sheetSkill: sheetSkillId('m1'))
          .single;
      expect([for (final l in sheet.lessons) l.skillId], everyElement('k1'));
    });

    test('an unsorted item goes to the sheet skill, and outvotes a lone sort',
        () {
      final unsorted = buildLeanSheets(LeanDoc(sheets: [_lean('m1')]),
              sheetSkill: sheetSkillId('m1'))
          .single;
      expect([for (final l in unsorted.lessons) l.skillId],
          everyElement('sheet:m1'));

      final one = buildLeanSheets(LeanDoc(sheets: [_lean('m1')]),
              skillOf: {'m1.ねこ': 'k1'}, sheetSkill: sheetSkillId('m1'))
          .single;
      expect(one.lessons.single.items.length, greaterThan(2));
      expect(one.lessons.single.skillId, 'sheet:m1');
    });

    test('a build with no map and no sheet skill, as the course has, sets none',
        () {
      final sheet = buildLeanSheets(LeanDoc(sheets: [_lean('m1')])).single;
      expect([for (final l in sheet.lessons) l.skillId], everyElement(isNull));
    });

    test(
        'the sheet skill groups words and kanji under Vocabulary, the rest under '
        'Grammar', () {
      expect(
          sheetSkillGroupOf(LessonItemKind.word), SheetSkillGroup.vocabulary);
      for (final k in [
        LessonItemKind.pattern,
        LessonItemKind.sentence,
        LessonItemKind.table
      ]) {
        expect(sheetSkillGroupOf(k), SheetSkillGroup.grammar, reason: '$k');
      }
      expect(SheetSkillGroup.vocabulary.label, 'Vocabulary');
      expect(SheetSkillGroup.grammar.label, 'Grammar');
      // A kanji item is a word of the lesson, so it sits under Vocabulary.
      final kanji = buildLeanSheets(LeanDoc.fromJson({
        'sheets': [
          {
            'id': 'm2',
            'items': [
              {
                'kind': 'kanji',
                'surface': '水',
                'kana': 'みず',
                'en': 'water',
                'on': ['スイ'],
                'kun': ['みず'],
              },
            ],
          },
        ],
      })).single;
      expect(sheetSkillGroupOfLesson(kanji.lessons.single),
          SheetSkillGroup.vocabulary);
      expect(
          sheetSkillGroupOfLesson(_lesson('m3', 1, [
            _item('p1', LessonItemKind.pattern),
            _item('w1'),
            _item('s1', LessonItemKind.sentence),
          ])),
          SheetSkillGroup.grammar);
    });

    test('a two-page upload shares one sheet skill, named after its title',
        () async {
      final a = _Account();
      await a.sheet('up1', [
        _record('up1-1', title: 'Ordering at a cafe'),
        _record('up1-2', title: ''),
      ]);
      final ready = await a.ready.sheets();
      expect([for (final r in ready) r.id], ['up1-1', 'up1-2']);
      expect({for (final r in ready) r.sheetSkill},
          {const SheetSkill(id: 'sheet:up1', title: 'Ordering at a cafe')});

      final sheets =
          await withReadySheets(() async => const [], ready: a.ready.sheets);
      expect([for (final s in sheets) s.id], ['up1-1', 'up1-2']);
      for (final s in sheets) {
        expect(s.sheetSkill,
            const SheetSkill(id: 'sheet:up1', title: 'Ordering at a cafe'));
        expect(
            [for (final l in s.lessons) l.skillId], everyElement('sheet:up1'),
            reason: s.id);
      }
    });

    test('a ready sheet builds with the skillOf map of its own material',
        () async {
      final a = _Account();
      await a.sheet('m1', [
        _record('m1')
      ], extra: {
        kSkillOfField: {'m1.水': 'k1', 'm1.ねこ': 'k1'},
      });
      await a.sheet('m2', [_record('m2')]);
      final sheets =
          await withReadySheets(() async => const [], ready: a.ready.sheets);
      expect({for (final s in sheets) s.id: s.lessons.single.skillId},
          {'m1': 'k1', 'm2': 'sheet:m2'});
    });
  });

  group('The skillOf field reads as a map, or as empty', () {
    test('a missing skillOf field reads as empty', () async {
      expect(CourseMaterial.fromMap('m1', const {'kind': 'sheet'}).skillOf,
          isEmpty);
      final a = _Account();
      await a.sheet('m1', [_record('m1')]);
      expect((await a.ready.sheets()).single.skillOf, isEmpty);
    });

    test(
        'a bad skillOf field reads as empty, so its items go to the sheet skill',
        () async {
      for (final bad in <Object?>[
        'k1',
        ['k1'],
        7,
        {'m1.水': 3},
        {'m1.水': 'k1', 'm1.ねこ': null},
        {'m1.水': ''},
      ]) {
        expect(
            CourseMaterial.fromMap('m1', {'kind': 'sheet', kSkillOfField: bad})
                .skillOf,
            isEmpty,
            reason: '$bad');
      }
      final a = _Account();
      await a.sheet('m1', [
        _record('m1')
      ], extra: {
        kSkillOfField: {'m1.水': 'k1', 'm1.ねこ': 4},
      });
      final sheets =
          await withReadySheets(() async => const [], ready: a.ready.sheets);
      expect(sheets.single.lessons.single.skillId, 'sheet:m1');
    });

    test('a good skillOf field reads entry for entry', () {
      expect(
          CourseMaterial.fromMap('m1', const {
            'kind': 'sheet',
            kSkillOfField: {'m1.水': 'k1', 'm1.ねこ': 'k2'},
          }).skillOf,
          {'m1.水': 'k1', 'm1.ねこ': 'k2'});
    });
  });

  group('The subject field (D13, PIN-13, A2)', () {
    test('an absent subject reads as Japanese, and a set one is kept',
        () async {
      expect(CourseMaterial.fromMap('m1', const {'kind': 'sheet'}).subject,
          kSubjectJapanese);
      expect(
          CourseMaterial.fromMap(
              'm1', const {'kind': 'sheet', kSubjectField: 'French'}).subject,
          'French');
      final a = _Account();
      await a.sheet('m1', [_record('m1')]);
      await a.sheet('m2', [_record('m2')], extra: {kSubjectField: 'French'});
      final sheets =
          await withReadySheets(() async => const [], ready: a.ready.sheets);
      expect({for (final s in sheets) s.id: s.subject},
          {'m1': kSubjectJapanese, 'm2': 'French'});
    });

    test('a course sheet reads as Japanese', () async {
      final course = buildCourseSheets(
          JpLessonsDoc.fromJson(_read('test/fixtures/course/jp_lessons.json')),
          JpGrammarDoc.fromJson(_read('test/fixtures/course/jp_grammar.json')));
      expect(course, isNotEmpty);
      for (final s in course) {
        expect(s.subject, kSubjectJapanese);
        expect(s.own, isFalse);
        expect(s.sheetSkill, isNull);
      }
      final joined = await withReadySheets(() async => course,
          ready: () async => const []);
      expect(
          [for (final s in joined) s.subject], everyElement(kSubjectJapanese));
    });

    test('the vetted list holds Japanese alone', () {
      expect(kVettedSubjects, [kSubjectJapanese]);
      expect(isVettedSubject(kSubjectJapanese), isTrue);
      expect(isVettedSubject('French'), isFalse);
    });
  });

  group('A course item takes the first small goal that names it (PIN-3)', () {
    final course = [
      LessonSheet(id: 'L01', number: 1, title: 'Greetings', lessons: [
        _lesson('L01', 1, [_item('w1'), _item('w2'), _item('w3')]),
        _lesson('L01', 2, [_item('w4'), _item('w5')]),
        _lesson('L01', 3, [_item('w6')]),
      ]),
    ];

    test('a course item matches by its catalog id in SmallGoal.itemIds', () {
      final map = courseSkillOf([
        _goal('k1', ['w1', 'w2']),
        _goal('k2', ['w4']),
      ]);
      expect(map, {'w1': 'k1', 'w2': 'k1', 'w4': 'k2'});
      final sheets = withCourseSkills(course, [
        _goal('k1', ['w1', 'w2']),
        _goal('k2', ['w4']),
      ]);
      expect([for (final l in sheets.single.lessons) l.skillId],
          ['k1', 'k2', null]);
    });

    test(
        'a lesson of the course files takes the goal that names its catalog ids',
        () {
      final course = buildCourseSheets(
          JpLessonsDoc.fromJson(_read('test/fixtures/course/jp_lessons.json')),
          JpGrammarDoc.fromJson(_read('test/fixtures/course/jp_grammar.json')));
      final first = course.first.lessons.first;
      final ids = [for (final i in first.items) i.id];
      expect(first.skillId, isNull);
      final out = withCourseSkills(course, [
        _goal('k1', ids),
      ]);
      expect(out.first.lessons.first.skillId, 'k1');
      // Every other lesson holds none of those ids, so it sits on no Little tree.
      final others = [
        for (final s in out)
          for (final l in s.lessons)
            if (!l.items.any((i) => ids.contains(i.id))) l
      ];
      expect(others, isNotEmpty);
      expect(others, everyElement(predicate<Lesson>((l) => l.skillId == null)));
    });

    test('a course item in two small goals takes the first in goal order', () {
      expect(
          courseSkillOf([
            _goal('k2', ['w1']),
            _goal('k1', ['w1', 'w2']),
          ]),
          {'w1': 'k2', 'w2': 'k1'});
      final sheets = withCourseSkills(course, [
        _goal('k2', ['w3']),
        _goal('k1', ['w3']),
      ]);
      expect(sheets.single.lessons.first.skillId, 'k2');
    });

    test(
        'an unmatched course item does not vote, and a lesson with no matched item '
        'sits on no Little tree', () {
      final sheets = withCourseSkills(course, [
        _goal('k1', ['w3']),
      ]);
      // Lesson 1: w1 and w2 are unmatched, so the one matched item decides.
      expect(sheets.single.lessons[0].skillId, 'k1');
      expect(sheets.single.lessons[1].skillId, isNull);
      expect(sheets.single.lessons[2].skillId, isNull);
      expect(withCourseSkills(course, const []).single.lessons,
          everyElement(predicate<Lesson>((l) => l.skillId == null)));
    });

    test('an own sheet keeps the skills it was built with', () {
      final own = LessonSheet(
        id: 'm1',
        number: null,
        title: 'At the cafe',
        own: true,
        sheetSkill: const SheetSkill(id: 'sheet:m1', title: 'At the cafe'),
        lessons: [
          _lesson('m1', 1, [_item('m1.水')]).withSkill('sheet:m1')
        ],
      );
      final out = withCourseSkills([
        own
      ], [
        _goal('k1', ['m1.水'])
      ]);
      expect(out.single, same(own));
    });
  });

  group('The build writes nothing', () {
    test('building the ready sheets leaves every material and file as it was',
        () async {
      final a = _Account();
      await a.sheet('m1', [
        _record('m1')
      ], extra: {
        kGoalIdsField: ['k1'],
        kSkillOfField: {'m1.水': 'k1'},
      });
      await a.sheet('up1', [_record('up1-1'), _record('up1-2')]);
      final before = await a.dump();
      final files = {
        for (final e in a.files.files.entries) e.key: [...e.value]
      };

      final sheets =
          await withReadySheets(() async => const [], ready: a.ready.sheets);
      expect(sheets, hasLength(3));
      final course = withCourseSkills(sheets, [
        _goal('k1', ['w1'])
      ]);
      expect(course, hasLength(3));

      expect(await a.dump(), before);
      expect({
        for (final e in a.files.files.entries) e.key: [...e.value]
      }, files);
    });

    test('no material and no ready sheet stays no material', () async {
      await expectLater(
          withReadySheets(() async => throw const CourseNoMaterial(),
              ready: () async => const []),
          throwsA(isA<CourseNoMaterial>()));
    });
  });

  group('The goal offer sorts at Link and saves skillOf with the links (D3)',
      () {
    testWidgets('a sorted item is saved under its goal, beside the goal ids',
        (tester) async {
      final saves = _Saves();
      final sort = _Sort((goals, items) => [goals.first.id, null]);
      await _link(tester, saves, sort: sort.call);

      expect(sort.calls, hasLength(1));
      expect([for (final g in sort.calls.single.$1) g.id], ['k1']);
      expect(sort.calls.single.$2, _items);
      expect(saves.list, hasLength(1));
      final (id, fields) = saves.list.single;
      expect(id, 'm1');
      expect(fields, {
        kGoalIdsField: ['k1'],
        kLeanSheetIdsField: ['m1'],
        // The unsorted item is left out, so it goes to the sheet skill.
        kSkillOfField: {'m1.水': 'k1'},
      });
      expect(find.text(kGoalOfferTitle), findsNothing);
    });

    testWidgets('an id the reply names that was not linked is dropped',
        (tester) async {
      final saves = _Saves();
      final sort = _Sort((goals, items) => ['k2', 'k1']);
      await _link(tester, saves, sort: sort.call);
      expect(saves.list.single.$2[kSkillOfField], {'m1.ねこ': 'k1'});
    });

    testWidgets('a failed call saves an empty map, reports it, and still links',
        (tester) async {
      final saves = _Saves();
      final caught = CaughtCapture();
      final sort = _Sort((goals, items) => throw StateError('offline'));
      await _link(tester, saves, sort: sort.call);

      expect(sort.calls, hasLength(1));
      expect(saves.list.single.$2, {
        kGoalIdsField: ['k1'],
        kLeanSheetIdsField: ['m1'],
        kSkillOfField: <String, String>{},
      });
      expect(caught.reasons, [kSkillSortReason]);
      expect(find.text(kGoalOfferTitle), findsNothing);
    });

    testWidgets('a reply of the wrong length counts as a failed call',
        (tester) async {
      final saves = _Saves();
      final caught = CaughtCapture();
      await _link(tester, saves, sort: _Sort((goals, items) => ['k1']).call);
      expect(saves.list.single.$2[kSkillOfField], isEmpty);
      expect(caught.reports.single.error, isA<FormatException>());
    });

    testWidgets('a slow call saves an empty map after the timeout',
        (tester) async {
      final saves = _Saves();
      final caught = CaughtCapture();
      final never = Completer<List<String?>>();
      await _link(tester, saves,
          sort: _Sort((goals, items) => never.future).call,
          sortTimeout: const Duration(seconds: 5),
          settle: false);
      await tester.pump();
      expect(saves.list, isEmpty);
      expect(find.text(kGoalOfferSavingLine), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(saves.list.single.$2[kSkillOfField], isEmpty);
      expect(saves.list.single.$2[kGoalIdsField], ['k1']);
      expect(caught.reports.single.error, isA<TimeoutException>());
    });

    testWidgets('an unvetted subject gets no call and saves an empty map',
        (tester) async {
      final saves = _Saves();
      final caught = CaughtCapture();
      final sort = _Sort((goals, items) => ['k1', 'k1']);
      await _link(tester, saves, sort: sort.call, subject: 'French');

      expect(sort.calls, isEmpty);
      expect(saves.list.single.$2[kSkillOfField], isEmpty);
      expect(saves.list.single.$2[kGoalIdsField], ['k1']);
      expect(caught.reasons, isEmpty);
    });

    testWidgets('two linked goals are both sent, in the order shown',
        (tester) async {
      final saves = _Saves();
      final sort = _Sort((goals, items) => ['k2', 'k1']);
      await _link(tester, saves, sort: sort.call, chosen: const ['k2', 'k1']);
      expect([for (final g in sort.calls.single.$1) g.id], ['k1', 'k2']);
      expect(
          saves.list.single.$2[kSkillOfField], {'m1.水': 'k2', 'm1.ねこ': 'k1'});
    });

    test('a sort reply that is not a skills list throws', () {
      expect(
          skillSortReplyOf({
            'skills': ['k1', null]
          }),
          ['k1', null]);
      for (final bad in <Object?>[
        null,
        'k1',
        {'skills': 'k1'},
        {
          'skills': [1]
        },
      ]) {
        expect(() => skillSortReplyOf(bad), throwsFormatException,
            reason: '$bad');
      }
    });

    test('the sort items are each lesson item once, in sheet and lesson order',
        () {
      final items = sheetSortItemsOf([
        LessonSheet(id: 'm1', number: null, title: '', lessons: [
          _lesson('m1', 1, [_item('a'), _item('p', LessonItemKind.pattern)]),
          _lesson('m1', 2, [_item('p', LessonItemKind.pattern), _item('b')]),
        ]),
      ]);
      expect([for (final i in items) (i.id, i.kind)],
          [('a', 'word'), ('p', 'pattern'), ('b', 'word')]);
    });
  });

  group('One item the sort cannot read costs that item, not the sort (D3)', () {
    /// The lessons of a sheet of two words, a pattern, its example and [tables].
    List<LessonSheet> sheetsWith(List<Map<String, Object?>> tables) =>
        buildLeanSheets(LeanDoc.fromJson({
          'sheets': [
            {..._record('m1'), 'tables': tables}
          ]
        }));

    const cells = [
      ['', 'plain', 'polite'],
      ['eat', 'たべる', 'たべます'],
      ['drink', 'のむ', 'のみます'],
    ];
    const untitled = <String, Object?>{
      'cells': cells,
      'marked': [
        [1, 2]
      ],
    };

    List<LessonItem> itemsOf(List<LessonSheet> sheets) => [
          for (final s in sheets)
            for (final l in s.lessons) ...l.items
        ];

    test('an untitled table is left out, and the other items are sent', () {
      final sheets = sheetsWith([untitled]);
      // The sheet does hold the table, with a blank label.
      final table = itemsOf(sheets).where((i) => i.id == 'm1.t0').toList();
      expect([for (final t in table) (t.kind, t.label, t.en)],
          [(LessonItemKind.table, '', '')]);

      expect([for (final i in sheetSortItemsOf(sheets)) (i.id, i.surface)],
          [('m1.水', '水'), ('m1.p0', '〜を ください'), ('m1.ねこ', 'ねこ')]);
    });

    test('a table with a title is sent, and a title of spaces is not', () {
      expect(
          sheetSortItemsOf(sheetsWith([
            {...untitled, 'title': 'Polite forms'}
          ])),
          contains(const SheetSortItem(
              id: 'm1.t0',
              surface: 'Polite forms',
              meaning: '',
              kind: 'table')));
      expect([
        for (final i in sheetSortItemsOf(sheetsWith([
          {...untitled, 'title': ' 　'}
        ])))
          i.id
      ], isNot(contains('m1.t0')));
    });

    test('a blank label with a meaning sends the meaning as the surface', () {
      const blank = LessonItem(
          id: 'm1.e0', kind: LessonItemKind.sentence, label: ' ', en: 'Hello.');
      const nothing =
          LessonItem(id: 'm1.e1', kind: LessonItemKind.sentence, label: '');
      const spaces = LessonItem(
          id: 'm1.e2', kind: LessonItemKind.sentence, label: '', en: ' \n');
      final items = sheetSortItemsOf([
        LessonSheet(id: 'm1', number: null, title: '', lessons: [
          _lesson('m1', 1, [blank, nothing, _item('a'), spaces]),
        ]),
      ]);
      expect(items, const [
        SheetSortItem(
            id: 'm1.e0',
            surface: 'Hello.',
            meaning: 'Hello.',
            kind: 'sentence'),
        SheetSortItem(id: 'a', surface: 'a', meaning: '', kind: 'word'),
      ]);
    });

    testWidgets(
        'a sheet with an untitled table still gets its other items sorted',
        (tester) async {
      final saves = _Saves();
      final caught = CaughtCapture();
      // The reply is in the order of the items sent.
      final sort = _Sort((goals, items) => ['k1', null, 'k1']);
      await _link(tester, saves,
          sort: sort.call, items: sheetSortItemsOf(sheetsWith([untitled])));

      expect([for (final i in sort.calls.single.$2) i.id],
          ['m1.水', 'm1.p0', 'm1.ねこ']);
      expect(saves.list.single.$2, {
        kGoalIdsField: ['k1'],
        kLeanSheetIdsField: ['m1'],
        // The table and the unsorted pattern are left out, so they go to the sheet skill.
        kSkillOfField: {'m1.水': 'k1', 'm1.ねこ': 'k1'},
      });
      expect(caught.reasons, isEmpty);
    });

    test('the request cuts each long field to the cap, and sends no item id',
        () {
      final long = 'あ' * (kSkillSortFieldChars + 40);
      final cut = 'あ' * kSkillSortFieldChars;
      final atCap = 'x' * kSkillSortFieldChars;
      final request = skillSortRequestOf([
        _goal('k1', const [], canDo: long, keyPhrase: long),
        _goal('k2', const [], canDo: atCap, keyPhrase: ''),
      ], [
        SheetSortItem(id: 'm1.e0', surface: long, meaning: long, kind: long),
        const SheetSortItem(
            id: 'm1.水', surface: '水', meaning: 'water', kind: 'word'),
      ]);
      expect(request, {
        'goals': [
          {'id': 'k1', 'canDo': cut, 'keyPhrase': cut},
          {'id': 'k2', 'canDo': atCap, 'keyPhrase': ''},
        ],
        'items': [
          {'surface': cut, 'meaning': cut, 'kind': cut},
          {'surface': '水', 'meaning': 'water', 'kind': 'word'},
        ],
      });
    });

    test('a cut never splits a surrogate pair', () {
      // 😀 is two UTF-16 units, and the cap falls between them.
      final text = '${'x' * (kSkillSortFieldChars - 1)}😀tail';
      expect(skillSortField(text), 'x' * (kSkillSortFieldChars - 1));
      // A pair that ends at the cap is kept whole.
      final whole = '${'x' * (kSkillSortFieldChars - 2)}😀tail';
      expect(skillSortField(whole), '${'x' * (kSkillSortFieldChars - 2)}😀');
      expect(skillSortField('😀'), '😀');
      expect(skillSortField(''), '');
    });

    test('the field cap is the one the callable holds', () {
      final source =
          File('firebase/sheet_functions/skills.js').readAsStringSync();
      final caps = RegExp(r'^const MAX_FIELD_CHARS = (\d+);$', multiLine: true)
          .allMatches(source)
          .toList();
      expect(caps, hasLength(1));
      expect(int.parse(caps.single.group(1)!), kSkillSortFieldChars);
      // The app names the cap only through the constant.
      final app = File('lib/quiet_room/sheets/goal_linking_widget.dart')
          .readAsStringSync();
      expect(RegExp(r'\b' '$kSkillSortFieldChars' r'\b').allMatches(app),
          hasLength(1));
    });
  });
}
