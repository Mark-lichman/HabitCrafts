// Tests for "I did it" as four pages (design update plan 2026-12-06, Task 9, End state 5; the
// FFAssess board).
//
// "I did it" asks its questions on four one-tap pages: the learner's own questions ("Yes" or
// "Not yet"), then help and English, then one feeling word, then the celebration. The starter
// feeling words are Nervous, Fun, Proud, Hard, Easy, Surprised and Close to her, plus "+ Add your
// own". The celebration names the event, quotes the key phrase and the feeling, lists the +1
// lines with skill colour dots and ends on "Back to the quest". No confetti and no streak. The
// save writes the same fields as the one-page form did.
//
// The goals and items are made up (D4).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_store.dart';
import 'package:habit_craft/quiet_room/goals/goal_tree_widget.dart';
import 'package:habit_craft/quiet_room/goals/self_assessment_widget.dart';
import 'package:habit_craft/quiet_room/progress_marks.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

const int today = 400;
final now = dayStart(today).add(const Duration(hours: 8));

const String keyPhrase = 'お寿司が好きです。たかこさんは？';

const List<String> questions = [
  'Did I say what I like to eat?',
  'Did I ask what she likes?',
  'Did I use at most a couple of English words?',
];

BigGoal coffee() => const BigGoal(
      id: 'coffee',
      why: 'Takako-san is my friend.',
      endState: 'A coffee with Takako-san in Japanese.',
      startDay: today - 30,
      dueDay: today + 100,
      checkInWeekday: DateTime.sunday,
      ifThen: IfThen(cue: 'I am tired', action: 'do one card'),
    );

SmallGoal food() => const SmallGoal(
      id: 'food',
      bigGoalId: 'coffee',
      canDo: 'I can tell Takako-san what I like to eat.',
      itemIds: ['mizu'],
      roots: {CoreSkill.words, CoreSkill.conversation},
      startDay: today - 20,
      endDay: today + 5,
      milestoneDay: today,
      keyPhrase: keyPhrase,
      successQuestions: questions,
    );

/// The skill's one item has left Learning, so "I did it" opens.
Future<JpStoreMemory> readyStore() async {
  final store = JpStoreMemory();
  await store.putMastery(const MasteryState(
      itemId: 'mizu',
      status: MasteryStatus.waiting,
      leftLearningOn: 395,
      checks: 1));
  return store;
}

Future<GoalStore> goalStore([List<SelfAssessment> past = const []]) async {
  final store = GoalStore(firestore: FakeFirebaseFirestore(), uid: 'learner');
  await store.saveBigGoal(coffee());
  await store.saveSmallGoal(food());
  for (final a in past) {
    await store.saveAssessment(a);
  }
  return store;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Pumps "I did it" for the food skill and returns its goal store.
Future<GoalStore> pumpIDidIt(WidgetTester tester,
    {List<SelfAssessment> past = const []}) async {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = (await tester.runAsync(readyStore))!;
  final goals = (await tester.runAsync(() => goalStore(past)))!;
  await tester.pumpWidget(MaterialApp(
    home: SelfAssessmentWidget(
        skillId: 'food', goals: goals, store: store, clock: FixedClock(now)),
  ));
  await settle(tester);
  return goals;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await settle(tester);
}

/// Whether the button under [key] takes a tap. The key sits on a Quiet Room control, so this
/// reads the Material button it builds.
bool enabled(WidgetTester tester, String key) =>
    tester
        .widget<ButtonStyleButton>(find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            matchRoot: true))
        .onPressed !=
    null;

/// Every word on screen, lower case.
String screenWords(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' ')
    .toLowerCase();

Future<void> answerQuestions(WidgetTester tester,
    [List<String> answers = const ['yes', 'yes', 'yes']]) async {
  for (var i = 0; i < answers.length; i++) {
    await tapKey(tester, 'ia-q$i-${answers[i]}');
  }
  await tapKey(tester, 'ia-next');
}

Future<void> answerHelpAndEnglish(WidgetTester tester,
    {String help = 'none', String english = 'aLittle'}) async {
  await tapKey(tester, 'ia-help-$help');
  await tapKey(tester, 'ia-english-$english');
  await tapKey(tester, 'ia-next');
}

void main() {
  setUpAll(holdHttpRequests);

  group('the feeling words, pure', () {
    test('the starters are the seven board words', () {
      expect(kFeelingStarters, [
        'Nervous',
        'Fun',
        'Proud',
        'Hard',
        'Easy',
        'Surprised',
        'Close to her',
      ]);
    });

    test(
        'a saved word that matches a starter in another case is not offered twice',
        () {
      final choices = feelingChoices(const [
        SelfAssessment(
            smallGoalId: 'old',
            day: 1,
            answers: [SuccessAnswer.yes],
            help: HelpLevel.none,
            english: EnglishLevel.none,
            feeling: 'proud'),
        SelfAssessment(
            smallGoalId: 'older',
            day: 2,
            answers: [SuccessAnswer.yes],
            help: HelpLevel.none,
            english: EnglishLevel.none,
            feeling: 'giddy'),
      ]);
      expect(choices, [...kFeelingStarters, 'giddy']);
    });

    test('the celebration quotes the key phrase and the feeling', () {
      final lines = celebrationLines(food(), today, feeling: 'Close to her');
      expect(lines.first, 'You can tell Takako-san what you like to eat now.');
      expect(lines, contains('“$keyPhrase”'));
      expect(lines.last, feelingLine('Close to her'));
      expect(feelingLine('Close to her'), contains('“Close to her”'));
    });

    test('the +1 lines are the points the can-do adds, each with its skill',
        () {
      final lines = plusOneLines(food());
      expect(lines.map((l) => (l.skill, l.label)),
          [(CoreSkill.conversation, kConversationPointLine)]);
    });
  });

  group('"I did it" as four pages', () {
    testWidgets('page 1 asks only the learner\'s own questions',
        (tester) async {
      await pumpIDidIt(tester);
      for (final q in questions) {
        expect(find.text(q), findsOneWidget);
      }
      for (var i = 0; i < questions.length; i++) {
        expect(find.byKey(ValueKey('ia-q$i-yes')), findsOneWidget);
        expect(find.byKey(ValueKey('ia-q$i-notYet')), findsOneWidget);
      }
      expect(find.text(kHelpQuestion), findsNothing);
      expect(find.text(kEnglishQuestion), findsNothing);
      expect(find.text(kFeelingQuestion), findsNothing);
      expect(find.bySemanticsLabel('Page 1 of 4'), findsOneWidget);
      // Next waits for every question.
      expect(enabled(tester, 'ia-next'), isFalse);
      await tapKey(tester, 'ia-q0-yes');
      await tapKey(tester, 'ia-q1-notYet');
      expect(enabled(tester, 'ia-next'), isFalse);
      await tapKey(tester, 'ia-q2-yes');
      expect(enabled(tester, 'ia-next'), isTrue);
    });

    testWidgets('page 2 asks help and English, and Back keeps the answers',
        (tester) async {
      await pumpIDidIt(tester);
      await answerQuestions(tester, const ['yes', 'notYet', 'yes']);
      expect(find.text(questions.first), findsNothing);
      expect(find.text(kHelpQuestion), findsOneWidget);
      expect(find.text(kEnglishQuestion), findsOneWidget);
      expect(find.text(kFeelingQuestion), findsNothing);
      expect(find.bySemanticsLabel('Page 2 of 4'), findsOneWidget);
      expect(enabled(tester, 'ia-next'), isFalse);
      await tapKey(tester, 'ia-help-aLittle');
      expect(enabled(tester, 'ia-next'), isFalse);
      await tapKey(tester, 'ia-english-none');
      expect(enabled(tester, 'ia-next'), isTrue);

      await tapKey(tester, 'ia-back');
      expect(find.text(questions.first), findsOneWidget);
      final notYet =
          tester.widget<ChoiceChip>(find.byKey(const ValueKey('ia-q1-notYet')));
      expect(notYet.selected, isTrue);
      expect(enabled(tester, 'ia-next'), isTrue);
    });

    testWidgets('page 3 offers the starter words and "+ Add your own"',
        (tester) async {
      await pumpIDidIt(tester);
      await answerQuestions(tester);
      await answerHelpAndEnglish(tester);
      expect(find.text(kFeelingQuestion), findsOneWidget);
      expect(find.text(kHelpQuestion), findsNothing);
      expect(find.bySemanticsLabel('Page 3 of 4'), findsOneWidget);
      for (final w in kFeelingStarters) {
        expect(find.byKey(ValueKey('ia-feeling-$w')), findsOneWidget);
        expect(find.text(w), findsOneWidget);
      }
      expect(find.text(kAddYourOwn), findsOneWidget);
      // The text box shows only after "+ Add your own".
      expect(find.byKey(const ValueKey('ia-feeling-own')), findsNothing);
      expect(enabled(tester, 'ia-submit'), isFalse);
      await tapKey(tester, 'ia-feeling-Close to her');
      expect(enabled(tester, 'ia-submit'), isTrue);
    });

    testWidgets('a word of the learner\'s own is saved where feelings save',
        (tester) async {
      final goals = await pumpIDidIt(tester);
      await answerQuestions(tester);
      await answerHelpAndEnglish(tester);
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

    testWidgets('saving writes the same fields as the one-page form',
        (tester) async {
      final goals = await pumpIDidIt(tester);
      await answerQuestions(tester, const ['yes', 'notYet', 'yes']);
      await answerHelpAndEnglish(tester, help: 'aLot', english: 'none');
      await tapKey(tester, 'ia-feeling-Proud');
      await tapKey(tester, 'ia-submit');

      final saved = await tester.runAsync(goals.assessments);
      final a = saved!.single;
      expect(a.smallGoalId, 'food');
      expect(a.day, today);
      expect(a.answers,
          [SuccessAnswer.yes, SuccessAnswer.notYet, SuccessAnswer.yes]);
      expect(a.help, HelpLevel.aLot);
      expect(a.english, EnglishLevel.none);
      expect(a.feeling, 'Proud');
      final stored = await tester.runAsync(goals.load);
      expect(stored!.smallGoals.single.doneDay, today);
    });

    testWidgets(
        'page 4 names the event, quotes the phrase and feeling, and lists +1 lines with dots',
        (tester) async {
      await pumpIDidIt(tester);
      await answerQuestions(tester);
      await answerHelpAndEnglish(tester);
      await tapKey(tester, 'ia-feeling-Fun');
      await tapKey(tester, 'ia-submit');

      expect(find.bySemanticsLabel('Page 4 of 4'), findsOneWidget);
      expect(find.text(kFeelingQuestion), findsNothing);
      // The event: what the learner set out to do, turned to them.
      expect(find.text('You can tell Takako-san what you like to eat now.'),
          findsOneWidget);
      expect(find.text('“$keyPhrase”'), findsOneWidget);
      expect(find.text(feelingLine('Fun')), findsOneWidget);
      // +1 Conversation, with the Conversation dot and the "you said" tag.
      final point = find.byKey(const ValueKey('ia-point-conversation'));
      expect(point, findsOneWidget);
      expect(
          find.descendant(
              of: point, matching: find.text(kConversationPointLine)),
          findsOneWidget);
      final dot = tester.widget<SkillDot>(
          find.descendant(of: point, matching: find.byType(SkillDot)));
      expect(dot.skill, CoreSkill.conversation);
      expect(find.descendant(of: point, matching: find.text(kYouSaidTag)),
          findsOneWidget);
      // No confetti, no streak.
      final words = screenWords(tester);
      expect(words, isNot(contains('streak')));
      expect(words, isNot(contains('confetti')));
      expect(words, isNot(contains('in a row')));
    });

    testWidgets('page 4 ends on "Back to the quest", which opens the tree',
        (tester) async {
      await pumpIDidIt(tester);
      await answerQuestions(tester);
      await answerHelpAndEnglish(tester);
      await tapKey(tester, 'ia-feeling-Easy');
      await tapKey(tester, 'ia-submit');

      final back = find.byKey(const ValueKey('ia-back-to-quest'));
      expect(back, findsOneWidget);
      expect(find.text(kBackToTheQuest), findsOneWidget);
      // Nothing on the page sits below it.
      final backTop = tester.getTopLeft(back).dy;
      for (final e in find.byType(Text).evaluate()) {
        final text = e.widget as Text;
        if (text.data == kBackToTheQuest) continue;
        expect(tester.getTopLeft(find.byWidget(text)).dy, lessThan(backTop),
            reason: '"${text.data}" sits below "Back to the quest"');
      }

      await tapKey(tester, 'ia-back-to-quest');
      await tester.pumpAndSettle();
      expect(find.byType(SelfAssessmentWidget), findsNothing);
      final tree = tester.widget<GoalTreeWidget>(find.byType(GoalTreeWidget));
      expect(tree.goalId, 'coffee');
    });

    testWidgets(
        'in the app, "Back to the quest" pops the pushed route and goes to the tree',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = (await tester.runAsync(readyStore))!;
      final goals = (await tester.runAsync(() => goalStore()))!;
      // The app pushes "I did it" as a pageless route over a GoRouter page, as
      // skill_detail_widget.dart and milestone_reminder.dart do. The tree route
      // nests under the home page, so the pushed route stays in the stack
      // unless popUntil removes it.
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-i-did-it'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SelfAssessmentWidget(
                      skillId: 'food',
                      goals: goals,
                      store: store,
                      clock: FixedClock(now)),
                ),
              ),
              child: const Text('open'),
            ),
          ),
          routes: [
            GoRoute(
              path: 'quietRoomGoalTree',
              builder: (_, state) => Text(
                  'tree:${state.uri.queryParameters['goal']}',
                  key: const ValueKey('tree-stub')),
            ),
          ],
        ),
      ]);
      addTearDown(router.dispose);
      // The literal path is the oracle: the widget must build it to match.
      expect(GoalTreeWidget.routePath, '/quietRoomGoalTree');
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-i-did-it')));
      await tester.pumpAndSettle();
      await settle(tester);

      await answerQuestions(tester);
      await answerHelpAndEnglish(tester);
      await tapKey(tester, 'ia-feeling-Easy');
      await tapKey(tester, 'ia-submit');
      await tapKey(tester, 'ia-back-to-quest');
      await tester.pumpAndSettle();

      expect(find.text('tree:coffee'), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.toString(),
          '/quietRoomGoalTree?goal=coffee');
      expect(
          find.byType(SelfAssessmentWidget, skipOffstage: false), findsNothing);
      expect(find.byType(GoalTreeWidget), findsNothing);
    });
  });
}
