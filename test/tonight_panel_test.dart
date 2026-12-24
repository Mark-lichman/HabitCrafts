// The Tonight card's lines and the panel's launch on the signed-in Today. These cases came
// from the old Japanese home's test, which plan 2026-12-19-navigation-and-journeys, Task 3
// deleted with the home. The behavior they pin is kept: the hero and resume lines and what
// the practice moved are tonight_card.dart's, and Today's TonightPanel now resolves the launch
// that the home resolved, again on a warm app that meets a new local day (End state 6), with
// the lessons every onLaunch caller passes (#453).
//
// The home's own lines (the mastered count, the kept rate, the study nights, the core skills
// panel, the tabs and Sign in to sync) went with it.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart'
    show QuietRoomReviewPage;
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// A store whose first-launch seed ran on [day0]. [into] is the store to seed, else a new one.
Future<JpStoreMemory> seededStore({JpStoreMemory? into}) async {
  final store = into ?? JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  return store;
}

/// A store whose [day0] session is finished. [into] is the store to build it in.
Future<JpStoreMemory> doneStore({JpStoreMemory? into}) async {
  final store = await seededStore(into: into);
  final launch = await onLaunch(at(day0), store, catalog);
  await store.putDay(launch.record!.copyWith(position: 5, completed: true));
  return store;
}

/// A memory store that counts its day-record reads: every launch resolution reads today's
/// record first, so the count tells whether the panel resolved the launch again.
class DayReadsStore extends JpStoreMemory {
  int dayReads = 0;

  @override
  Future<DayRecord?> day(int day) {
    dayReads++;
    return super.day(day);
  }
}

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Sends one lifecycle event to the app, as the OS would, and lets Today react.
Future<void> lifecycle(WidgetTester tester, AppLifecycleState state) async {
  tester.binding.handleAppLifecycleStateChanged(state);
  await settle(tester);
}

/// The signed-in Today on [store], with no goals. A test that moves the day under the warm
/// screen passes its own [clock] and sets it later.
Widget today(JpStore store, {Clock? clock}) => QuietRoomTodayWidget(
      store: store,
      catalog: catalog,
      clock: clock ?? FixedClock(at(day0)),
      goals: const EmptyGoalSource(),
    );

Future<void> pumpToday(WidgetTester tester, JpStore store,
    {Clock? clock}) async {
  await pumpStudyScreen(tester, today(store, clock: clock));
  await settle(tester);
}

/// A queue entry of [section], for a hand-built plan. [teach] opens it with a teach card.
Map<String, dynamic> entryJson(String id, PlanSection section,
        {bool teach = false}) =>
    {
      'itemId': id,
      'kind': ItemKind.word.name,
      'part': section.name,
      'costSeconds': 15,
      'wasDue': true,
      'teach': teach,
    };

/// The cards the parts of a hero line name: a new part counts its "(N cards)" when it has
/// one, else its items; practice and surprise checks count as they read. A line with one part
/// names the count once (#323): that part is the whole count.
int cardParts(String line) {
  final parts = line.substring(line.indexOf(': ') + 2).split(', ');
  if (parts.length == 1) {
    return int.parse(RegExp(r'^(\d+)').firstMatch(line)!.group(1)!);
  }
  var sum = 0;
  for (final p in parts) {
    final cards = RegExp(r'\((\d+) cards?\)').firstMatch(p);
    sum += int.parse(
        cards?.group(1) ?? RegExp(r'^(\d+)').firstMatch(p)!.group(1)!);
  }
  return sum;
}

/// A plan with no entries, for the hero line's format.
DayPlan emptyPlan() => DayPlan(
      day: day0,
      builtAtUtc: at(day0).toUtc(),
      entries: const [],
      daysMissed: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      newSkip: NewSkip.values.first,
      stretchOffer: true,
      catchUpOffer: false,
    );

/// One active big goal with one small goal over [itemIds], started before [day0].
GoalSnapshot goalOver(List<String> itemIds, {String canDo = 'I can greet.'}) =>
    GoalSnapshot(bigGoals: const [
      BigGoal(
        id: 'b',
        why: 'To talk.',
        endState: 'A chat.',
        startDay: day0 - 30,
        dueDay: day0 + 100,
        checkInWeekday: DateTime.sunday,
        ifThen: IfThen(cue: 'I am tired', action: 'do the lesson'),
      ),
    ], smallGoals: [
      SmallGoal(
        id: 's',
        bigGoalId: 'b',
        canDo: canDo,
        itemIds: itemIds,
        startDay: day0 - 30,
        endDay: day0 + 30,
        milestoneDay: day0 + 28,
        keyPhrase: 'こんにちは',
        successQuestions: const ['One?', 'Two?', 'Three?'],
      ),
    ]);

/// A word with one self-graded pick card, so one right pick ends Learning (plan 2026-11-30,
/// Task 3).
class _Word implements ItemDefLike {
  const _Word(this.id);
  @override
  final String id;
  @override
  ItemKind get kind => ItemKind.word;
  @override
  int get templateCount => 1;
  @override
  bool get hasProductionProbe => false;
  @override
  int get probeCount => 1;
  @override
  Set<ProbeMode> get modes => const {};
  @override
  Set<AttemptFormat> get formats => const {AttemptFormat.pick};
}

void main() {
  setUpAll(holdHttpRequests);

  group('the hero and resume lines', () {
    DayPlan planOf(List<Map<String, dynamic>> entries) =>
        DayPlan.fromJson({...emptyPlan().toJson(), 'entries': entries});

    test(
        'the hero line is one card count, then new (with its teach cards), practice '
        'and surprise checks, and the parts add up', () {
      var n = 0;
      List<Map<String, dynamic>> many(int count, PlanSection s,
              {bool teach = false}) =>
          [
            for (var i = 0; i < count; i++)
              entryJson('x${n++}', s, teach: teach)
          ];

      final plan = planOf([
        ...many(2, PlanSection.newItems, teach: true),
        ...many(5, PlanSection.practice),
        ...many(3, PlanSection.keep),
      ]);
      expect(todaySectionsLine(plan),
          '12 cards: 2 new (4 cards), 5 practice, 3 surprise checks');
      // A stored stretch from before the daily practice adds no part: the count is the plan's.
      final stretched = DayPlan.fromJson({
        ...emptyPlan().toJson(),
        'entries': many(2, PlanSection.practice),
        'stretchEntries': many(4, PlanSection.newItems),
      });
      expect(stretched.stretchOffer, isTrue);
      expect(stretched.stretchEntries, hasLength(4));
      expect(todaySectionsLine(stretched), '2 cards: all practice');

      // New on a sheet opens with no teach card: its cards are its items.
      expect(
          todaySectionsLine(planOf([
            ...many(1, PlanSection.newItems, teach: true),
            ...many(1, PlanSection.newItems),
            ...many(1, PlanSection.keep),
          ])),
          '4 cards: 2 new (3 cards), 1 surprise check');
      expect(
          todaySectionsLine(planOf([
            ...many(2, PlanSection.newItems),
            ...many(6, PlanSection.practice),
          ])),
          '8 cards: 2 new, 6 practice');
      expect(
          todaySectionsLine(planOf(many(1, PlanSection.newItems, teach: true))),
          '2 cards: 1 new item to learn');
      expect(todaySectionsLine(emptyPlan()), '');

      for (final line in [
        todaySectionsLine(plan),
        '4 cards: 2 new (3 cards), 1 surprise check',
      ]) {
        final total = int.parse(RegExp(r'^(\d+)').firstMatch(line)!.group(1)!);
        expect(cardParts(line), total, reason: line);
      }
    });

    test('the resume line counts the cards before the position', () {
      final teachFirst = planOf([
        entryJson('a', PlanSection.newItems, teach: true),
        entryJson('b', PlanSection.newItems),
        entryJson('c', PlanSection.practice),
      ]);
      expect(answeredLine(teachFirst, 0), '0 of 4 answered');
      expect(answeredLine(teachFirst, 1), '2 of 4 answered');
      expect(answeredLine(teachFirst, 3), '4 of 4 answered');
      final teachLast = planOf([
        entryJson('a', PlanSection.newItems),
        entryJson('b', PlanSection.newItems, teach: true),
        entryJson('c', PlanSection.practice),
      ]);
      expect(answeredLine(teachLast, 1), '1 of 4 answered');
      expect(answeredLine(teachLast, 2), '3 of 4 answered');
      // A position past the end reads every card, never more.
      expect(answeredLine(teachLast, 9), '4 of 4 answered');
      expect(answeredLine(emptyPlan(), 0), '0 of 0 answered');
    });
  });

  group('lessonMovedOf (what the practice moved on the goal)', () {
    Attempt pick(int day, String id, {Grade grade = Grade.clear}) => Attempt(
          itemId: id,
          probeId: 'p',
          template: 'card',
          production: false,
          selfGraded: true,
          atUtc: at(day).toUtc(),
          localDay: day,
          grade: grade,
          rating: fsrsRatingFor(grade),
          hintLevel: 0,
          wasDue: true,
          source: Source.review,
          sessionId: 'test',
        );
    // Pick-only words: one right pick ends Learning, and right checks on days 2, 7 and 19
    // master it (plan 2026-11-30, Task 3).
    ItemDefLike? lookup(String id) => id == 'unknown' ? null : _Word(id);

    test('counts the items that left Learning today, and only today', () {
      final log = [pick(0, 'a'), pick(0, 'b'), pick(1, 'c')];
      final m = lessonMovedOf(log, lookup, 0);
      expect(m.leftLearning, 2);
      expect(m.checksPassed, 0);
      expect(m.mastered, 0);
      expect(m.onGoal, isFalse);
      expect(lessonMovedOf(log, lookup, 1).leftLearning, 1);
      expect(movedLine(m), 'Today: 2 left Learning');
      // Rows in reverse order fold the same (canonical replay order).
      expect(lessonMovedOf(log.reversed.toList(), lookup, 0).leftLearning, 2);
    });

    test('counts the checks passed today, and an item Mastered today', () {
      final log = [
        for (final d in [0, 2, 7, 19]) pick(d, 'a'),
        for (final d in [0, 2]) pick(d, 'b'),
        pick(19, 'unknown'),
      ];
      final day2 = lessonMovedOf(log, lookup, 2);
      expect(day2.checksPassed, 2);
      expect(day2.leftLearning, 0);
      expect(movedLine(day2), 'Today: 2 checks passed');

      final day19 = lessonMovedOf(log, lookup, 19);
      expect(day19.checksPassed, 1, reason: "a's third check");
      expect(day19.mastered, 1);
      expect(movedLine(day19), 'Today: 1 check passed · 1 Mastered');
    });

    test(
        'a missed check is no move, and an item back in Learning is not counted',
        () {
      final log = [pick(0, 'a'), pick(3, 'a', grade: Grade.wrong)];
      final m = lessonMovedOf(log, lookup, 3);
      expect(m.leftLearning, 0);
      expect(m.checksPassed, 0);
      expect(movedLine(m), 'Nothing left Learning today.');
    });

    test(
        'with a goal, only its items count, and a small goal that became ready today '
        'is named', () {
      final goals = goalOver(['a', 'b'], canDo: 'I can order food.');
      final log = [pick(day0 - 1, 'a'), pick(day0, 'b'), pick(day0, 'c')];
      final m = lessonMovedOf(log, lookup, day0, goals: goals);
      expect(m.onGoal, isTrue);
      expect(m.leftLearning, 1, reason: 'b only: c is on no goal');
      expect(m.ready, ['I can order food.']);
      expect(movedLine(m), 'On your goal: 1 left Learning');
      expect(readyLine(m.ready.single), 'Ready: I can order food.');

      // Ready yesterday already: not news today.
      final next = lessonMovedOf(
          [...log, pick(day0 + 1, 'c')], lookup, day0 + 1,
          goals: goals);
      expect(next.ready, isEmpty);
      expect(movedLine(next), 'On your goal: nothing left Learning today.');

      // A goal that is not ready names nothing.
      final partial =
          lessonMovedOf([pick(day0, 'a')], lookup, day0, goals: goals);
      expect(partial.ready, isEmpty);
      expect(partial.leftLearning, 1);
    });
  });

  group('every onLaunch caller passes the lessons (#453)', () {
    /// A seed with no studied lesson and no stored day plan.
    Future<JpStoreMemory> noLessonStore() async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      expect(await store.day(day0), isNull);
      return store;
    }

    Future<void> expectNoNew(JpStore store) async {
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(plan.section(PlanSection.newItems), isEmpty);
    }

    testWidgets('Today stores a plan with no New', (tester) async {
      final store = await noLessonStore();
      await pumpToday(tester, store);
      await expectNoNew(store);
    });

    testWidgets('the review page stores a plan with no New', (tester) async {
      final store = await noLessonStore();
      await pumpStudyScreen(
          tester,
          QuietRoomReviewPage(
              store: store, catalog: catalog, clock: FixedClock(at(day0))));
      await settle(tester);
      await expectNoNew(store);
    });

    testWidgets('Welcome back with no launch stores a plan with no New',
        (tester) async {
      final store = await noLessonStore();
      await pumpStudyScreen(
          tester,
          Scaffold(
            body: ListView(children: [
              WelcomeBackWidget(
                  store: store, catalog: catalog, clock: FixedClock(at(day0))),
            ]),
          ));
      await settle(tester);
      await expectNoNew(store);
    });
  });

  // Today is the app's home and stays warm overnight, so the launch resolved at start is
  // stale by morning. The store is the oracle: today's record exists only once the launch
  // ran again for the new day.
  group('a warm Today on a new day (End state 6)', () {
    testWidgets(
        'a resume on the next day replaces the end card with the new plan and Start; '
        'inactive, hidden and paused on that day change nothing',
        (tester) async {
      final store = await doneStore();
      final clock = FixedClock(at(day0));
      await pumpToday(tester, store, clock: clock);
      expect(find.text(kDoneCloseApp), findsOneWidget);

      clock.set(at(day0 + 1));
      // The states on the way to the background and back, in the order the framework
      // allows them. Only resumed is the app in front again.
      await lifecycle(tester, AppLifecycleState.inactive);
      await lifecycle(tester, AppLifecycleState.hidden);
      await lifecycle(tester, AppLifecycleState.paused);
      await lifecycle(tester, AppLifecycleState.hidden);
      await lifecycle(tester, AppLifecycleState.inactive);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(await store.day(day0 + 1), isNull);

      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0 + 1))!.plan);
      expect(plan.returnMode, isFalse);
      expect(find.text(todaySectionsLine(plan)), findsOneWidget);
      // Yesterday stays finished: a relaunch rewrites no earlier day (PIN-9).
      expect((await store.day(day0))!.completed, isTrue);
    });

    testWidgets('a resume on the same day leaves the launch alone',
        (tester) async {
      final store = DayReadsStore();
      await doneStore(into: store);
      await pumpToday(tester, store);
      final reads = store.dayReads;
      expect(reads, greaterThan(0), reason: 'the first launch read the record');

      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(store.dayReads, reads, reason: 'no second launch resolution');
    });

    testWidgets(
        'a resume behind the session waits: the new day resolves when the session '
        'returns, after its answers', (tester) async {
      final store = await seededStore();
      final clock = FixedClock(at(day0));
      await pumpToday(tester, store, clock: clock);
      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(find.byType(SessionWidget), findsOneWidget);

      clock.set(at(day0 + 1));
      await lifecycle(tester, AppLifecycleState.resumed);
      expect(find.byType(SessionWidget), findsOneWidget);
      expect(await store.day(day0 + 1), isNull,
          reason: 'tomorrow is not built under a session still under way');

      Navigator.of(tester.element(find.byType(SessionWidget))).pop();
      await settle(tester);
      expect(find.byType(SessionWidget), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(await store.day(day0 + 1), isNotNull);
    });

    testWidgets(
        'a study screen that returns on a new day brings the new plan with it',
        (tester) async {
      final store = await doneStore();
      // A Discuss mark puts the practice card's Discuss link on Today (Task 9, PIN-13).
      await store.setDiscuss(catalog.ofKind(ItemKind.word).first.id,
          atUtc: at(day0 - 1).toUtc());
      final clock = FixedClock(at(day0));
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => today(store, clock: clock)),
        // The practice card's Discuss link opens the list on top of Today.
        GoRoute(
          name: DiscussListWidget.routeName,
          path: DiscussListWidget.routePath,
          builder: (_, __) => const Text('the Discuss list'),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      expect(find.text(kDoneCloseApp), findsOneWidget);

      await tester.tap(find.text(discussCountLabel(1)));
      await tester.pumpAndSettle();
      expect(find.text('the Discuss list'), findsOneWidget);

      clock.set(at(day0 + 1));
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.text('the Discuss list'), findsNothing);
      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(await store.day(day0 + 1), isNotNull);
    });
  });
}
