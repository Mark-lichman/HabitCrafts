// Welcome back on Today (plan 2026-12-19-navigation-and-journeys, Task 3, D3, PIN-3, End
// state 3). The old Japanese home showed the Welcome back screen when `onLaunch` returned
// `LaunchDecision.welcomeBack`. The home is deleted, so the signed-in Today shows Welcome back
// on its Daily practice card, in place of the Tonight card, inside the app shell: the MAIN
// QUEST card above it and the nav bar under it stay. Start opens the session on the return
// plan, Not now shows the Tonight card for the rest of the day, and a learner with no break
// sees the Tonight card. The passed day belongs to the account that passed it, and a failed
// refresh shows its error line over the Welcome back card (operator rulings, 2026-12-23,
// Task 5). The return plan, its rule and the summary lines are
// test/welcome_back_test.dart's.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart'
    show DayRecord;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_rule.dart'
    show MasteryState;
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/relaunch.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart'
    show EmptyGoalSource;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart'
    show QuietRoomNavBar;

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));

const int day0 = 300;

/// Four days later: three local days missed, so a return after a break.
const int back = day0 + 4;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// A memory store whose mastery read fails only inside `welcomeBackSummary`: the panel's own
/// launch and Today's other reads still succeed, so only the card's summary load fails.
class _SummaryFailStore extends JpStoreMemory {
  @override
  Future<Map<String, MasteryState>> allMastery() {
    if (StackTrace.current.toString().contains('welcomeBackSummary')) {
      return Future.error(StateError('store read failed'));
    }
    return super.allMastery();
  }
}

/// A memory store whose day read fails once [fail] is set, so a refresh of the launch fails.
class _FailLaterStore extends JpStoreMemory {
  bool fail = false;

  @override
  Future<DayRecord?> day(int day) {
    if (fail) return Future.error(StateError('day read failed'));
    return super.day(day);
  }
}

/// A store seeded on [day0], with a finished daily practice that day. [store] defaults to a
/// plain memory store.
Future<JpStoreMemory> awayStore([JpStoreMemory? store]) async {
  store ??= JpStoreMemory();
  await seedFromLessons(day0, store, catalog, nowUtc: at(day0).toUtc());
  final first = await onLaunch(at(day0), store, catalog);
  for (final e in first.plan!.entries.take(6)) {
    final item = catalog.byId(e.itemId)!;
    final p = item.scoredProbes.first;
    await store.recordAnswer(
        Attempt(
          itemId: item.id,
          probeId: p.id,
          template: p.template,
          production: p.production,
          selfGraded: p.selfGraded,
          atUtc: at(day0).toUtc(),
          localDay: day0,
          grade: Grade.clear,
          rating: fsrsRatingFor(Grade.clear),
          wasDue: true,
          source: Source.review,
          sessionId: 'review-$day0',
        ),
        item: item,
        scheduler: const FsrsScheduler());
  }
  await store.putDay(first.record!.copyWith(position: 6, completed: true));
  return store;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

/// Pumps the signed-in Today on [store] with [clock].
Future<void> pumpToday(
    WidgetTester tester, JpStoreMemory store, FixedClock clock) async {
  await pumpStudyScreen(
      tester,
      QuietRoomTodayWidget(
        store: store,
        catalog: catalog,
        clock: clock,
        goals: const EmptyGoalSource(),
      ));
  await settle(tester);
}

/// Pumps the Daily practice panel alone on [store] with [clock], signed in as [uid].
Future<void> pumpPanel(
    WidgetTester tester, JpStoreMemory store, FixedClock clock, String uid,
    {GlobalKey<TonightPanelState>? key}) async {
  await pumpStudyScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: TonightPanel(
            key: key,
            store: store,
            catalog: catalog,
            clock: clock,
            goals: const EmptyGoalSource(),
            uid: () => uid,
          ),
        ),
      ));
  await settle(tester);
}

final Finder welcomeCard = find.byKey(const ValueKey('welcome-back-card'));
final Finder tonightCard = find.byKey(const ValueKey('today-card'));

void main() {
  setUpAll(holdHttpRequests);
  // The passed Welcome back day outlives Today, so each test starts with none.
  tearDown(resetWelcomePassedDay);

  testWidgets(
      'a returning learner sees Welcome back on Today, in place of the Tonight card, '
      'inside the app shell', (tester) async {
    final store = await awayStore();
    await pumpToday(tester, store, FixedClock(at(back)));

    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(plan.returnMode, isTrue);

    expect(find.byType(QuietRoomTodayWidget), findsOneWidget);
    expect(find.byType(TonightPanel), findsOneWidget);
    expect(welcomeCard, findsOneWidget);
    Finder inCard(Finder f) => find.descendant(of: welcomeCard, matching: f);
    expect(inCard(find.text(kWelcomeBack)), findsOneWidget);
    expect(inCard(find.text('You were away 3 days.')), findsOneWidget);
    expect(inCard(find.text(welcomeBackLessonLine(plan.entries.length))),
        findsOneWidget);
    expect(inCard(find.text(kWelcomeBackNewPaused)), findsOneWidget);
    expect(inCard(find.text('Start')), findsOneWidget);
    expect(inCard(find.text(kWelcomeBackNotNow)), findsOneWidget);
    expect(tonightCard, findsNothing,
        reason: 'Welcome back stands in for the Tonight card');
    // The app shell stays: the nav bar and the MAIN QUEST card above the card.
    expect(find.byType(QuietRoomNavBar), findsOneWidget);
    expect(find.byType(MainQuestCard), findsOneWidget);
    expect(tester.getRect(find.byType(MainQuestCard)).bottom,
        lessThan(tester.getRect(welcomeCard).top));
  });

  testWidgets('Start on the card opens the session on the return plan',
      (tester) async {
    final store = await awayStore();
    await pumpToday(tester, store, FixedClock(at(back)));

    await tester
        .tap(find.descendant(of: welcomeCard, matching: find.text('Start')));
    await settle(tester);

    expect(find.byType(SessionWidget), findsOneWidget);
    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(plan.returnMode, isTrue);
    expect(find.text(sectionPosition(plan, 0)), findsOneWidget);
  });

  testWidgets(
      'Not now shows the Tonight card on the return plan, and a later day asks again',
      (tester) async {
    final store = await awayStore();
    final clock = FixedClock(at(back));
    await pumpToday(tester, store, clock);

    await tester.tap(find.text(kWelcomeBackNotNow));
    await settle(tester);
    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);
    final plan = DayPlan.decode((await store.day(back))!.plan);
    expect(find.text(todaySectionsLine(plan)), findsOneWidget);

    // The same day: a resume keeps the Tonight card.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(welcomeCard, findsNothing);

    // The next day, still no session: Welcome back comes back.
    clock.set(at(back + 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(welcomeCard, findsOneWidget);
    expect(find.text('You were away 4 days.'), findsOneWidget);
    expect(tonightCard, findsNothing);
  });

  testWidgets(
      'Not now holds when a tab switch rebuilds Today on the same day, '
      'and a later day asks again', (tester) async {
    final store = await awayStore();
    final clock = FixedClock(at(back));
    await pumpToday(tester, store, clock);
    await tester.tap(find.text(kWelcomeBackNotNow));
    await settle(tester);
    expect(tonightCard, findsOneWidget);

    // A tab switch disposes Today and its panel (goToQuietRoomTab calls goNamed): a plain
    // page in between, then a fresh Today on the same store and day.
    await pumpStudyScreen(tester, const SizedBox.shrink());
    expect(find.byType(TonightPanel), findsNothing);
    await pumpToday(tester, store, clock);
    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);

    // A fresh Today on the next day asks again.
    clock.set(at(back + 1));
    await pumpStudyScreen(tester, const SizedBox.shrink());
    await pumpToday(tester, store, clock);
    expect(welcomeCard, findsOneWidget);
    expect(tonightCard, findsNothing);
  });

  testWidgets('Start holds when a tab switch rebuilds Today on the same day',
      (tester) async {
    final store = await awayStore();
    final clock = FixedClock(at(back));
    await pumpToday(tester, store, clock);
    await tester
        .tap(find.descendant(of: welcomeCard, matching: find.text('Start')));
    await settle(tester);
    expect(find.byType(SessionWidget), findsOneWidget);

    // The session is left with no answer, then a tab switch rebuilds Today.
    await pumpStudyScreen(tester, const SizedBox.shrink());
    await pumpToday(tester, store, clock);
    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);
  });

  testWidgets(
      'a failed summary load keeps Not now, and Not now shows the Tonight card',
      (tester) async {
    final failing = await awayStore(_SummaryFailStore());
    await pumpToday(tester, failing, FixedClock(at(back)));

    expect(welcomeCard, findsOneWidget);
    Finder inCard(Finder f) => find.descendant(of: welcomeCard, matching: f);
    expect(inCard(find.textContaining('Could not load the return plan:')),
        findsOneWidget);
    expect(inCard(find.text('Start')), findsNothing);
    expect(inCard(find.text(kWelcomeBackNotNow)), findsOneWidget);
    expect(tonightCard, findsNothing);

    await tester.tap(inCard(find.text(kWelcomeBackNotNow)));
    await settle(tester);
    expect(welcomeCard, findsNothing);
    expect(find.byKey(const ValueKey('today-card')), findsOneWidget);
  });

  testWidgets(
      'a failed summary load with no Not now callback shows only the error',
      (tester) async {
    final failing = await awayStore(_SummaryFailStore());
    final launch = await onLaunch(at(back), failing, catalog);
    expect(launch.decision, LaunchDecision.welcomeBack);
    await pumpStudyScreen(
        tester,
        WelcomeBackWidget(
            launch: launch,
            store: failing,
            catalog: catalog,
            clock: FixedClock(at(back))));
    await settle(tester);

    expect(
        find.textContaining('Could not load the return plan:'), findsOneWidget);
    expect(find.text(kWelcomeBackNotNow), findsNothing);
  });

  // Operator ruling (2026-12-23): the passed day belongs to the account that passed it.
  testWidgets(
      'Not now by one account does not skip Welcome back for another account '
      'on the same day', (tester) async {
    final clock = FixedClock(at(back));
    final storeA = await awayStore();
    await pumpPanel(tester, storeA, clock, 'account-a');
    expect(welcomeCard, findsOneWidget);
    await tester.tap(find.text(kWelcomeBackNotNow));
    await settle(tester);
    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);

    // Account B signs in on the same local day, after its own break.
    await pumpStudyScreen(tester, const SizedBox.shrink());
    final storeB = await awayStore();
    await pumpPanel(tester, storeB, clock, 'account-b');
    expect(welcomeCard, findsOneWidget,
        reason: "account A's Not now is not account B's");
    expect(tonightCard, findsNothing);

    // Account A again on the same day: its own Not now still holds.
    await pumpStudyScreen(tester, const SizedBox.shrink());
    await pumpPanel(tester, storeA, clock, 'account-a');
    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);
  });

  // Operator ruling (2026-12-23): a failed refresh shows its error over the Welcome back card.
  testWidgets(
      'a refresh that fails after a Welcome back launch shows the error line, '
      'not the Welcome back card', (tester) async {
    final store = await awayStore(_FailLaterStore()) as _FailLaterStore;
    final key = GlobalKey<TonightPanelState>();
    await pumpPanel(tester, store, FixedClock(at(back)), 'account-a', key: key);
    expect(welcomeCard, findsOneWidget);

    store.fail = true;
    // The refresh awaits the lessons this test's zone cached, so it runs in the test's zone.
    final refreshed = key.currentState!.refresh();
    await settle(tester);
    await tester.runAsync(() => refreshed);
    await tester.pump();

    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);
    expect(
        find.descendant(
            of: tonightCard,
            matching: find.textContaining("Could not load today's plan:")),
        findsOneWidget);
  });

  testWidgets('one missed day is no return: Today shows the Tonight card',
      (tester) async {
    final store = await awayStore();
    await pumpToday(tester, store, FixedClock(at(day0 + 2)));

    expect(welcomeCard, findsNothing);
    expect(tonightCard, findsOneWidget);
  });
}
