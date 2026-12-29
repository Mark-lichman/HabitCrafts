// Tests for the session end moments and "Practice them now" (design update plan 2026-12-06,
// Task 11, board MTMoments).
//
// The end card leads with the goal line ("I can talk about food · 3 of 5 · 2 to go"), then
// "Words +N today", the waiting count and the day's Mastered items. A core skill that crosses a
// level today shows one level-up line. On the skill detail, "Practice them now" opens the item
// page's practice session (PracticeSessionWidget) over the skill's Learning items only.
//
// The goals are made up. The items come from the test course fixture.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/core_skills.dart'
    show kListeningLevels, kConversationLevels;
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart'
    show DrillAnswer;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/goals/skill_detail_widget.dart';

import 'jp_screen_harness.dart' show ReportCapture, holdHttpRequests;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

/// Words on a word sheet that have a hear card, so they count for Words and Listening.
final List<ItemDef> words = catalog
    .ofKind(ItemKind.word)
    .where((w) => w.lesson != null && w.formats.contains(AttemptFormat.hear))
    .take(6)
    .toList();
ItemDef get pattern => catalog.ofKind(ItemKind.grammar).first;

const int today = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

class FakeGoals extends GoalSource {
  const FakeGoals(this.snapshot);
  final GoalSnapshot snapshot;
  @override
  Future<GoalSnapshot> load() async => snapshot;
}

class FailingGoals extends GoalSource {
  const FailingGoals();
  @override
  Future<GoalSnapshot> load() async => throw StateError('no goals');
}

/// A goal read that returns only when the test completes [done], like a slow network.
class SlowGoals extends GoalSource {
  SlowGoals();
  final done = Completer<GoalSnapshot>();
  @override
  Future<GoalSnapshot> load() => done.future;
}

const bigGoal = BigGoal(
  id: 'trip',
  why: 'Why.',
  endState: 'Eat out in Osaka.',
  startDay: 1,
  dueDay: 400,
  checkInWeekday: DateTime.sunday,
  ifThen: IfThen(cue: 'it is Sunday', action: 'check in'),
);

/// A real can-do is a full sentence that ends in a period.
SmallGoal foodSkill(List<String> items, {int? doneDay, String id = 'food'}) =>
    SmallGoal(
      id: id,
      bigGoalId: 'trip',
      canDo: 'I can talk about food.',
      itemIds: items,
      startDay: 10,
      endDay: 350,
      milestoneDay: 340,
      keyPhrase: 'たべものがすきです',
      successQuestions: const ['One?', 'Two?', 'Three?'],
      doneDay: doneDay,
    );

MasteryState mastered(ItemDef i, int on) => MasteryState(
    itemId: i.id,
    status: MasteryStatus.mastered,
    leftLearningOn: on - 20,
    masteredOn: on,
    checks: kChecksToMaster);

MasteryState waiting(ItemDef i) => MasteryState(
    itemId: i.id,
    status: MasteryStatus.waiting,
    leftLearningOn: today - 3,
    checks: 1);

MasteryState learning(ItemDef i) =>
    MasteryState(itemId: i.id, status: MasteryStatus.learning);

/// w0 Mastered today, w1 Mastered long ago, w2 waiting, w3 and w4 in Learning, the pattern
/// Mastered today.
Map<String, MasteryState> states() => {
      words[0].id: mastered(words[0], today),
      words[1].id: mastered(words[1], 100),
      words[2].id: waiting(words[2]),
      words[3].id: learning(words[3]),
      words[4].id: learning(words[4]),
      pattern.id: mastered(pattern, today),
    };

GoalSnapshot goals() => GoalSnapshot(bigGoals: const [
      bigGoal
    ], smallGoals: [
      foodSkill([for (final w in words.take(5)) w.id])
    ]);

Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  return Column(children: [
    Text('probe ${r.item.id}'),
    TextButton(
      onPressed: () => r.onAnswer(DrillAnswer(
          itemId: r.item.id,
          probeId: probe.id,
          template: probe.template,
          production: probe.production,
          selfGraded: probe.selfGraded,
          grade: Grade.clear)),
      child: const Text('answer clear'),
    ),
  ]);
}

void main() {
  setUpAll(holdHttpRequests);

  group('the moments of a session end', () {
    test('the goal line names the main goal skill, its count and what is to go',
        () {
      final m = sessionMomentsOf(
          day: today, catalog: catalog, mastery: states(), goals: goals());
      // w0, w1 and w2 have left Learning; w3 and w4 have not.
      expect(m.goalLine, 'I can talk about food · 3 of 5 · 2 to go');
    });

    test('a skill with every item past Learning reads ready', () {
      final m = sessionMomentsOf(
          day: today,
          catalog: catalog,
          mastery: states(),
          goals: GoalSnapshot(bigGoals: const [
            bigGoal
          ], smallGoals: [
            foodSkill([for (final w in words.take(3)) w.id])
          ]));
      expect(m.goalLine, 'I can talk about food · 3 of 3 · ready');
    });

    test(
        'the goal line takes the first open skill in gate order, not by end day',
        () {
      SmallGoal skill(String id, String canDo, List<String> items, int endDay,
              {List<String> gate = const [], int? doneDay}) =>
          SmallGoal(
            id: id,
            bigGoalId: 'trip',
            canDo: canDo,
            itemIds: items,
            gate: gate,
            startDay: 10,
            endDay: endDay,
            milestoneDay: endDay - 10,
            keyPhrase: 'たべものがすきです',
            successQuestions: const ['One?', 'Two?', 'Three?'],
            doneDay: doneDay,
          );
      // "way" ends first, and its gate "greet" ends last. Gate order puts "way" after
      // "greet", so "drink" comes before both. By end day "way" comes first.
      GoalSnapshot snapshot({int? drinkDone}) => GoalSnapshot(bigGoals: const [
            bigGoal
          ], smallGoals: [
            skill('way', 'I can ask the way.',
                [for (final w in words.take(3)) w.id], 100,
                gate: const ['greet']),
            skill('drink', 'I can order a drink.', [words[3].id, words[4].id],
                200,
                doneDay: drinkDone),
            skill('greet', 'I can greet a guest.', [words[5].id], 300,
                doneDay: today - 1),
          ]);
      String? line(GoalSnapshot g) => sessionMomentsOf(
              day: today, catalog: catalog, mastery: states(), goals: g)
          .goalLine;

      // "way" and "drink" are both open: "way" is ready, "drink" is growing.
      expect(line(snapshot()), 'I can order a drink · 0 of 2 · 2 to go');
      // With "drink" done, the open skill left is "way".
      expect(line(snapshot(drinkDone: today - 1)),
          'I can ask the way · 3 of 3 · ready');
    });

    test('no main goal, or every skill done, shows no goal line', () {
      expect(
          sessionMomentsOf(day: today, catalog: catalog, mastery: states())
              .goalLine,
          isNull);
      final done = GoalSnapshot(bigGoals: const [
        bigGoal
      ], smallGoals: [
        foodSkill([words[0].id], doneDay: today - 1)
      ]);
      expect(
          sessionMomentsOf(
                  day: today, catalog: catalog, mastery: states(), goals: done)
              .goalLine,
          isNull);
    });

    test('Words +N today counts the words first Mastered today, and no pattern',
        () {
      final m = sessionMomentsOf(
          day: today, catalog: catalog, mastery: states(), goals: goals());
      expect(m.wordsToday, 1);
      expect(wordsTodayLine(m.wordsToday), 'Words +1 today');
    });

    test(
        'Words +N today counts by the Big tree Words rule: an own-sheet word '
        'adds, a kanji, a pattern and a word on no sheet do not', () {
      // Each item is written out by hand, so the expected counts do not come from the rule
      // under test (countsToWords, core_skills.dart).
      ItemDef made(String id, ItemKind kind,
              {String? sheetId, bool kanji = false}) =>
          ItemDef(
            id: id,
            kind: kind,
            title: id,
            prereqLevel: 1,
            sheetId: sheetId,
            kanji: kanji,
            probes: [
              ProbeDef(id: 'typed', template: 'typed', text: id, answer: id)
            ],
          );
      final ownWord = made('own-word', ItemKind.word, sheetId: 'own1');
      final ownKanji =
          made('own-kanji', ItemKind.word, sheetId: 'own1', kanji: true);
      final ownPattern = made('own-pattern', ItemKind.grammar, sheetId: 'own1');
      final looseWord = made('loose-word', ItemKind.word);
      final all = catalog.withItems([ownWord, ownKanji, ownPattern, looseWord]);
      int wordsOf(Map<ItemDef, int> masteredDays) => sessionMomentsOf(
              day: today,
              catalog: all,
              mastery: {
                for (final e in masteredDays.entries)
                  e.key.id: mastered(e.key, e.value)
              },
              goals: goals())
          .wordsToday;

      expect(wordsOf({ownWord: today}), 1,
          reason: 'an own-sheet word that is no kanji is a Words point');
      expect(wordsOf({ownKanji: today}), 0,
          reason: 'an own-sheet kanji counts toward Kanji, not Words');
      expect(wordsOf({ownPattern: today}), 0,
          reason: 'an own-sheet pattern counts toward Grammar');
      expect(wordsOf({looseWord: today}), 0,
          reason: 'a word with no sheet and no lesson is on no Words bar');
      expect(wordsOf({ownWord: today - 1}), 0,
          reason: 'an own-sheet word Mastered before today is not of today');
      // The course word and the own-sheet word add up; the other items add nothing.
      expect(
          wordsOf({
            words[0]: today,
            ownWord: today,
            ownKanji: today,
            ownPattern: today,
            looseWord: today,
          }),
          2);
    });

    test('the waiting count is every item that waits for a surprise check', () {
      final s = states()
        // Mastered, then a missed check: it waits again.
        ..[words[5].id] = MasteryState(
            itemId: words[5].id,
            status: MasteryStatus.mastered,
            leftLearningOn: 10,
            masteredOn: 50,
            checks: 0);
      final m = sessionMomentsOf(day: today, catalog: catalog, mastery: s);
      expect(m.waiting, 2);
      expect(waitingLine(2), '2 waiting for a surprise check');
      expect(waitingLine(1), '1 waiting for a surprise check');
    });

    test('Listening that crosses a level today shows one level-up line', () {
      // The first Mastered word with a hear card is Listening level 1.
      final first = {words[0].id: mastered(words[0], today)};
      final m = sessionMomentsOf(day: today, catalog: catalog, mastery: first);
      expect(
          m.levelUp, 'Level up: Listening 1 / 10: ${kListeningLevels[0].name}');

      // Mastered on an earlier day: no level crossed today.
      final before = {words[0].id: mastered(words[0], today - 1)};
      expect(
          sessionMomentsOf(day: today, catalog: catalog, mastery: before)
              .levelUp,
          isNull);
    });

    test('two skills that cross a level today still show one line', () {
      final first = {words[0].id: mastered(words[0], today)};
      final g = GoalSnapshot(bigGoals: const [
        bigGoal
      ], smallGoals: [
        foodSkill([words[0].id], doneDay: today)
      ]);
      final m = sessionMomentsOf(
          day: today, catalog: catalog, mastery: first, goals: g);
      // Listening and Conversation both reach level 1 today; Listening comes first.
      expect(m.levelUp, startsWith('Level up: Listening'));

      // With Listening reached before today, Conversation shows its own line.
      final earlier = {words[0].id: mastered(words[0], today - 5)};
      final c = sessionMomentsOf(
          day: today, catalog: catalog, mastery: earlier, goals: g);
      expect(c.levelUp,
          'Level up: Conversation 1 / 10: ${kConversationLevels[0].name}');
    });
  });

  group('the end card', () {
    Future<JpStoreMemory> pumpEnd(WidgetTester tester, GoalSource source,
        Map<String, MasteryState> s) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = JpStoreMemory();
      await tester.runAsync(() async {
        for (final m in s.values) {
          await store.putMastery(m);
        }
      });
      final plan = DayPlan(
        day: today,
        builtAtUtc: at(today).toUtc(),
        entries: [
          QueueEntry(
              itemId: words[3].id,
              kind: words[3].kind,
              section: PlanSection.practice,
              costSeconds: 10,
              wasDue: true,
              lesson: words[3].lesson),
        ],
        daysMissed: 0,
        targetSeconds: kTargetSeconds,
        ceilingSeconds: kCeilingSeconds,
        newSkip: NewSkip.none,
        stretchOffer: false,
        stretchEntries: const [],
        catchUpOffer: false,
        catchUpEntries: const [],
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SessionWidget(
            plan: plan,
            store: store,
            clock: FixedClock(at(today)),
            catalog: catalog,
            probeBuilder: fakeProbe,
            goals: source,
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
      await tester.tap(find.text('answer clear'));
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
      await tester.tap(find.text('Next'));
      for (var i = 0; i < 8; i++) {
        await tester.pump();
      }
      return store;
    }

    double top(Finder f) => f.evaluate().isEmpty
        ? double.nan
        : (f.evaluate().first.renderObject as RenderBox)
            .localToGlobal(Offset.zero)
            .dy;

    testWidgets(
        'leads with the goal line, then Words, the waiting count, the Mastered '
        'items and one level-up line', (tester) async {
      // w1 waits instead of being Mastered long ago, so w0 is the first Mastered word with a
      // hear card: Listening crosses level 1 today.
      final s = states()..[words[1].id] = waiting(words[1]);
      await pumpEnd(tester, FakeGoals(goals()), s);

      expect(find.text('Done for today'), findsOneWidget);
      final goal = find.text('I can talk about food · 3 of 5 · 2 to go');
      final title = find.text('Done for today');
      final wordsLine = find.text('Words +1 today');
      final wait = find.text('2 waiting for a surprise check');
      final masteredHead = find.text('Mastered today');
      final w0 = find.text(itemHeading(words[0]));
      final level = find.textContaining('Level up: ');
      for (final f in [goal, wordsLine, wait, masteredHead, w0]) {
        expect(f, findsOneWidget);
      }
      expect(level, findsOneWidget, reason: 'one level-up line, never two');
      expect(top(goal), lessThan(top(title)), reason: 'the card leads with it');
      expect(top(title), lessThan(top(wordsLine)));
      expect(top(wordsLine), lessThan(top(wait)));
      expect(top(wait), lessThan(top(masteredHead)));
      expect(top(masteredHead), lessThan(top(w0)));
      // No date anywhere on the end card.
      expect(find.textContaining('review'), findsNothing);
    });

    testWidgets(
        'a goal load that fails still ends the session, with no goal line',
        (tester) async {
      final capture = ReportCapture();
      await pumpEnd(tester, const FailingGoals(), states());
      final reports = capture.stop();
      expect(
          reports.where((r) => '${r.context}'
              .contains('while loading the goals of the session end')),
          hasLength(1),
          reason: 'the failed goal load is reported once');
      expect(find.text('Done for today'), findsOneWidget);
      expect(find.textContaining(' to go'), findsNothing);
      expect(find.text('Words +1 today'), findsOneWidget);
    });

    testWidgets(
        'a slow goal load shows the end card at once and the moments when it returns',
        (tester) async {
      final slow = SlowGoals();
      await pumpEnd(tester, slow, states());
      expect(find.text('Done for today'), findsOneWidget,
          reason: 'the card does not wait on the goal read');
      expect(find.textContaining(' to go'), findsNothing);
      expect(find.text('Words +1 today'), findsNothing,
          reason: 'no moments until the goal read returns');
      slow.done.complete(goals());
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      expect(find.text('I can talk about food · 3 of 5 · 2 to go'),
          findsOneWidget);
      expect(find.text('Words +1 today'), findsOneWidget);
    });

    testWidgets(
        'a goal load that returns after the session closes changes nothing',
        (tester) async {
      final slow = SlowGoals();
      await pumpEnd(tester, slow, states());
      await tester.pumpWidget(const SizedBox());
      slow.done.complete(goals());
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      expect(tester.takeException(), isNull,
          reason: 'no setState after the session is gone');
    });

    testWidgets('a quiet day shows no Words line and no level-up line',
        (tester) async {
      await pumpEnd(tester, const FakeGoals(GoalSnapshot.empty),
          {words[3].id: learning(words[3])});
      expect(find.text('Done for today'), findsOneWidget);
      expect(find.textContaining('Words +'), findsNothing);
      expect(find.textContaining('Level up'), findsNothing);
      expect(find.textContaining('waiting for a surprise check'), findsNothing);
    });
  });

  group('Practice them now', () {
    Future<JpStoreMemory> pumpDetail(
        WidgetTester tester, Map<String, MasteryState> s) async {
      tester.view.physicalSize = const Size(1000, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = JpStoreMemory();
      await tester.runAsync(() async {
        for (final m in s.values) {
          await store.putMastery(m);
        }
      });
      await tester.pumpWidget(MaterialApp(
        home: SkillDetailWidget(
          skillId: 'food',
          goals: FakeGoals(GoalSnapshot(bigGoals: const [
            bigGoal
          ], smallGoals: [
            foodSkill([for (final w in words.take(5)) w.id, pattern.id])
          ])),
          store: store,
          catalog: catalog,
          clock: FixedClock(at(today)),
          probeBuilder: fakeProbe,
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();
      return store;
    }

    testWidgets("opens a practice session of the skill's Learning items only",
        (tester) async {
      final s = states()..[pattern.id] = learning(pattern);
      final store = await pumpDetail(tester, s);

      final button = find.byKey(const ValueKey('skill-practice-now'));
      expect(button, findsOneWidget);
      expect(find.text(kPracticeThemNow), findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();

      final practice = find.byType(PracticeSessionWidget);
      expect(practice, findsOneWidget);
      expect([
        for (final i in tester.widget<PracticeSessionWidget>(practice).items)
          i.id
      ], [
        words[3].id,
        words[4].id,
        pattern.id
      ]);

      // It asks the first Learning item and writes its answer to the same store.
      expect(find.text('probe ${words[3].id}'), findsOneWidget);
      await tester.tap(find.text('answer clear'));
      await tester.pumpAndSettle();
      expect([for (final a in await store.attempts()) a.itemId], [words[3].id]);
    });

    testWidgets('a skill with no item in Learning shows no Practice them now',
        (tester) async {
      await pumpDetail(tester, {
        for (final w in words.take(5)) w.id: mastered(w, 100),
        pattern.id: mastered(pattern, 100),
      });
      expect(find.byKey(const ValueKey('skill-practice-now')), findsNothing);
    });
  });
}
