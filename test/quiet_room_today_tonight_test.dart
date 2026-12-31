// Tests for the Tonight card on the signed-in Today screen (plan 2026-11-30, Task 25). Signed
// in, nav.dart serves QuietRoomTodayWidget at `/` and `/homePage`, and the old Japanese home is
// deleted (plan 2026-12-19-navigation-and-journeys, Task 3), so the Daily practice card on Today
// carries the Tonight card: one card count and its parts, Start or Resume, "Done. Close the
// app." with what the practice moved, and the Extra practice card. Today has no quiet links
// (plan 2026-12-19-navigation-and-journeys, Task 9): while the Discuss list holds N marks the
// practice card shows "Discuss with Mari (N)", and the list's return makes the card read the
// record again. At 0 the practice card shows no Discuss link, and Today's tools row
// (test/today_practice_tools_test.dart) still links the list. Today builds the shared widget
// (tonight_card.dart). Under the practice card Today shows one lesson card (plan
// 2026-12-16-lessons-and-learning-tree, Task 13, End state 9): the oldest unfinished lesson
// and Choose another. test/lesson_launch_test.dart covers its tap. Under it sits the Little tree
// card with the stage counts (plan 2026-12-16-sheet-upload-and-extraction, Task 14, board
// LTHome; test/home_board_test.dart covers it).
//
// Today reads no habits (plan 2026-12-06 design update, Task 1, PIN-2). Each test hands the
// screen a memory store, the test course, a fixed clock and a goal source of its own.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart'
    show DiscussListWidget, kDiscussWithMari;
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/review_page.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/course_source.dart'
    show CourseUnavailable;
import 'package:habit_craft/quiet_room/goals/goal_model.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart';
import 'package:habit_craft/quiet_room/lessons/daily_choosing.dart'
    show readLessonStanding;
import 'package:habit_craft/quiet_room/lessons/lesson_builder.dart'
    show courseLessonSheets;
import 'package:habit_craft/quiet_room/lessons/lesson_model.dart' show Lesson;
import 'package:habit_craft/quiet_room/tree/learning_tree.dart' show ItemStage;

import 'caught_capture.dart';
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

/// A memory store whose day-record read always fails, so no launch can resolve.
class _DayReadFailsStore extends JpStoreMemory {
  @override
  Future<DayRecord?> day(int day) =>
      Future.error(StateError('jp store: database is locked'));
}

/// A goal source that hands back one fixed snapshot.
class _FixedGoals extends GoalSource {
  const _FixedGoals(this.snapshot);

  final GoalSnapshot snapshot;

  @override
  Future<GoalSnapshot> load() async => snapshot;
}

/// One active big goal with one small goal over [itemIds], started before [day0].
GoalSnapshot goalOver(List<String> itemIds, {required String canDo}) =>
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

Attempt answer(ItemDef item, int day, Grade grade,
    {ProbeDef? probe, Source source = Source.review}) {
  final p = probe ?? item.scoredProbes.first;
  return Attempt(
    itemId: item.id,
    probeId: p.id,
    template: p.template,
    production: p.production,
    selfGraded: p.selfGraded,
    atUtc: at(day).toUtc(),
    localDay: day,
    grade: grade,
    rating: fsrsRatingFor(grade),
    hintLevel: 0,
    wasDue: true,
    source: source,
    sessionId: 'test',
  );
}

Future<void> record(JpStore store, Attempt a) => store.recordAnswer(a,
    item: catalog.byId(a.itemId), scheduler: const FsrsScheduler());

/// A right lesson answer on day0 on the first scored item of the course's first lesson that
/// holds two or more. It adds that lesson, so daily practice may take its other items as New
/// (daily_choosing.dart; plan 2026-12-16, Task 20). With nothing studied and no lesson taken,
/// New waits. Returns the item ids of the lesson.
Future<Set<String>> takeFirstLesson(JpStore store) async {
  final sheets = await courseLessonSheets();
  List<ItemDef> scored(Iterable<String> ids) => [
        for (final id in ids)
          if (catalog.byId(id)?.scoredProbes.isNotEmpty ?? false)
            catalog.byId(id)!
      ];
  final lesson = [
    for (final s in sheets)
      for (final l in s.lessons)
        if (scored(l.items.map((i) => i.id)).length >= 2) l
  ].first;
  final item = scored(lesson.items.map((i) => i.id)).first;
  await record(store, answer(item, day0, Grade.clear, source: Source.lesson));
  return {for (final i in lesson.items) i.id};
}

/// A right lesson answer on day0 on a scored item of the second unfinished lesson in sheet
/// order, read before the answer. The item is one the first unfinished lesson does not hold,
/// so the answer adds the second lesson alone. Plain sheet order would still name the first
/// lesson, and the added-day order names the second. Returns (first, second).
Future<(Lesson, Lesson)> takeSecondLesson(JpStore store) async {
  final sheets = await courseLessonSheets();
  final before = (await readLessonStanding(store, sheets)).unfinished;
  final first = before[0];
  final second = before[1];
  final firstIds = {for (final i in first.items) i.id};
  final item = [
    for (final i in second.items)
      if (!firstIds.contains(i.id) &&
          (catalog.byId(i.id)?.scoredProbes.isNotEmpty ?? false))
        catalog.byId(i.id)!
  ].first;
  await record(store, answer(item, day0, Grade.clear, source: Source.lesson));
  return (first, second);
}

/// Lets the store's futures and the course loads finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// A goal source whose load never answers, as offline Firestore may not.
class _PendingGoals extends GoalSource {
  _PendingGoals();

  final _never = Completer<GoalSnapshot>();

  @override
  Future<GoalSnapshot> load() => _never.future;
}

/// Pumps Today on [store] at [day0] under a router whose Discuss list route shows a stub, and
/// returns the router so a test can pop the list.
Future<GoRouter> pumpTodayWithDiscussList(WidgetTester tester, JpStore store,
    {GoalSource goals = const SharedGoalSource(), int day = day0}) async {
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: FixedClock(at(day)),
        goals: goals,
      ),
    ),
    GoRoute(
        name: DiscussListWidget.routeName,
        path: DiscussListWidget.routePath,
        builder: (_, __) => const Text('opened the Discuss list')),
  ]);
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
  await settle(tester);
  return router;
}

/// Pumps the signed-in Today on [store] at [day0], with no goals unless [goals] says.
Future<void> pumpToday(WidgetTester tester, JpStore store,
    {GoalSource goals = const EmptyGoalSource()}) async {
  await pumpStudyScreen(
      tester,
      QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: FixedClock(at(day0)),
        goals: goals,
      ));
  await settle(tester);
}

final Finder lessonCard = find.byKey(const ValueKey('today-card'));
final Finder extraCard = find.byKey(const ValueKey('extra-card'));
final Finder homeLessonCard = find.byKey(const ValueKey('home-lesson-card'));
final Finder treeCard = find.byKey(const ValueKey('home-tree-card'));

/// The texts of the Tonight card (the practice card, the Extra practice card when it shows,
/// then the home lesson card and the Little tree card), without the heading each screen gives
/// the practice card.
List<String?> tonightTexts(WidgetTester tester) {
  const headings = {
    kTonightLabel,
    DailyPracticeCard.label,
    DailyPracticeCard.title,
  };
  return [
    for (final card in [lessonCard, extraCard, homeLessonCard, treeCard])
      for (final t in tester.widgetList<Text>(
          find.descendant(of: card, matching: find.byType(Text))))
        if (!headings.contains(t.data)) t.data,
  ];
}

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

void main() {
  setUpAll(holdHttpRequests);

  group('the Daily practice card on a signed-in Today', () {
    testWidgets(
        'builds the shared Tonight card: one card count, then its parts, and Start; '
        'no minutes', (tester) async {
      final store = await seededStore();
      await pumpToday(tester, store);

      final daily = find.byType(DailyPracticeCard);
      expect(find.descendant(of: daily, matching: find.byType(TonightCard)),
          findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final line = todaySectionsLine(plan);
      expect(find.descendant(of: lessonCard, matching: find.text(line)),
          findsOneWidget);
      final total = RegExp(r'^(\d+) cards?: ').firstMatch(line);
      expect(total, isNotNull, reason: line);
      expect(int.parse(total!.group(1)!), cardsOf(plan.entries));
      expect(cardParts(line), cardsOf(plan.entries), reason: line);
      expect(find.descendant(of: lessonCard, matching: find.text('Start')),
          findsOneWidget);
      expect(find.text('Resume'), findsNothing);
      expect(extraCard, findsNothing);
      expect(find.text(kDoneCloseApp), findsNothing);
      // The home lesson card prints "N min" (homeLessonMinutesLine), so the guard is scoped
      // to the practice card and matches the bare "min" form as well as "minute(s)".
      final minutes = RegExp(r'\bmin(ute)?s?\b');
      expect(
          find.descendant(
              of: lessonCard, matching: find.textContaining(minutes)),
          findsNothing,
          reason: 'the practice card shows no minutes');
      // The pattern is live: it finds the bare "N min" the home lesson card prints.
      expect(
          find.descendant(
              of: homeLessonCard, matching: find.textContaining(minutes)),
          findsWidgets);
    });

    testWidgets(
        'the practice card reads "N to water" and "M to plant" over its card count (PIN-8)',
        (tester) async {
      final store = await seededStore();
      await pumpToday(tester, store);

      final plan = DayPlan.decode((await store.day(day0))!.plan);
      final water = plan.section(PlanSection.practice).length +
          plan.section(PlanSection.keep).length;
      final plant =
          {for (final e in plan.section(PlanSection.newItems)) e.itemId}.length;
      final row = find.byKey(kTodayWaterRowKey);
      expect(find.descendant(of: lessonCard, matching: row), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('$water to water')),
          findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('$plant to plant')),
          findsOneWidget);
      // The row sits over the card count line.
      expect(tester.getTopLeft(row).dy,
          lessThan(tester.getTopLeft(find.text(todaySectionsLine(plan))).dy));
    });

    testWidgets('a finished day shows no water and plant row', (tester) async {
      final store = await doneStore();
      await pumpToday(tester, store);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(find.byKey(kTodayWaterRowKey), findsNothing);
    });

    testWidgets(
        'a session already under way shows Resume and the cards answered',
        (tester) async {
      final store = await seededStore();
      final launch = await onLaunch(at(day0), store, catalog);
      await store.putDay(launch.record!.copyWith(position: 3));
      await pumpToday(tester, store);

      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.text(answeredLine(launch.plan!, 3)), findsOneWidget);
    });

    testWidgets(
        'a finished day shows "Done. Close the app.", what the practice moved, and the '
        'Extra practice card; no Start', (tester) async {
      await pumpToday(tester, await doneStore());

      expect(
          find.descendant(of: lessonCard, matching: find.text(kDoneCloseApp)),
          findsOneWidget);
      expect(
          find.descendant(
              of: lessonCard,
              matching: find.byKey(const ValueKey('home-moved'))),
          findsOneWidget);
      expect(find.text(movedLine(const LessonMoved())), findsOneWidget);
      expect(extraCard, findsOneWidget);
      expect(
          find.descendant(of: extraCard, matching: find.text(kExtraPractice)),
          findsOneWidget);
      expect(
          find.descendant(
              of: extraCard, matching: find.text(kExtraPracticeStart)),
          findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.text('Resume'), findsNothing);
      expect(find.text(kDoneForToday), findsNothing);
    });

    testWidgets(
        'Extra practice opens a session on an extra plan, and the day keeps its '
        'finished daily practice', (tester) async {
      final store = await doneStore();
      final before = (await store.day(day0))!;
      await pumpToday(tester, store);

      await tester.ensureVisible(find.text(kExtraPracticeStart));
      await tester.tap(find.text(kExtraPracticeStart));
      await settle(tester);

      final session = find.byType(SessionWidget);
      expect(session, findsOneWidget);
      final plan = tester.widget<SessionWidget>(session).plan;
      expect(plan.extra, isTrue);
      expect(plan.entries, isNotEmpty);
      expect(plan.section(PlanSection.keep), isEmpty,
          reason: 'extra practice has no surprise checks');
      final after = (await store.day(day0))!;
      expect(after.plan, before.plan,
          reason: "the daily practice's plan stays");
      expect(after.completed, isTrue);
      expect(after.position, before.position);

      Navigator.of(tester.element(session)).pop();
      await settle(tester);
      expect(find.text(kDoneCloseApp), findsOneWidget);
      expect(extraCard, findsOneWidget);
    });

    testWidgets(
        'after a reset with nothing studied and one lesson taken, Extra practice '
        "opens that lesson's items, each taught (#322, #453)", (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      final lesson = await takeFirstLesson(store);
      final launch = await onLaunch(at(day0), store, catalog);
      await store.putDay(launch.record!.copyWith(completed: true));
      await pumpToday(tester, store);

      await tester.ensureVisible(find.text(kExtraPracticeStart));
      await tester.tap(find.text(kExtraPracticeStart));
      await settle(tester);
      final session = find.byType(SessionWidget);
      expect(session, findsOneWidget);
      final plan = tester.widget<SessionWidget>(session).plan;
      expect(plan.extra, isTrue);
      final fresh = plan.section(PlanSection.newItems);
      expect(fresh, isNotEmpty);
      expect(fresh.every((e) => e.teach), isTrue);
      // Extra practice takes New by the daily rule: only from the lesson taken.
      expect(fresh.every((e) => lesson.contains(e.itemId)), isTrue,
          reason: '$fresh');
    });

    testWidgets(
        'after a reset with nothing studied and no lesson taken, Today offers '
        'no New and is never done (#453)', (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      await pumpToday(tester, store);

      expect(find.text(kDoneCloseApp), findsNothing);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(plan.section(PlanSection.newItems), isEmpty);
      expect((await store.day(day0))!.completed, isFalse);
    });

    testWidgets(
        "Extra practice with today's new items used and every format earned says "
        'why and opens no session (#322)', (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      // The day's cap of new items, each answered right in every format it has.
      final words = [
        for (final w in catalog.ofKind(ItemKind.word))
          if (w.scoredProbes.isNotEmpty) w
      ].take(kNewPerDay);
      for (final w in words) {
        for (final f in w.formats) {
          final probe = w.scoredProbes.firstWhere((p) => p.format == f);
          await record(store, answer(w, day0, Grade.clear, probe: probe));
        }
      }
      final launch = await onLaunch(at(day0), store, catalog);
      expect(launch.plan!.entries, isNotEmpty);
      await store.putDay(launch.record!.copyWith(completed: true));
      await pumpToday(tester, store);

      await tester.ensureVisible(find.text(kExtraPracticeStart));
      await tester.tap(find.text(kExtraPracticeStart));
      await settle(tester);
      expect(find.byType(SessionWidget), findsNothing);
      expect(
          find.descendant(
              of: extraCard, matching: find.text(kExtraPracticeCapSpent)),
          findsOneWidget);
    });

    testWidgets(
        'after a reset with nothing studied and one lesson taken, Today offers '
        "that lesson's items, not the done screen (#322, #453)",
        (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      final lesson = await takeFirstLesson(store);
      await pumpToday(tester, store);

      expect(find.text(kDoneCloseApp), findsNothing);
      expect(extraCard, findsNothing);
      expect(find.descendant(of: lessonCard, matching: find.text('Start')),
          findsOneWidget);
      final plan = (await onLaunch(at(day0), store, catalog)).plan!;
      final fresh = plan.section(PlanSection.newItems);
      expect(fresh, isNotEmpty);
      expect(fresh.every((e) => e.teach), isTrue);
      expect(fresh.every((e) => lesson.contains(e.itemId)), isTrue,
          reason: '$fresh');
      expect(find.text(todaySectionsLine(plan)), findsOneWidget);
    });

    testWidgets(
        'a finished day whose stored plan held nothing is built again and is '
        'never done (#322)', (tester) async {
      // An older build stored an empty plan for a learner with nothing studied, and the
      // empty session marked it finished. The learner has since taken a lesson, so the
      // plan built again holds its items.
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      await takeFirstLesson(store);
      final empty = DayPlan(
          day: day0,
          builtAtUtc: at(day0).toUtc(),
          entries: const [],
          daysMissed: 0,
          targetSeconds: kTargetSeconds,
          ceilingSeconds: kCeilingSeconds,
          newSkip: NewSkip.none);
      await store
          .putDay(DayRecord(day: day0, plan: empty.encode(), completed: true));
      await pumpToday(tester, store);

      expect(find.text(kDoneCloseApp), findsNothing);
      expect(find.descendant(of: lessonCard, matching: find.text('Start')),
          findsOneWidget);
      expect((await store.day(day0))!.completed, isFalse);
    });

    testWidgets(
        'with a stored goal, the done card says what the practice moved on it',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      final other = catalog.ofKind(ItemKind.word)[1];
      for (final it in [item, other]) {
        for (final d in [day0 - 2, day0 - 1, day0]) {
          for (final p in it.scoredProbes) {
            await record(store, answer(it, d, Grade.clear, probe: p));
          }
        }
      }
      expect((await store.mastery(item.id))!.status, MasteryStatus.waiting);
      await doneStore(into: store);
      await pumpToday(tester, store,
          goals: _FixedGoals(goalOver([item.id], canDo: 'I can say hi.')));

      // The other word left Learning too, but it is on no goal.
      expect(find.text('On your goal: 1 left Learning'), findsOneWidget);
      // The MAIN QUEST card shows the same ready line, so look inside the daily practice card.
      expect(
          find.descendant(
              of: lessonCard, matching: find.text(readyLine('I can say hi.'))),
          findsOneWidget);
    });

    testWidgets("Start opens the Review session on today's plan",
        (tester) async {
      final store = await seededStore();
      await pumpToday(tester, store);

      await tester.tap(find.text('Start'));
      await settle(tester);

      expect(find.byType(QuietRoomReviewPage), findsOneWidget);
      expect(find.byType(SessionWidget), findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(find.text(sectionPosition(plan, 0)), findsOneWidget);
    });

    testWidgets(
        'on a first launch the card says the pace, and Start opens the '
        'seed confirmation', (tester) async {
      final store = JpStoreMemory();
      await pumpToday(tester, store);

      expect(
          find.descendant(
              of: lessonCard, matching: find.text(kTonightFirstLaunch)),
          findsOneWidget);
      expect(find.textContaining("Could not load today's plan"), findsNothing);
      expect(await store.seeds(), isEmpty, reason: 'the card writes no seed');

      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(find.text('Which lessons have you studied?'), findsOneWidget);
    });

    testWidgets('a launch that fails is reported and the card says so',
        (tester) async {
      final store = _DayReadFailsStore();
      await seededStore(into: store);
      final capture = CaughtCapture();
      await pumpToday(tester, store);
      final reports = capture.stop();

      expect(
          find.descendant(
              of: lessonCard,
              matching: find.textContaining("Could not load today's plan")),
          findsOneWidget);
      expect(reports, isNotEmpty);
      expect(capture.reasons.toSet(), {kLaunchFailureReason});
      expect(reports.first.fatal, isFalse);
    });

    testWidgets(
        'the card shows under the MAIN QUEST card, and Today reads no habits',
        (tester) async {
      final store = await seededStore();
      final item = catalog.ofKind(ItemKind.word).first;
      await pumpToday(tester, store,
          goals: _FixedGoals(goalOver([item.id], canDo: 'I can say hi.')));

      final quest = find.byKey(const ValueKey('quest-card'));
      expect(find.descendant(of: quest, matching: find.text('A chat.')),
          findsOneWidget);
      final plan = DayPlan.decode((await store.day(day0))!.plan);
      expect(find.text(todaySectionsLine(plan)), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(tester.getRect(quest).bottom,
          lessThan(tester.getRect(lessonCard).top));
      expect(find.byType(CircularProgressIndicator), findsNothing,
          reason: 'no habits to wait on');
    });

    // The Daily practice card reads the same goals as the MAIN QUEST card, so while they load
    // neither card has an answer yet, and Today still shows the Daily practice card's heading.
    testWidgets('while the goals load, the Daily practice card still shows',
        (tester) async {
      await pumpToday(tester, await seededStore(), goals: _PendingGoals());
      expect(find.byKey(const ValueKey('quest-card')), findsNothing);
      expect(find.text(DailyPracticeCard.title), findsOneWidget);
    });
  });

  // Today has no quiet links (plan 2026-12-19-navigation-and-journeys, Task 9, PIN-5). While
  // the Discuss with Mari list holds N marks, the practice card shows "Discuss with Mari (N)",
  // and at 0 nothing (D13, PIN-13): the list then opens from Today's tools row (#640).
  group('the practice card shows the Discuss count (PIN-13)', () {
    test('the label carries the count in brackets', () {
      expect(discussCountLabel(1), 'Discuss with Mari (1)');
      expect(discussCountLabel(3), '$kDiscussWithMari (3)');
    });

    for (final (name, build) in [
      ('a day under way', seededStore),
      ('a finished day', doneStore),
    ]) {
      // The tools row links the list at any count (#640), so the check is the practice card's.
      testWidgets('$name: no Discuss link on the practice card at 0 marks',
          (tester) async {
        await pumpToday(tester, await build());
        expect(lessonCard, findsOneWidget);
        expect(find.byKey(kTonightDiscussKey), findsNothing);
        expect(
            find.descendant(
                of: lessonCard,
                matching: find.textContaining(kDiscussWithMari)),
            findsNothing);
      });

      testWidgets('$name: "Discuss with Mari (2)" on the practice card',
          (tester) async {
        final store = await build();
        final words = catalog.ofKind(ItemKind.word).toList();
        await store.setDiscuss(words[0].id, atUtc: at(day0 - 1).toUtc());
        await store.setDiscuss(words[1].id, atUtc: at(day0).toUtc());
        await pumpToday(tester, store);
        expect(
            find.descendant(
                of: lessonCard, matching: find.byKey(kTonightDiscussKey)),
            findsOneWidget);
        expect(
            find.descendant(
                of: lessonCard, matching: find.text('Discuss with Mari (2)')),
            findsOneWidget);
        expect(
            find.descendant(
                of: lessonCard,
                matching: find.textContaining(kDiscussWithMari)),
            findsOneWidget,
            reason: 'one Discuss link on the practice card');
      });
    }

    testWidgets(
        'the link opens the Discuss list, and its return reads the card again',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      for (final d in [day0 - 2, day0 - 1]) {
        for (final p in item.scoredProbes) {
          await record(store, answer(item, d, Grade.clear, probe: p));
        }
      }
      await doneStore(into: store);
      await store.setDiscuss(item.id, atUtc: at(day0 - 1).toUtc());

      final router = await pumpTodayWithDiscussList(tester, store);
      const before = 'Nothing left Learning today.';
      expect(movedLine(const LessonMoved()), before);
      expect(find.text(before), findsOneWidget);

      final link = find.widgetWithText(TextButton, discussCountLabel(1));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text('opened the Discuss list'), findsOneWidget);

      // While the list is up, the item leaves Learning and its mark is cleared.
      for (final p in item.scoredProbes) {
        await record(store, answer(item, day0, Grade.clear, probe: p));
      }
      await store.clearDiscuss(item.id);
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);

      const after = 'Today: 1 left Learning';
      expect(movedLine(const LessonMoved(leftLearning: 1)), after);
      expect(find.text(after), findsOneWidget);
      expect(find.text(before), findsNothing);
      expect(find.byKey(kTonightDiscussKey), findsNothing,
          reason: 'the list holds no mark now');
    });

    // The list opens item pages whose Practice now writes answers, which the MAIN QUEST card
    // reads (store.allMastery), so the list's return reads that card again too.
    testWidgets('the Discuss list return reads the MAIN QUEST card again',
        (tester) async {
      final store = JpStoreMemory();
      final item = catalog.ofKind(ItemKind.word).first;
      for (final d in [day0 - 2, day0 - 1]) {
        for (final p in item.scoredProbes) {
          await record(store, answer(item, d, Grade.clear, probe: p));
        }
      }
      await doneStore(into: store);
      await store.setDiscuss(item.id, atUtc: at(day0 - 1).toUtc());

      final router = await pumpTodayWithDiscussList(tester, store,
          goals: _FixedGoals(goalOver([item.id], canDo: 'I can say hi.')));
      final quest = find.byKey(const ValueKey('quest-card'));
      final ready = find.descendant(
          of: quest, matching: find.text(readyLine('I can say hi.')));
      expect(quest, findsOneWidget);
      expect(ready, findsNothing, reason: 'the item is still Learning');

      final link = find.widgetWithText(TextButton, discussCountLabel(1));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text('opened the Discuss list'), findsOneWidget);

      // While the list is up, the item leaves Learning, so its skill is ready.
      for (final p in item.scoredProbes) {
        await record(store, answer(item, day0, Grade.clear, probe: p));
      }
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);

      expect(ready, findsOneWidget,
          reason: 'the MAIN QUEST card read the store again');
    });
  });

  // A Welcome back day shows the Welcome back card in place of the practice card, so the
  // Discuss link sits under it (operator ruling 2026-12-24): rank 10 stays 1 tap from Today.
  group('a Welcome back day keeps the Discuss link (PIN-13)', () {
    tearDown(resetWelcomePassedDay);

    // Four days after the finished day0 session: three missed days, so Welcome back.
    const back = day0 + 4;
    final welcomeCard = find.byKey(const ValueKey('welcome-back-card'));

    testWidgets(
        '"Discuss with Mari (2)" under the Welcome back card opens the list',
        (tester) async {
      final store = await doneStore();
      final words = catalog.ofKind(ItemKind.word).toList();
      await store.setDiscuss(words[0].id, atUtc: at(day0 - 1).toUtc());
      await store.setDiscuss(words[1].id, atUtc: at(day0).toUtc());

      await pumpTodayWithDiscussList(tester, store,
          goals: const EmptyGoalSource(), day: back);
      expect(welcomeCard, findsOneWidget);
      expect(lessonCard, findsNothing, reason: 'Welcome back stands in for it');
      final link = find.widgetWithText(TextButton, 'Discuss with Mari (2)');
      expect(link, findsOneWidget);
      expect(find.byKey(kTonightDiscussKey), findsOneWidget);

      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text('opened the Discuss list'), findsOneWidget,
          reason: 'one tap from Today opens the list');
    });

    testWidgets('no Discuss link under the Welcome back card at 0 marks',
        (tester) async {
      final store = await doneStore();
      await pumpTodayWithDiscussList(tester, store,
          goals: const EmptyGoalSource(), day: back);
      expect(welcomeCard, findsOneWidget);
      expect(find.byKey(kTonightDiscussKey), findsNothing);
      expect(
          find.descendant(
              of: welcomeCard, matching: find.textContaining(kDiscussWithMari)),
          findsNothing);
    });
  });

  group('Today builds the shared Tonight card', () {
    for (final (name, build) in [
      ('a day under way', seededStore),
      ('a finished day', doneStore),
    ]) {
      testWidgets('$name: one Tonight card with the practice and lesson cards',
          (tester) async {
        final store = await build();
        await pumpToday(tester, store);
        expect(find.byType(TonightCard), findsOneWidget);
        expect(tonightTexts(tester), isNotEmpty);
        expect(lessonCard, findsOneWidget);
        expect(homeLessonCard, findsOneWidget);
      });
    }
  });

  // Home pairs daily practice with one lesson (plan 2026-12-16-lessons-and-learning-tree,
  // Task 13, D11, PIN-11). The lesson card names the oldest unfinished lesson, its items,
  // minutes and source, with Choose another while another lesson is unfinished. The Little tree
  // card under it holds the stage counts (plan 2026-12-16-sheet-upload-and-extraction, Task 14).
  group('home shows daily practice and one lesson card (End state 9)', () {
    /// The home lesson the card should show for [store], read as the screens read it.
    Future<HomeLesson> expected(WidgetTester tester, JpStore store) async =>
        (await tester.runAsync(() async =>
            readHomeLesson(store, await courseLessonSheets(), catalog.byId)))!;

    for (final (name, pump) in [
      ('the signed-in Today', pumpToday),
    ]) {
      testWidgets(
          '$name: the practice card, then one lesson card with the oldest unfinished '
          'lesson and Choose another, then the stage counts', (tester) async {
        final store = await seededStore();
        final home = await expected(tester, store);
        final lesson = home.lesson!;
        await pump(tester, store);

        expect(lessonCard, findsOneWidget);
        expect(homeLessonCard, findsOneWidget);
        expect(tester.getRect(lessonCard).bottom,
            lessThan(tester.getRect(homeLessonCard).top),
            reason: 'the lesson card sits under the practice card');
        Finder inCard(Finder f) =>
            find.descendant(of: homeLessonCard, matching: f);
        expect(inCard(find.text(kHomeLessonLabel)), findsOneWidget);
        expect(inCard(find.text(home.titleOf(lesson))), findsOneWidget);
        expect(
            inCard(find.text(homeLessonMetaLine(lesson, home.sheetOf(lesson)))),
            findsOneWidget);
        expect(inCard(find.text('Start')), findsNothing,
            reason: 'the practice card holds the one loud Start');
        // The Little tree card, under the lesson card: one count per stage, the course's items
        // by stage (board LTHome, Task 14).
        expect(treeCard, findsOneWidget);
        expect(tester.getRect(homeLessonCard).bottom,
            lessThan(tester.getRect(treeCard).top));
        for (final s in ItemStage.values) {
          final row = find.descendant(
              of: treeCard,
              matching: find.byKey(ValueKey('home-stage ${s.name}')));
          expect(
              find.descendant(
                  of: row, matching: find.text('${home.garden[s]}')),
              findsOneWidget,
              reason: s.name);
        }
        expect(home.garden[ItemStage.seed], greaterThan(0));
        expect(home.others, isNotEmpty);
        expect(inCard(find.text(kChooseAnother)), findsOneWidget);
      });
    }

    testWidgets(
        'the suggestion is the oldest unfinished lesson: a lesson taken today comes '
        'before the lessons never added', (tester) async {
      final store = JpStoreMemory();
      await seedFromLessons(day0, store, catalog,
          nowUtc: at(day0).toUtc(),
          lessons: const SeedLessons(wordLessons: {}, grammarLessons: {}));
      // Read in the test's own zone, as takeSecondLesson reads the course: a course load
      // cached here never completes under runAsync.
      final (first, second) = await takeSecondLesson(store);
      final home = (await readHomeLesson(
          store, await courseLessonSheets(), catalog.byId))!;
      expect(home.lesson!.id, second.id,
          reason:
              'the lesson taken today comes before the first lesson in sheet order');
      expect(home.titleOf(first), isNot(home.titleOf(second)));
      await pumpToday(tester, store);

      Finder inCard(String text) =>
          find.descendant(of: homeLessonCard, matching: find.text(text));
      expect(inCard(home.titleOf(second)), findsOneWidget);
      expect(inCard(home.titleOf(first)), findsNothing);
    });

    testWidgets(
        'Choose another: with more lessons than fit the screen, the sheet title sits '
        'below the top inset (#674)', (tester) async {
      const inset = 48.0;
      await pumpToday(tester, await seededStore());
      // A phone with a status bar. pumpStudyScreen's tear-down resets the view.
      tester.view.physicalSize = kPhoneView;
      tester.view.padding = const FakeViewPadding(top: inset);
      tester.view.viewPadding = const FakeViewPadding(top: inset);
      await tester.pump();

      final choose = find.byKey(const ValueKey('home-lesson-choose'));
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();

      final list = find.byKey(const ValueKey('home-lesson-others'));
      final position = tester
          .state<ScrollableState>(
              find.descendant(of: list, matching: find.byType(Scrollable)))
          .position;
      expect(position.maxScrollExtent, greaterThan(0),
          reason: 'the list holds more lessons than fit the screen');
      expect(position.pixels, 0);
      expect(tester.getRect(find.text(kChooseALesson)).top,
          greaterThanOrEqualTo(inset));
    });

    testWidgets('lessons that did not load: the lesson card says so',
        (tester) async {
      await pumpStudyScreen(
          tester,
          TonightCard(
              launch: null,
              error: StateError('x'),
              homeLessonFailed: true,
              onOpenLesson: (_) {}));
      expect(
          find.descendant(
              of: homeLessonCard, matching: find.text(kHomeLessonNotLoaded)),
          findsOneWidget);
    });

    testWidgets('a course with no sheet: the card says to add one',
        (tester) async {
      await pumpStudyScreen(
          tester,
          TonightCard(
              launch: null,
              homeLesson: HomeLesson(
                  sheets: const [],
                  unfinished: const [],
                  garden: {for (final s in ItemStage.values) s: 0}),
              onOpenLesson: (_) {}));
      expect(
          find.descendant(
              of: homeLessonCard, matching: find.text(kHomeLessonNoSheet)),
          findsOneWidget);
      expect(find.text(kChooseAnother), findsNothing);
    });
  });
  group('a day with nothing to give is never done (#322)', () {
    DayPlan emptyPlan({NewSkip newSkip = NewSkip.none, bool extra = false}) =>
        DayPlan(
            day: day0,
            builtAtUtc: at(day0).toUtc(),
            entries: const [],
            daysMissed: 0,
            targetSeconds: kTargetSeconds,
            ceilingSeconds: kCeilingSeconds,
            newSkip: newSkip,
            extra: extra);

    Launch doneLaunch(DayPlan plan) => Launch(
        decision: LaunchDecision.done,
        day: day0,
        plan: plan,
        record: DayRecord(day: day0, plan: plan.encode(), completed: true));

    for (final courseEmpty in [false, true]) {
      testWidgets(
          'a finished empty plan shows '
          '${courseEmpty ? 'the empty-course line' : 'nothing due'}, not done, and '
          'no Extra practice card', (tester) async {
        await pumpStudyScreen(
            tester,
            TonightCard(
                launch: doneLaunch(emptyPlan()), courseEmpty: courseEmpty));
        expect(find.text(kDoneCloseApp), findsNothing);
        expect(extraCard, findsNothing);
        expect(find.text(courseEmpty ? kTonightCourseEmpty : kNothingDueToday),
            findsOneWidget);
      });
    }

    test('an empty extra practice says why it opened nothing', () {
      expect(extraPracticeEmptyLine(emptyPlan(newSkip: NewSkip.capReached)),
          kExtraPracticeCapSpent);
      expect(extraPracticeEmptyLine(emptyPlan(newSkip: NewSkip.daysMissed)),
          kExtraPracticeAfterBreak);
      expect(extraPracticeEmptyLine(emptyPlan()), kExtraPracticeEmpty);
      expect(extraPracticeEmptyLine(emptyPlan(), courseEmpty: true),
          kTonightCourseEmpty);
      expect(extraPracticeErrorLine(const CourseUnavailable('signed out')),
          kExtraPracticeCourseUnavailable);
      expect(
          extraPracticeErrorLine(StateError('locked')), kExtraPracticeFailed);
    });

    test('the test course is not empty', () {
      expect(courseIsEmpty(catalog), isFalse);
    });
  });
}
