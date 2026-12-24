// The Welcome back card (Task 20, D9, PIN-9; plan 2026-11-30, Task 6, End state 5). A store
// seeded and answered on day0, then launched after a break: Today's Daily practice card shows
// Welcome back (plan 2026-12-19-navigation-and-journeys, Task 3, PIN-3; the old Japanese home
// that showed it is deleted) with the days away, the items in today's practice, New paused for
// today, the items now Shaky with the regain rule, and one loud Start. The Welcome back plan
// keeps its rule (2 or more missed days, New paused) and has no warm-up wording. The card
// resets no item, Start opens the session, and Not now shows the Tonight card.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart'
    show EmptyGoalSource;

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));
const scheduler = FsrsScheduler();

const int day0 = 300;

/// Four days later: three local days missed, so return mode.
const int back = day0 + 4;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

Attempt answerOn(ItemDef item, int day, Grade grade) {
  final p = item.scoredProbes.first;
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
    wasDue: true,
    source: Source.review,
    sessionId: 'review-$day',
  );
}

/// The item made Shaky in [awayStore].
final ItemDef shakyItem = catalog.items.firstWhere(
    (i) => i.kind == ItemKind.particle && i.scoredProbes.isNotEmpty);

/// A store seeded on [day0], with a finished session that day and one item now Shaky.
Future<JpStoreMemory> awayStore() async {
  final store = JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  final first = await onLaunch(at(day0), store, catalog);
  for (final e in first.plan!.entries.take(6)) {
    final item = catalog.byId(e.itemId)!;
    await store.recordAnswer(answerOn(item, day0, Grade.clear),
        item: item, scheduler: scheduler);
  }
  await store.putDay(first.record!.copyWith(position: 6, completed: true));
  // A Shaky badge here comes only from a cached old-rule state; the screen only reads it.
  await store.putMastery(
      MasteryState(itemId: shakyItem.id, status: MasteryStatus.shaky));
  return store;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Pumps the signed-in Today at [day]. A test that moves the day under the warm screen passes
/// its own [clock] and sets it later.
Future<void> pumpHub(WidgetTester tester, JpStore store, int day,
    {FixedClock? clock}) async {
  await pumpStudyScreen(
      tester,
      QuietRoomTodayWidget(
          store: store,
          catalog: catalog,
          clock: clock ?? FixedClock(at(day)),
          goals: const EmptyGoalSource()));
  await settle(tester);
}

/// The app comes to the front again, as the OS reports it, and Today reacts.
Future<void> resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);
  // The passed Welcome back day outlives Today, so each test starts with none.
  tearDown(resetWelcomePassedDay);

  testWidgets(
      'after two or more missed days Today opens on Welcome back with the days '
      'away, the practice size, New paused and the Shaky badges, and no warm-up',
      (tester) async {
    final store = await awayStore();
    await pumpHub(tester, store, back);

    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(plan.returnMode, isTrue);
    expect(plan.newSkip, NewSkip.daysMissed);
    expect(plan.section(PlanSection.newItems), isEmpty);
    expect(plan.entries, isNotEmpty);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('You were away 3 days.'), findsOneWidget);
    expect(
        find.text(welcomeBackLessonLine(plan.entries.length)), findsOneWidget);
    expect(welcomeBackLessonLine(plan.entries.length),
        "Today's practice has ${plan.entries.length} items.");
    expect(find.text(kWelcomeBackNewPaused), findsOneWidget);
    expect(find.text(kWelcomeBackNothingReset), findsOneWidget);
    // The old return plan's wording is gone: no warm-up, no backlog, no minutes.
    expect(find.textContaining('warm-up'), findsNothing);
    expect(find.textContaining('backlog'), findsNothing);
    expect(find.textContaining('minutes'), findsNothing);
    expect(find.text('Now Shaky'), findsOneWidget);
    expect(find.text(shakyItem.title), findsOneWidget);
    expect(find.text(regainRuleLine()), findsOneWidget);
    // The old regain rule (clears on days some days apart) is gone: the line names the checks.
    expect(
        regainRuleLine(), contains('$kChecksToMaster right surprise checks'));
    expect(regainRuleLine(), isNot(contains('days apart')));
    expect(find.text('Start'), findsOneWidget);
    // The Tonight card waits behind it.
    expect(find.byKey(const ValueKey('today-card')), findsNothing);
  });

  testWidgets('Welcome back resets no item (PIN-9)', (tester) async {
    final store = await awayStore();
    final attempts = (await store.attempts()).length;
    final srs = {
      for (final e in (await store.allSrs()).entries) e.key: e.value.toJson()
    };
    final mastery = {
      for (final e in (await store.allMastery()).entries) e.key: e.value.status
    };

    await pumpHub(tester, store, back);
    expect(find.text('Welcome back'), findsOneWidget);

    expect((await store.attempts()).length, attempts);
    expect({
      for (final e in (await store.allSrs()).entries) e.key: e.value.toJson()
    }, srs);
    expect({
      for (final e in (await store.allMastery()).entries) e.key: e.value.status
    }, mastery);
  });

  testWidgets('Start opens the Review session on the return plan',
      (tester) async {
    final store = await awayStore();
    await pumpHub(tester, store, back);

    await tester.tap(find.text('Start'));
    await settle(tester);

    expect(find.byType(SessionWidget), findsOneWidget);
    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(find.text(sectionPosition(plan, 0)), findsOneWidget);
  });

  testWidgets('Not now shows the Tonight card', (tester) async {
    final store = await awayStore();
    await pumpHub(tester, store, back);

    await tester.tap(find.text('Not now'));
    await settle(tester);

    expect(find.text('Welcome back'), findsNothing);
    expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(find.text(todaySectionsLine(plan)), findsOneWidget);
    // The hero line names its parts in lower case ("12 cards: 5 practice, ..."): no new
    // part while New is paused.
    expect(todaySectionsLine(plan), isNot(contains(' new')));
    expect(todaySectionsLine(plan), isNot(contains('New')));
  });

  testWidgets(
      'a warm Today left on the end card and resumed after the break opens on '
      'Welcome back (End state 6)', (tester) async {
    final store = await awayStore();
    final clock = FixedClock(at(day0));
    await pumpHub(tester, store, day0, clock: clock);
    expect(find.text(kDoneCloseApp), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);

    clock.set(at(back));
    await resume(tester);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('You were away 3 days.'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-card')), findsNothing);
    expect(DayPlan.decode((await store.day(back))!.plan).returnMode, isTrue);
    // Start is the session on the return plan, as from a cold launch.
    await tester.tap(find.text('Start'));
    await settle(tester);
    expect(find.byType(SessionWidget), findsOneWidget);
  });

  testWidgets(
      'Not now holds for the rest of the day, and a later day asks again',
      (tester) async {
    final store = await awayStore();
    final clock = FixedClock(at(back));
    await pumpHub(tester, store, back, clock: clock);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(find.byKey(const ValueKey('today-card')), findsOneWidget);

    // The same day: the Tonight card stays, so a glance at another app never re-asks.
    await resume(tester);
    expect(find.text('Welcome back'), findsNothing);
    expect(find.byKey(const ValueKey('today-card')), findsOneWidget);

    // The next day, still no session: the return plan and its screen come back.
    clock.set(at(back + 1));
    await resume(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('You were away 4 days.'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-card')), findsNothing);
  });

  testWidgets('one missed day is no return: Today opens on the Tonight card',
      (tester) async {
    final store = await awayStore();
    await pumpHub(tester, store, day0 + 2);

    expect(find.text('Welcome back'), findsNothing);
    expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
  });

  test('the summary reads the return plan and the record, and writes nothing',
      () async {
    final store = await awayStore();
    final launch = await onLaunch(at(back), store, catalog);
    expect(launch.decision, LaunchDecision.welcomeBack);
    final log = await store.exportLog();

    final s = await welcomeBackSummary(launch, store, catalog);
    expect(s.daysAway, 3);
    expect(s.items, launch.plan!.entries.length);
    expect(s.newPaused, isTrue);
    expect(s.shaky, [shakyItem.title]);

    final after = await store.exportLog();
    expect(after.attempts.length, log.attempts.length);
    expect(after.seeds.length, log.seeds.length);
  });

  test(
      'a Shaky grammar point is named in plain English, and a particle by its own '
      'title (plan 2026-11-30, Task 13)', () async {
    final store = await awayStore();
    await store.putMastery(
        const MasteryState(itemId: 'mari.L26.1', status: MasteryStatus.shaky));
    final launch = await onLaunch(at(back), store, catalog);

    final s = await welcomeBackSummary(launch, store, catalog);
    expect(s.shaky, hasLength(2));
    expect(s.shaky, contains('plain form (ふつう)＋んです（explanation）'));
    expect(s.shaky.where((t) => t.contains('ふつうForm')), isEmpty,
        reason: 'the raw term is never a badge');
    expect(s.shaky, contains(shakyItem.title));
  });
}
