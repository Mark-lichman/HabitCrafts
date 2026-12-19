// Tests for "I did it", the milestone reminders and completing a goal (plan 2026-11-30, Task 17,
// End state 19; spec docs/learning-and-mastery-pathways.md, "Completion self-assessment" and
// "Good goals", the check-in row).
//
// "I did it" opens only when nothing in the small goal is in Learning. It asks the 3 success
// questions, how much help, how much English and one feeling word (a starter or the learner's
// own), on the pages that i_did_it_pages_test.dart covers. The celebration quotes the key phrase,
// the can-do adds 1 Conversation point tagged "you said", and the done moment reports units so far
// and units still waiting. A "Not yet" or "A lot" never blocks completion: the screen offers "Do it
// again" and "Level up". The whole big goal can be marked complete at any time, its unfinished
// items stay in Learning and can join a new goal, and then-and-now follows. How much English is a
// trend on the big goal, never a gate. The day before the milestone a reminder shows the key
// phrase; on the day the app asks "Did it happen?".
//
// The goals and items are made up (D4).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart'
    show SeedLessons;
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightCard, TonightPanel;
import 'package:habit_craft/quiet_room/goals/big_goal_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_setup_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/milestone_reminder.dart';
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

/// A goal source that holds [snapshot].
class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

const int today = 400;
final now = dayStart(today).add(const Duration(hours: 8));

/// A made-up course: three words on lesson 1.
final catalog = ItemCatalog.fromDocs({
  'conjugation': {'forms': <String>[], 'verbs': <Map<String, dynamic>>[]},
}, {
  'lessons': [
    {
      'lesson': 1,
      'items': [
        {'id': 'mizu', 'kana': 'みず', 'gloss': 'water'},
        {'id': 'ocha', 'kana': 'おちゃ', 'gloss': 'tea'},
        {'id': 'pan', 'kana': 'ぱん', 'gloss': 'bread'},
      ],
    },
  ],
});

List<String> get wordIds => [for (final i in catalog.items) i.id];

BigGoal coffee({GoalStatus status = GoalStatus.active}) => BigGoal(
      id: 'coffee',
      why: 'Takako-san is my friend.',
      endState: 'A coffee with Takako-san in Japanese.',
      startDay: today - 30,
      dueDay: today + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: const IfThen(cue: 'I am tired', action: 'do one card'),
      status: status,
    );

const String keyPhrase = 'お寿司が好きです。たかこさんは？';

const String orderCanDo = 'I can order a coffee.';

/// A skill with no items and no milestone near [today]: the gate of a locked [food].
SmallGoal order({int? doneDay}) => SmallGoal(
      id: 'order',
      bigGoalId: 'coffee',
      canDo: orderCanDo,
      itemIds: const [],
      roots: const {CoreSkill.conversation},
      startDay: today - 20,
      endDay: today + 3,
      milestoneDay: today + 50,
      keyPhrase: '',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

/// [gate] names the skill that must be done first. Null leaves the skill with no gate.
SmallGoal food(
        {List<String>? items,
        int? doneDay,
        int milestone = today,
        String? gate}) =>
    SmallGoal(
      id: 'food',
      bigGoalId: 'coffee',
      canDo: 'I can tell Takako-san what I like to eat.',
      gate: [if (gate != null) gate],
      itemIds: items ?? wordIds.take(2).toList(),
      roots: const {CoreSkill.words, CoreSkill.conversation},
      startDay: today - 20,
      endDay: today + 5,
      milestoneDay: milestone,
      keyPhrase: keyPhrase,
      successQuestions: const [
        'Did I say what I like to eat?',
        'Did I ask what she likes?',
        'Did I use at most a couple of English words?',
      ],
      doneDay: doneDay,
    );

/// The first word Mastered on day 390, the second waiting for a surprise check, the third in
/// Learning.
Map<String, MasteryState> mastery() {
  final ids = wordIds;
  return {
    ids[0]: MasteryState(
        itemId: ids[0],
        status: MasteryStatus.mastered,
        leftLearningOn: 370,
        masteredOn: 390,
        checks: 3),
    ids[1]: MasteryState(
        itemId: ids[1],
        status: MasteryStatus.waiting,
        leftLearningOn: 395,
        checks: 1),
    ids[2]:
        MasteryState(itemId: ids[2], status: MasteryStatus.learning, checks: 0),
  };
}

Future<JpStoreMemory> storeWith(Map<String, MasteryState> states) async {
  final store = JpStoreMemory();
  for (final s in states.values) {
    await store.putMastery(s);
  }
  return store;
}

Future<GoalStore> goalStoreWith(List<BigGoal> bigs, List<SmallGoal> smalls,
    [List<SelfAssessment> assessments = const []]) async {
  final store = GoalStore(firestore: FakeFirebaseFirestore(), uid: 'learner');
  for (final b in bigs) {
    await store.saveBigGoal(b);
  }
  for (final s in smalls) {
    await store.saveSmallGoal(s);
  }
  for (final a in assessments) {
    await store.saveAssessment(a);
  }
  return store;
}

SelfAssessment assessment(String skill, int day, EnglishLevel english,
        {List<SuccessAnswer> answers = const [
          SuccessAnswer.yes,
          SuccessAnswer.yes,
          SuccessAnswer.yes
        ],
        HelpLevel help = HelpLevel.none,
        String feeling = 'proud'}) =>
    SelfAssessment(
        smallGoalId: skill,
        day: day,
        answers: answers,
        help: help,
        english: english,
        feeling: feeling);

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await settle(tester);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await settle(tester);
}

Future<void> tapKey(WidgetTester tester, String key) =>
    tap(tester, find.byKey(ValueKey(key)));

/// Whether the button keyed [key] takes a tap. The key sits on a Material button, or on a
/// Quiet Room control that draws one inside it (big goal upkeep, plan 2026-12-09, Task 6).
bool enabled(WidgetTester tester, String key) {
  final button = tester.widget<ButtonStyleButton>(find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      matchRoot: true));
  return button.onPressed != null;
}

/// Answers every question of "I did it", page by page, and stops on the feeling page.
Future<void> answerAll(WidgetTester tester,
    {List<String> answers = const ['yes', 'yes', 'yes'],
    String help = 'none',
    String english = 'aLittle',
    String feeling = 'Proud'}) async {
  for (var i = 0; i < answers.length; i++) {
    await tapKey(tester, 'ia-q$i-${answers[i]}');
  }
  await tapKey(tester, 'ia-next');
  await tapKey(tester, 'ia-help-$help');
  await tapKey(tester, 'ia-english-$english');
  await tapKey(tester, 'ia-next');
  await tapKey(tester, 'ia-feeling-$feeling');
}

/// Every word on screen, lower case.
String screenWords(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' ')
    .toLowerCase();

void main() {
  setUpAll(holdHttpRequests);

  group('when "I did it" opens, pure', () {
    test('only when every item of the small goal has left Learning', () {
      final m = mastery();
      final ready = food();
      expect(selfAssessmentOpens(ready, [ready], m), isTrue);
      final growing = food(items: wordIds);
      expect(selfAssessmentOpens(growing, [growing], m), isFalse);
      // An item with no state yet is still in Learning.
      final unseen = food(items: [...wordIds.take(2), 'unseen']);
      expect(selfAssessmentOpens(unseen, [unseen], m), isFalse);
      // A skill already done does not open again.
      final done = food(doneDay: today - 1);
      expect(selfAssessmentOpens(done, [done], m), isFalse);
    });

    test('"Not yet" or "A lot" of help offers Do it again', () {
      expect(
          offersRetry(assessment('food', today, EnglishLevel.none)), isFalse);
      expect(
          offersRetry(assessment('food', today, EnglishLevel.none,
              answers: const [
                SuccessAnswer.yes,
                SuccessAnswer.notYet,
                SuccessAnswer.yes
              ])),
          isTrue);
      expect(
          offersRetry(assessment('food', today, EnglishLevel.none,
              help: HelpLevel.aLot)),
          isTrue);
    });

    test('the feeling words are the starters, then the learner\'s own', () {
      final choices = feelingChoices([
        assessment('a', 1, EnglishLevel.none, feeling: 'giddy'),
        assessment('b', 2, EnglishLevel.none, feeling: 'proud'),
        assessment('c', 3, EnglishLevel.none, feeling: 'giddy'),
      ]);
      expect(choices.take(kFeelingStarters.length), kFeelingStarters);
      expect(choices.skip(kFeelingStarters.length), ['giddy']);
    });

    test('the celebration quotes the key phrase', () {
      final lines = celebrationLines(food(), today);
      expect(lines.join(' '), contains(keyPhrase));
      // The can-do turned to the learner: "I can" reads "You can", "I" reads "you".
      expect(lines.first, 'You can tell Takako-san what you like to eat now.');
    });

    test(
        'units so far count the can-do once it is done; waiting are not Mastered',
        () {
      final m = mastery();
      final before = unitsOf(coffee(), [food()], m);
      expect((before.soFar, before.waiting), (1, 1));
      final after = unitsOf(coffee(), [food(doneDay: today)], m);
      expect((after.soFar, after.waiting), (2, 1));
      expect(unitsLine(after), '2 units so far on this goal. 1 still waiting.');
    });

    test('the can-do adds 1 Conversation point', () {
      final m = mastery();
      SkillLevel conversationWith(SmallGoal s) => coreSkillsOf(
            items: catalog.items,
            mastery: m,
            studied: const SeedLessons(wordLessons: {}, grammarLessons: {}),
            goals: GoalSnapshot(bigGoals: [coffee()], smallGoals: [s]),
          ).conversation;
      expect(conversationWith(food()).units, 0);
      expect(conversationWith(food(doneDay: today)).units, 1);
    });

    test('How much English is a trend on the big goal, oldest first', () {
      final other = SmallGoal.fromMap({...food().toMap(), 'id': 'ask'});
      final away = SmallGoal.fromMap(
          {...food().toMap(), 'id': 'pack', 'bigGoalId': 'trip'});
      final trend = englishTrend(coffee(), [
        food(),
        other,
        away
      ], [
        assessment('ask', 20, EnglishLevel.aLittle),
        assessment('food', 10, EnglishLevel.aLot),
        assessment('pack', 15, EnglishLevel.none),
        assessment('food', 30, EnglishLevel.none),
      ]);
      expect(
          trend, [EnglishLevel.aLot, EnglishLevel.aLittle, EnglishLevel.none]);
      expect(englishTrendLine(trend),
          'How much English, oldest first: A lot, A little, None.');
      expect(englishTrendLine(const []), isNull);
    });
  });

  group('the "I did it" screen', () {
    testWidgets('with an item still in Learning, it does not open',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food(items: wordIds)]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      expect(find.text(kNotReadyLine), findsOneWidget);
      expect(find.text('1 item is still in Learning.'), findsOneWidget);
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsNothing);
    });

    testWidgets(
        'a locked skill names its gate, not Learning, though every item has left Learning',
        (tester) async {
      final store = await storeWith(mastery());
      // Both of the locked skill's items have left Learning. Its gate skill is not done.
      final goals =
          await goalStoreWith([coffee()], [order(), food(gate: 'order')]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      final words = screenWords(tester);
      expect(find.text('Opens after: $orderCanDo'), findsOneWidget);
      expect(words, isNot(contains('still in learning')));
      expect(words, isNot(contains('has left learning')));
      expect(words, isNot(contains('already did')));
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsNothing);
    });

    testWidgets('a locked skill with an item in Learning names only its gate',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith(
          [coffee()], [order(), food(items: wordIds, gate: 'order')]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      expect(find.text('Opens after: $orderCanDo'), findsOneWidget);
      expect(screenWords(tester), isNot(contains('still in learning')));
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsNothing);
    });

    testWidgets('a gate that names no skill shows its id', (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food(gate: 'gone')]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      expect(find.text('Opens after: gone'), findsOneWidget);
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsNothing);
    });

    testWidgets('once the gate skill is done, the locked skill opens',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith(
          [coffee()], [order(doneDay: today - 1), food(gate: 'order')]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      expect(find.textContaining('Opens after'), findsNothing);
      // The first of the four pages: the learner's own questions.
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsOneWidget);
    });

    testWidgets('a done skill opened again says it is done, not Learning',
        (tester) async {
      final store = await storeWith(mastery());
      // Done with an item in Learning: the Learning reason must still stay away.
      final goals = await goalStoreWith(
          [coffee()], [food(items: wordIds, doneDay: today - 1)]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      final words = screenWords(tester);
      expect(find.text('You already did this one.'), findsOneWidget);
      expect(words, isNot(contains('still in learning')));
      expect(words, isNot(contains('has left learning')));
      expect(words, isNot(contains('opens after')));
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsNothing);
    });

    testWidgets('a skill not on the account says so', (tester) async {
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'gone',
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory(),
              clock: FixedClock(now)));
      expect(find.text(kNoSkillLine), findsOneWidget);
    });

    testWidgets(
        'every answer is one tap, and saving marks the skill done with a celebration',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      // The 3 success questions first; help, How much English and the feeling word follow on
      // their own pages (i_did_it_pages_test.dart).
      for (final q in food().successQuestions) {
        expect(find.text(q), findsOneWidget);
      }
      await answerAll(tester);
      expect(find.text(kFeelingQuestion), findsOneWidget);
      for (final w in kFeelingStarters) {
        expect(find.byKey(ValueKey('ia-feeling-$w')), findsOneWidget);
      }
      expect(enabled(tester, 'ia-submit'), isTrue);
      await tapKey(tester, 'ia-submit');

      final saved = await tester.runAsync(goals.assessments);
      final a = saved!.single;
      expect(a.smallGoalId, 'food');
      expect(a.day, today);
      expect(a.answers, List.filled(3, SuccessAnswer.yes));
      expect(a.help, HelpLevel.none);
      expect(a.english, EnglishLevel.aLittle);
      expect(a.feeling, 'Proud');
      final stored = await tester.runAsync(goals.load);
      expect(stored!.smallGoals.single.doneDay, today);

      // The celebration quotes the key phrase.
      expect(find.textContaining(keyPhrase), findsOneWidget);
      // 1 Conversation point, tagged as self-reported.
      expect(find.text(kConversationPointLine), findsOneWidget);
      expect(find.text(kYouSaidTag), findsOneWidget);
      // Units so far: the Mastered word and the can-do. Still waiting: the waiting word.
      expect(find.text('2 units so far on this goal. 1 still waiting.'),
          findsOneWidget);
      // All yes and no help: no retry offered, Level up still is.
      expect(find.byKey(const ValueKey('ia-again')), findsNothing);
      expect(find.byKey(const ValueKey('ia-level-up')), findsOneWidget);
    });

    testWidgets(
        '"Not yet" still completes, and offers Do it again and Level up',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      await answerAll(tester,
          answers: const ['yes', 'notYet', 'yes'], english: 'aLot');
      await tapKey(tester, 'ia-submit');
      final stored = await tester.runAsync(goals.load);
      expect(stored!.smallGoals.single.doneDay, today,
          reason: 'a "Not yet" never blocks completion');
      expect(find.text(kDoItAgain), findsOneWidget);
      expect(find.text(kLevelUp), findsOneWidget);
    });

    testWidgets('"A lot" of help offers Do it again', (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      await answerAll(tester, help: 'aLot');
      await tapKey(tester, 'ia-submit');
      expect(find.byKey(const ValueKey('ia-again')), findsOneWidget);
      expect(find.byKey(const ValueKey('ia-level-up')), findsOneWidget);
    });

    testWidgets('Do it again opens the setup with the same can-do and tools',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: FixedClock(now)));
      await answerAll(tester, answers: const ['notYet', 'yes', 'yes']);
      await tapKey(tester, 'ia-submit');
      await tapKey(tester, 'ia-again');
      await tester.pumpAndSettle();
      expect(find.byType(GoalSetupWidget), findsOneWidget);
      final canDo =
          tester.widget<TextField>(find.byKey(const ValueKey('goal-can-do')));
      expect(canDo.controller!.text, food().canDo);
      final phrase = tester
          .widget<TextField>(find.byKey(const ValueKey('goal-key-phrase')));
      expect(phrase.controller!.text, keyPhrase);
    });

    testWidgets('Level up opens the small goal setup for the same big goal',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              catalog: catalog,
              clock: FixedClock(now)));
      await answerAll(tester);
      await tapKey(tester, 'ia-submit');
      await tapKey(tester, 'ia-level-up');
      await tester.pumpAndSettle();
      expect(find.byType(GoalSetupWidget), findsOneWidget);
      expect(find.text(kWriteMyOwn), findsOneWidget);
    });

    testWidgets('the learner can add their own feeling word', (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      await answerAll(tester);
      await tapKey(tester, 'ia-add-own');
      await tester.enterText(
          find.byKey(const ValueKey('ia-feeling-own')), '  giddy ');
      await tester.pump();
      await tapKey(tester, 'ia-feeling-add');
      expect(find.byKey(const ValueKey('ia-feeling-giddy')), findsOneWidget);
      await tapKey(tester, 'ia-submit');
      final saved = await tester.runAsync(goals.assessments);
      expect(saved!.single.feeling, 'giddy');
    });

    testWidgets('a word the learner added before is offered again',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([
        coffee()
      ], [
        food()
      ], [
        assessment('older', 300, EnglishLevel.aLot, feeling: 'giddy'),
      ]);
      await pumpScreen(
          tester,
          SelfAssessmentWidget(
              skillId: 'food',
              goals: goals,
              store: store,
              clock: FixedClock(now)));
      await answerAll(tester);
      expect(find.byKey(const ValueKey('ia-feeling-giddy')), findsOneWidget);
    });

    testWidgets('the skill detail opens "I did it" only when it is ready',
        (tester) async {
      final store = await storeWith(mastery());
      final goals = FakeGoals(GoalSnapshot(bigGoals: [
        coffee()
      ], smallGoals: [
        food(),
        SmallGoal.fromMap({
          ...food(items: wordIds).toMap(),
          'id': 'all',
        }),
      ]));
      await pumpScreen(
          tester,
          SkillDetailWidget(
              skillId: 'all', goals: goals, store: store, catalog: catalog));
      expect(find.byKey(const ValueKey('skill-i-did-it')), findsNothing);
      expect(find.text(kNotReadyLine), findsOneWidget);

      await pumpScreen(
          tester,
          SkillDetailWidget(
              skillId: 'food', goals: goals, store: store, catalog: catalog));
      expect(find.byKey(const ValueKey('skill-i-did-it')), findsOneWidget);
      await tapKey(tester, 'skill-i-did-it');
      await tester.pumpAndSettle();
      expect(find.byType(SelfAssessmentWidget), findsOneWidget);
    });
  });

  group('completing the whole big goal', () {
    testWidgets(
        'the goal can be marked complete with a skill still growing, then then-and-now',
        (tester) async {
      final states = mastery();
      final store = await storeWith(states);
      final growing = food(items: wordIds);
      final goals = await goalStoreWith([coffee()], [growing]);
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'coffee',
              goals: goals,
              clock: FixedClock(now),
              store: store));
      expect(find.byKey(const ValueKey('big-complete')), findsOneWidget);
      await tapKey(tester, 'big-complete');
      await tester.pumpAndSettle();
      await settle(tester);

      final stored = await tester.runAsync(goals.load);
      expect(stored!.bigGoals.single.status, GoalStatus.complete);
      // Unfinished items stay in Learning: completion writes no study state.
      final after = await tester.runAsync(store.allMastery);
      expect(after![wordIds[2]]!.status, MasteryStatus.learning);
      // They are free to join a new goal: no open goal holds them now.
      expect(stored.goalItemIds(), isEmpty);

      // Then-and-now follows.
      expect(find.byType(ThenAndNowWidget), findsOneWidget);
      expect(find.text(kThenAndNowTitle), findsOneWidget);
      expect(find.text(growing.canDo), findsOneWidget);
      expect(
          find.text('Now: 2 of 3 past Learning, 1 Mastered.'), findsOneWidget);
      expect(screenWords(tester), isNot(contains('score')));
    });

    testWidgets('a paused goal can be marked complete too', (tester) async {
      final goals =
          await goalStoreWith([coffee(status: GoalStatus.paused)], [food()]);
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'coffee',
              goals: goals,
              clock: FixedClock(now),
              store: JpStoreMemory()));
      expect(find.byKey(const ValueKey('big-complete')), findsOneWidget);
    });

    testWidgets('a complete goal offers then-and-now, not complete again',
        (tester) async {
      final goals =
          await goalStoreWith([coffee(status: GoalStatus.complete)], [food()]);
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'coffee',
              goals: goals,
              clock: FixedClock(now),
              store: JpStoreMemory()));
      expect(find.byKey(const ValueKey('big-complete')), findsNothing);
      await tapKey(tester, 'big-then-now');
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byType(ThenAndNowWidget), findsOneWidget);
    });

    testWidgets('the English trend shows on the big goal and never gates',
        (tester) async {
      final goals = await goalStoreWith([
        coffee()
      ], [
        food()
      ], [
        assessment('food', 300, EnglishLevel.aLot),
        assessment('food', 350, EnglishLevel.aLittle),
      ]);
      await pumpScreen(
          tester,
          BigGoalWidget(
              goalId: 'coffee',
              goals: goals,
              clock: FixedClock(now),
              store: JpStoreMemory()));
      // A small chart (design update plan Task 12), read aloud as the trend in words.
      expect(
          tester
              .widget<EnglishTrendChart>(find.byType(EnglishTrendChart))
              .trend,
          [EnglishLevel.aLot, EnglishLevel.aLittle]);
      expect(
          find.bySemanticsLabel(
              'How much English, oldest first: A lot, A little.'),
          findsOneWidget);
      // A lot of English never stops completion.
      expect(enabled(tester, 'big-complete'), isTrue);
    });

    testWidgets('then-and-now with no goal named says there is none',
        (tester) async {
      await pumpScreen(
          tester,
          ThenAndNowWidget(
              goals: const FakeGoals(GoalSnapshot.empty),
              store: JpStoreMemory()));
      expect(find.text(kNoCompleteGoalLine), findsOneWidget);
    });
  });

  group('milestone reminders', () {
    final snapshot = GoalSnapshot(bigGoals: [coffee()], smallGoals: [food()]);

    test('the day before the milestone, a reminder shows the key phrase', () {
      final r = milestoneRemindersOf(snapshot, today - 1);
      expect(r.single.kind, ReminderKind.dayBefore);
      expect(r.single.skill.id, 'food');
      expect(reminderLines(r.single).join(' '), contains(keyPhrase));
    });

    test('on the milestone day, the app asks "Did it happen?"', () {
      final r = milestoneRemindersOf(snapshot, today);
      expect(r.single.kind, ReminderKind.onTheDay);
      expect(reminderLines(r.single).first, kDidItHappen);
    });

    test('no reminder on other days, for a done skill or a paused goal', () {
      expect(milestoneRemindersOf(snapshot, today - 2), isEmpty);
      expect(milestoneRemindersOf(snapshot, today + 1), isEmpty);
      expect(
          milestoneRemindersOf(
              GoalSnapshot(
                  bigGoals: [coffee()], smallGoals: [food(doneDay: today - 3)]),
              today),
          isEmpty);
      expect(
          milestoneRemindersOf(
              GoalSnapshot(
                  bigGoals: [coffee(status: GoalStatus.paused)],
                  smallGoals: [food()]),
              today),
          isEmpty);
    });

    test('no reminder for a locked skill, on the day or the day before', () {
      final locked = GoalSnapshot(
          bigGoals: [coffee()], smallGoals: [order(), food(gate: 'order')]);
      expect(milestoneRemindersOf(locked, today), isEmpty);
      expect(milestoneRemindersOf(locked, today - 1), isEmpty);
      // A gate id that names no skill stays shut.
      final noGate =
          GoalSnapshot(bigGoals: [coffee()], smallGoals: [food(gate: 'gone')]);
      expect(milestoneRemindersOf(noGate, today), isEmpty);
      // The gate skill done: the reminder comes back.
      final open = GoalSnapshot(
          bigGoals: [coffee()],
          smallGoals: [order(doneDay: today - 1), food(gate: 'order')]);
      expect(milestoneRemindersOf(open, today).single.skill.id, 'food');
      expect(milestoneRemindersOf(open, today - 1).single.kind,
          ReminderKind.dayBefore);
    });

    test('no reminder for a paused skill or a skill with no big goal', () {
      final paused = SmallGoal.fromMap(
          {...food().toMap(), 'status': GoalStatus.paused.name});
      expect(paused.status, GoalStatus.paused);
      expect(
          milestoneRemindersOf(
              GoalSnapshot(bigGoals: [coffee()], smallGoals: [paused]), today),
          isEmpty);
      expect(milestoneRemindersOf(GoalSnapshot(smallGoals: [food()]), today),
          isEmpty);
    });

    test('reminders come milestone day first, then by id', () {
      final later = SmallGoal.fromMap(
          {...food(milestone: today + 1).toMap(), 'id': 'zeta'});
      final sooner = SmallGoal.fromMap({...food().toMap(), 'id': 'beta'});
      final r = milestoneRemindersOf(
          GoalSnapshot(
              bigGoals: [coffee()], smallGoals: [later, food(), sooner]),
          today);
      expect([for (final x in r) x.skill.id], ['beta', 'food', 'zeta']);
      expect(r.last.kind, ReminderKind.dayBefore);
    });

    testWidgets('"Did it happen?" Yes opens "I did it"', (tester) async {
      final store = await storeWith(mastery());
      final goals = await goalStoreWith([coffee()], [food()]);
      await pumpScreen(
          tester,
          Scaffold(
            body: MilestoneReminderCard(
              reminders: milestoneRemindersOf(snapshot, today),
              goals: goals,
              store: store,
              clock: FixedClock(now),
            ),
          ));
      expect(find.text(kDidItHappen), findsOneWidget);
      await tapKey(tester, 'reminder-yes-food');
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byType(SelfAssessmentWidget), findsOneWidget);
      // Open on its first page, the learner's own questions.
      expect(find.byKey(const ValueKey('ia-q0-yes')), findsOneWidget);
    });

    testWidgets('"Not yet" puts the question away', (tester) async {
      await pumpScreen(
          tester,
          Scaffold(
            body: MilestoneReminderCard(
              reminders: milestoneRemindersOf(snapshot, today),
              goals: FakeGoals(snapshot),
              clock: FixedClock(now),
            ),
          ));
      await tapKey(tester, 'reminder-not-yet-food');
      expect(find.text(kDidItHappen), findsNothing);
    });

    testWidgets(
        'the Tonight panel shows "Did it happen?" over the daily practice card',
        (tester) async {
      await pumpScreen(
          tester,
          Scaffold(
            body: ListView(children: [
              TonightPanel(
                store: JpStoreMemory(),
                catalog: catalog,
                clock: FixedClock(now),
                goals: FakeGoals(snapshot),
              ),
            ]),
          ));
      expect(find.text(kDidItHappen), findsOneWidget);
      expect(find.byType(TonightCard), findsOneWidget);
    });

    testWidgets('the day-before reminder shows the key phrase on screen',
        (tester) async {
      await pumpScreen(
          tester,
          Scaffold(
            body: MilestoneReminderCard(
              reminders: milestoneRemindersOf(snapshot, today - 1),
              goals: FakeGoals(snapshot),
              clock: FixedClock(now),
            ),
          ));
      expect(find.textContaining(keyPhrase), findsOneWidget);
    });
  });
}
