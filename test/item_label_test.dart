// The meaning of an item, and words with the same kana (onboarding plan 2026-12-11, Task 5,
// #396, End state 4).
//
// The item label helper looks up a word item's JpWord by its item id. The item page shows the
// English and the kanji form. A list that holds two words with the same kana shows each one's
// English beside it, on the skill page and on the starter tree. A list with one word of a kana
// keeps the plain kana.
//
// The test course (test/fixtures/course) has two words read はし: 橋 "bridge" (L32_06) and 箸
// "chopsticks" (L33_06). The starter tree runs on a made-up course with one shared kana.

import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show kCourseLessonsFile;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree_widget.dart';
import 'package:habit_craft/quiet_room/item_label.dart';
import 'package:habit_craft/quiet_room/lesson_catalog.dart';

import 'course_fixture.dart' show FixtureCourseSource;
import 'jp_screen_harness.dart'
    show ReportCapture, holdHttpRequests, kReportCaughtLibrary;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final Map<String, dynamic> lessonsJson =
    _read('test/fixtures/course/jp_lessons.json');

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'), lessonsJson);

final words = ItemWords.of(JpLessonsDoc.fromJson(lessonsJson));

const String bridgeId = 'L32_06';
const String chopsticksId = 'L33_06';

ItemDef item(String id) => catalog.byId(id)!;

/// A word of the test course whose kana no other word has.
ItemDef get loneWord => catalog.ofKind(ItemKind.word).first;

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

final clock = FixedClock(DateTime(2026, 12, 10, 12));
int get today => clock.today();

BigGoal bigGoal() => BigGoal(
      id: 'five',
      why: 'Because I want to.',
      endState: 'Speak like a 5-year-old.',
      startDay: today,
      dueDay: today + 400,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'it is Sunday', action: 'check in'),
      practiceDaysPerWeek: 5,
      sizeEstimate: 100,
    );

SmallGoal skillOf(List<String> items) => SmallGoal(
      id: 'skill',
      bigGoalId: 'five',
      canDo: 'I can cross a bridge.',
      itemIds: items,
      startDay: 10,
      endDay: 350,
      milestoneDay: 340,
      keyPhrase: 'はしをわたります',
      successQuestions: const ['One?', 'Two?', 'Three?'],
    );

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await settle(tester);
}

Finder row(String id) => find.byKey(ValueKey('skill-item-$id'));

Finder inside(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching, matchRoot: true);

void main() {
  setUpAll(holdHttpRequests);
  // Each page test reads the words file in its own zone: a parsed copy from an earlier test
  // would never resolve under this test's pumps.
  setUp(LessonCatalog.resetForTest);

  group('the item label helper', () {
    test('looks up a word item\'s JpWord by its item id', () {
      final bridge = words.byItemId(bridgeId)!;
      expect(bridge.kana, 'はし');
      expect(bridge.gloss, 'bridge');
      expect(itemKanji(bridge), '橋');
      expect(words.byItemId(chopsticksId)!.gloss, 'chopsticks');
      expect(itemKanji(words.byItemId(chopsticksId)), '箸');
      expect(words.byItemId('not-an-item'), isNull);
    });

    test('the meaning of a word is its English, and a grammar point has none',
        () {
      expect(itemMeaning(item(bridgeId), word: words.byItemId(bridgeId)),
          'bridge');
      // Without its JpWord, the word's own card gives the same English.
      expect(itemMeaning(item(chopsticksId)), 'chopsticks');
      expect(itemMeaning(catalog.ofKind(ItemKind.grammar).first), isNull);
      expect(itemKanji(null), isNull);
    });

    test('a word whose kana another word of the list has shows its English',
        () {
      final list = [item(bridgeId), item(chopsticksId), loneWord];
      final shared = sameKanaOf(list);
      expect(shared, {'はし'});
      expect(itemListLabel(item(bridgeId), sameKana: shared), 'はし (bridge)');
      expect(itemListLabel(item(chopsticksId), sameKana: shared),
          'はし (chopsticks)');
      expect(itemListLabel(loneWord, sameKana: shared), loneWord.title);
    });

    test('a list with one word of a kana keeps the plain kana', () {
      final list = [item(bridgeId), loneWord];
      expect(sameKanaOf(list), isEmpty);
      expect(itemListLabel(item(bridgeId), sameKana: sameKanaOf(list)), 'はし');
    });

    test('a word the list repeats does not share its kana with itself', () {
      expect(sameKanaOf([item(bridgeId), item(bridgeId)]), isEmpty);
      expect(sameKanaOf([item(bridgeId), loneWord, item(bridgeId)]), isEmpty);
      expect(
          itemListLabel(item(bridgeId),
              sameKana: sameKanaOf([item(bridgeId), item(bridgeId)])),
          'はし');
    });

    test('a repeated word still shares its kana with another word', () {
      expect(sameKanaOf([item(bridgeId), item(bridgeId), item(chopsticksId)]),
          {'はし'});
      expect(
          sameKanaOf([item(chopsticksId), item(bridgeId), item(chopsticksId)]),
          {'はし'});
    });
  });

  group('the item page', () {
    testWidgets('shows the English and the kanji form of a word',
        (tester) async {
      await pumpScreen(
          tester,
          ItemDetailWidget(
              itemId: bridgeId,
              store: JpStoreMemory(),
              catalog: catalog,
              goals: const FakeGoals(GoalSnapshot()),
              clock: clock));
      expect(find.text('はし'), findsOneWidget);
      expect(inside(find.byKey(const ValueKey('item-kanji')), find.text('橋')),
          findsOneWidget);
      expect(
          inside(
              find.byKey(const ValueKey('item-meaning')), find.text('bridge')),
          findsOneWidget);
    });

    testWidgets('tells the two はし words apart', (tester) async {
      await pumpScreen(
          tester,
          ItemDetailWidget(
              itemId: chopsticksId,
              store: JpStoreMemory(),
              catalog: catalog,
              goals: const FakeGoals(GoalSnapshot()),
              clock: clock));
      expect(find.text('箸'), findsOneWidget);
      expect(find.text('chopsticks'), findsOneWidget);
      expect(find.text('橋'), findsNothing);
      expect(find.text('bridge'), findsNothing);
    });

    testWidgets(
        'a words file that fails to load keeps the English from the card and '
        'shows no kanji', (tester) async {
      LessonCatalog.useSourceForTest(
          const FixtureCourseSource(files: {kCourseLessonsFile: null}));
      addTearDown(
          () => LessonCatalog.useSourceForTest(const FixtureCourseSource()));
      final capture = ReportCapture();
      await pumpScreen(
          tester,
          ItemDetailWidget(
              itemId: bridgeId,
              store: JpStoreMemory(),
              catalog: catalog,
              goals: const FakeGoals(GoalSnapshot()),
              clock: clock));
      expect(find.text('はし'), findsOneWidget);
      expect(find.text('bridge'), findsOneWidget);
      expect(find.byKey(const ValueKey('item-kanji')), findsNothing);
      expect([
        for (final r in capture.stop())
          if (r.library == kReportCaughtLibrary) r.context.toString()
      ], contains('while loading the word of the item $bridgeId'));
    });

    testWidgets(
        'a words file from another course than the catalog\'s shows no kanji '
        'and keeps the English from the card', (tester) async {
      // The catalog's L32_06 is かさ "umbrella". The fixture course's L32_06 is はし 橋 "bridge".
      final otherCourse = ItemCatalog.fromDocs({
        'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
      }, {
        'lessons': [
          {
            'lesson': 32,
            'items': [
              {'id': bridgeId, 'kana': 'かさ', 'gloss': 'umbrella'},
            ],
          },
        ],
      });
      await pumpScreen(
          tester,
          ItemDetailWidget(
              itemId: bridgeId,
              store: JpStoreMemory(),
              catalog: otherCourse,
              goals: const FakeGoals(GoalSnapshot()),
              clock: clock));
      expect(find.text('umbrella'), findsOneWidget);
      expect(find.byKey(const ValueKey('item-kanji')), findsNothing);
      expect(find.text('橋'), findsNothing);
      expect(find.text('bridge'), findsNothing);
    });

    testWidgets('a grammar point shows no meaning line', (tester) async {
      await pumpScreen(
          tester,
          ItemDetailWidget(
              itemId: catalog.ofKind(ItemKind.grammar).first.id,
              store: JpStoreMemory(),
              catalog: catalog,
              goals: const FakeGoals(GoalSnapshot()),
              clock: clock));
      expect(find.byKey(const ValueKey('item-meaning')), findsNothing);
      expect(find.byKey(const ValueKey('item-kanji')), findsNothing);
    });
  });

  group('the skill page', () {
    testWidgets('two words with the same kana each show their English',
        (tester) async {
      final lone = loneWord;
      await pumpScreen(
          tester,
          SkillDetailWidget(
              skillId: 'skill',
              goals: FakeGoals(GoalSnapshot(bigGoals: [
                bigGoal()
              ], smallGoals: [
                skillOf([bridgeId, chopsticksId, lone.id])
              ])),
              store: JpStoreMemory(),
              catalog: catalog));
      expect(inside(row(bridgeId), find.text('はし (bridge)')), findsOneWidget);
      expect(inside(row(chopsticksId), find.text('はし (chopsticks)')),
          findsOneWidget);
      expect(inside(row(lone.id), find.text(lone.title)), findsOneWidget);
    });
  });

  group('the starter tree', () {
    /// One word lesson with two words read かさ: an umbrella and a pile.
    final sameKana = ItemCatalog.fromDocs({
      'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
    }, {
      'lessons': [
        {
          'lesson': 1,
          'items': [
            {'id': 'w1', 'kana': 'かさ', 'gloss': 'umbrella'},
            {'id': 'w2', 'kana': 'かさ', 'gloss': 'pile'},
            {'id': 'w3', 'kana': 'いぬ', 'gloss': 'dog'},
          ],
        },
      ],
    });

    testWidgets('lists two tools with the same kana with their English',
        (tester) async {
      final goals =
          GoalStore(firestore: FakeFirebaseFirestore(), uid: 'learner-1');
      await tester.runAsync(() => goals.saveBigGoal(bigGoal()));
      await pumpScreen(
          tester,
          StarterTreeWidget(
              bigGoalId: 'five',
              goals: goals,
              store: JpStoreMemory(),
              catalog: sameKana,
              clock: clock));
      final pick = find.byKey(const ValueKey('starter-template-everydayTalk'));
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await settle(tester);
      expect(find.text('Tools: かさ (umbrella), かさ (pile), いぬ'), findsOneWidget);
    });
  });
}
