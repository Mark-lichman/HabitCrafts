// Widget tests for Discuss with Mari (plan 2026-11-06, Task 4, End state 3, PIN-6).
//
// The toggle on a Review session card, on a practice card and on the item page sets the item's
// Discuss mark and a second tap clears it; a mark writes no attempt and leaves the schedule, the
// mastery state and the day's position as they were; a card answered after a mark is graded as
// if it had none. The list is reached from Today's practice card under the router, whose
// "Discuss with Mari (N)" counts the marks and shows only above 0 (plan
// 2026-12-19-navigation-and-journeys, Task 9, PIN-13). Each row opens its item page, and
// "Discussed" clears the row. A mark carried
// through export and import shows in the list on the importing store.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/quiet_room_auth/quiet_room_login_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/attempt.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/drill_recorder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/fsrs.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/seed.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/study_export.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show discussCountLabel, kTonightDiscussKey;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/flutter_flow/nav/nav.dart';
import 'package:habit_craft/quiet_room/goals/goal_source.dart'
    show EmptyGoalSource;

import 'jp_screen_harness.dart';

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(
    _read('test/fixtures/course/jp_grammar.json'),
    _read('test/fixtures/course/jp_lessons.json'));
final words = catalog.ofKind(ItemKind.word);

const int today = 300;

/// 10:00 local on [day].
DateTime at(int day) => dayStart(day).add(const Duration(hours: 6));

/// The fake probe: the item id and a clear and a wrong answer.
Widget fakeProbe(BuildContext context, SessionProbeRequest r) {
  final probe = r.item.scoredProbes.first;
  DrillAnswer draft(Grade g) => DrillAnswer(
      itemId: r.item.id,
      probeId: probe.id,
      template: probe.template,
      production: probe.production,
      selfGraded: probe.selfGraded,
      grade: g);
  return Column(children: [
    Text('probe ${r.item.id}'),
    for (final g in [Grade.clear, Grade.wrong])
      TextButton(
          onPressed: () => r.onAnswer(draft(g)),
          child: Text('answer ${g.name}')),
  ]);
}

DayPlan planOf(List<ItemDef> items) => DayPlan(
      day: today,
      builtAtUtc: at(today).toUtc(),
      entries: [
        for (final i in items)
          QueueEntry(
              itemId: i.id,
              kind: i.kind,
              section: PlanSection.practice,
              costSeconds: 10,
              wasDue: true,
              lesson: i.lesson),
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

/// A clear review on [item] on [day], written through the store's live path.
Future<void> clearOn(JpStore store, ItemDef item, int day) {
  final p = item.scoredProbes.first;
  return store.recordAnswer(
      Attempt(
        itemId: item.id,
        probeId: p.id,
        template: p.template,
        production: p.production,
        selfGraded: p.selfGraded,
        atUtc: at(day).toUtc(),
        localDay: day,
        grade: Grade.clear,
        rating: fsrsRatingFor(Grade.clear),
        hintLevel: 0,
        wasDue: true,
        source: Source.review,
        sessionId: 'test',
      ),
      item: item,
      scheduler: const FsrsScheduler());
}

/// What a mark must never move: the item's attempts, schedule and mastery state.
Future<List<Object?>> recordOf(JpStore store, String itemId) async => [
      (await store.attempts(itemId: itemId)).length,
      await store.srs(itemId),
      await store.mastery(itemId),
    ];

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

Future<void> tapText(WidgetTester tester, String label) async {
  final f = find.text(label);
  expect(f, findsOneWidget, reason: 'a "$label" control');
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

Future<void> pumpSession(
    WidgetTester tester, JpStoreMemory store, List<ItemDef> items) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final plan = planOf(items);
  await store.putDay(DayRecord(day: today, plan: plan.encode()));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SessionWidget(
        // A new store is a new session, never the State of the one before.
        key: ObjectKey(store),
        plan: plan,
        store: store,
        clock: FixedClock(at(today)),
        catalog: catalog,
        probeBuilder: fakeProbe,
      ),
    ),
  ));
  await settle(tester);
}

void main() {
  setUpAll(holdHttpRequests);

  test('the list reads oldest mark first, a tie by item id', () {
    DiscussMark m(String id, int minute) =>
        DiscussMark(itemId: id, atUtc: DateTime.utc(2026, 11, 6, 10, minute));
    expect(discussOrder([m('c', 2), m('b', 1), m('a', 2)]).map((x) => x.itemId),
        ['b', 'a', 'c']);
    expect(discussCountLabel(3), '$kDiscussWithMari (3)');
  });

  group('the toggle on a session card', () {
    testWidgets(
        'sets the mark, a second tap clears it, and neither writes an attempt '
        'or moves the schedule, the mastery state or the day', (tester) async {
      final store = JpStoreMemory();
      final item = words.first;
      await clearOn(store, item, today - 3);
      final before = await recordOf(store, item.id);
      await pumpSession(tester, store, [item]);
      final dayBefore = await store.day(today);

      expect(find.text(kDiscussWithMari), findsOneWidget);
      await tapText(tester, kDiscussWithMari);
      expect(find.text(kDiscussMarked), findsOneWidget);
      final mark = await store.discuss(item.id);
      expect(mark, isNotNull);
      expect(mark!.atUtc, at(today).toUtc());
      expect(await recordOf(store, item.id), before);
      expect((await store.day(today))!.position, dayBefore!.position);
      expect(find.text('probe ${item.id}'), findsOneWidget,
          reason: 'the card stays unanswered');

      await tapText(tester, kDiscussMarked);
      expect(await store.discuss(item.id), isNull);
      expect(find.text(kDiscussWithMari), findsOneWidget);
      expect(await recordOf(store, item.id), before);
    });

    testWidgets(
        'a card answered after a mark is graded and scheduled as without one',
        (tester) async {
      final item = words.first;
      final unmarked = JpStoreMemory();
      await pumpSession(tester, unmarked, [item]);
      await tapText(tester, 'answer clear');

      final marked = JpStoreMemory();
      await pumpSession(tester, marked, [item]);
      await tapText(tester, kDiscussWithMari);
      await tapText(tester, 'answer clear');

      final a = (await marked.attempts(itemId: item.id)).single;
      expect(a.grade, Grade.clear);
      expect(a.hintLevel, 0);
      expect(await marked.srs(item.id), await unmarked.srs(item.id));
      expect(await marked.mastery(item.id), await unmarked.mastery(item.id));
      expect(await marked.discuss(item.id), isNotNull,
          reason: 'the answer leaves the mark in place');
    });

    testWidgets('a held card after a wrong still carries the toggle',
        (tester) async {
      final store = JpStoreMemory();
      final item = words.first;
      await pumpSession(tester, store, [item]);
      // The first wrong asks one more try (plan 2026-11-30, Task 8); the second holds.
      await tapText(tester, 'answer wrong');
      await tapText(tester, 'answer wrong');
      expect(find.text('Next'), findsOneWidget, reason: 'the probe is held');
      await tapText(tester, kDiscussWithMari);
      expect(await store.discuss(item.id), isNotNull);
      final grades = [
        for (final a in await store.attempts(itemId: item.id)) a.grade
      ];
      expect(grades, [Grade.wrong, Grade.wrong],
          reason: 'the mark adds no attempt to the two wrongs');
    });
  });

  group('the toggle on the item page', () {
    Future<void> pumpItem(
        WidgetTester tester, JpStore store, ItemDef item) async {
      tester.view.physicalSize = const Size(1000, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: ItemDetailWidget(
          itemId: item.id,
          store: store,
          catalog: catalog,
          clock: FixedClock(at(today)),
          probeBuilder: fakeProbe,
        ),
      ));
      await settle(tester);
    }

    testWidgets('sets and clears the mark and writes nothing else',
        (tester) async {
      final store = JpStoreMemory();
      final item = words[1];
      await clearOn(store, item, today - 2);
      final before = await recordOf(store, item.id);
      await pumpItem(tester, store, item);

      await tapText(tester, kDiscussWithMari);
      expect(await store.discuss(item.id), isNotNull);
      expect(await recordOf(store, item.id), before);
      await tapText(tester, kDiscussMarked);
      expect(await store.discuss(item.id), isNull);
      expect(await recordOf(store, item.id), before);
    });

    testWidgets('shows a mark set elsewhere, and practice cards carry it too',
        (tester) async {
      final store = JpStoreMemory();
      final item = words[2];
      await store.setDiscuss(item.id, atUtc: at(today));
      await pumpItem(tester, store, item);
      expect(find.text(kDiscussMarked), findsOneWidget);

      await tapText(tester, kPracticeNow);
      await tester.pumpAndSettle();
      expect(find.text('probe ${item.id}'), findsOneWidget);
      expect(find.text(kDiscussMarked), findsOneWidget,
          reason: 'the practice card shows the same mark');
      await tapText(tester, kDiscussMarked);
      expect(await store.discuss(item.id), isNull);
      expect(await store.attempts(itemId: item.id), isEmpty);

      // Back on the item page, the toggle reads the cleared mark again.
      await tester.pageBack();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text(kDiscussWithMari), findsOneWidget);
      expect(find.text(kDiscussMarked), findsNothing);
    });
  });

  group('the list on Today', () {
    /// A store whose first-launch seed ran on [today].
    Future<JpStoreMemory> seeded([JpStoreMemory? into]) async {
      final store = into ?? JpStoreMemory();
      await seedFromLessons(today, store, catalog, nowUtc: at(today).toUtc());
      return store;
    }

    /// The signed-in Today under a router with the Discuss list and a stand-in study record
    /// page, so a push to the record would show. A test that moves the day under Today passes
    /// its own [clock] and sets it later.
    Future<GoRouter> pumpToday(WidgetTester tester, JpStore store,
        {FixedClock? clock}) async {
      final Clock clock0 = clock ?? FixedClock(at(today));
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => QuietRoomTodayWidget(
                store: store,
                catalog: catalog,
                clock: clock0,
                goals: const EmptyGoalSource())),
        GoRoute(
          name: DiscussListWidget.routeName,
          path: DiscussListWidget.routePath,
          builder: (_, __) =>
              DiscussListWidget(store: store, catalog: catalog, clock: clock0),
        ),
        GoRoute(
          name: MasteryDebugWidget.routeName,
          path: MasteryDebugWidget.routePath,
          builder: (_, __) => const Text('the record'),
        ),
      ]);
      addTearDown(router.dispose);
      await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router));
      await settle(tester);
      return router;
    }

    testWidgets(
        'a marked grammar point is listed by its plain English name, and a word '
        'by its own title (plan 2026-11-30, Task 13)', (tester) async {
      final store = JpStoreMemory();
      await store.setDiscuss('mari.L26.1', atUtc: at(today - 1));
      await store.setDiscuss(words[3].id, atUtc: at(today));
      await pumpStudyScreen(
          tester,
          MaterialApp(
              home: DiscussListWidget(
                  store: store,
                  catalog: catalog,
                  clock: FixedClock(at(today)))));
      await settle(tester);

      expect(
          find.descendant(
              of: find.byKey(const ValueKey('discuss-row-mari.L26.1')),
              matching: find.text('plain form (ふつう)＋んです（explanation）')),
          findsOneWidget);
      expect(find.textContaining('ふつうForm'), findsNothing,
          reason: 'no row shows the raw term');
      expect(
          find.descendant(
              of: find.byKey(ValueKey('discuss-row-${words[3].id}')),
              matching: find.text(words[3].title)),
          findsOneWidget,
          reason: 'a word keeps its own title');
    });

    testWidgets(
        'the practice card link opens the list; a row opens its item and Discussed clears it',
        (tester) async {
      final store = await seeded();
      final a = words[3], b = words[4];
      await store.setDiscuss(a.id,
          note: 'when to use it', atUtc: at(today - 1));
      await store.setDiscuss(b.id, atUtc: at(today));
      final before = [
        await recordOf(store, a.id),
        await recordOf(store, b.id),
      ];
      await pumpToday(tester, store);

      // The practice card's link carries the count (plan Task 9, PIN-13).
      expect(find.widgetWithText(TextButton, discussCountLabel(2)),
          findsOneWidget);
      await tapText(tester, discussCountLabel(2));
      await tester.pumpAndSettle();
      expect(find.byType(DiscussListWidget), findsOneWidget);
      expect(find.byKey(ValueKey('discuss-row-${a.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('discuss-row-${b.id}')), findsOneWidget);
      expect(find.text('when to use it'), findsOneWidget);
      expect(
          tester.getTopLeft(find.byKey(ValueKey('discuss-row-${a.id}'))).dy,
          lessThan(tester
              .getTopLeft(find.byKey(ValueKey('discuss-row-${b.id}')))
              .dy),
          reason: 'the older mark first');

      // A row opens its item page; Back returns to the list.
      await tester.tap(find.descendant(
          of: find.byKey(ValueKey('discuss-row-${a.id}')),
          matching: find.text(a.title)));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
          find.byWidgetPredicate(
              (w) => w is ItemDetailWidget && w.itemId == a.id),
          findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DiscussListWidget), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('discussed-${a.id}')));
      await settle(tester);
      expect(find.byKey(ValueKey('discuss-row-${a.id}')), findsNothing);
      expect(await store.discuss(a.id), isNull);
      await tester.tap(find.byKey(ValueKey('discussed-${b.id}')));
      await settle(tester);
      expect(find.text(kDiscussEmpty), findsOneWidget);
      expect(await store.discussMarks(), isEmpty);
      expect([await recordOf(store, a.id), await recordOf(store, b.id)], before,
          reason: 'clearing a mark writes nothing else');

      await tester.pageBack();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byKey(const ValueKey('today-card')), findsOneWidget,
          reason: 'back on Today');
      expect(find.byKey(kTonightDiscussKey), findsNothing,
          reason: 'the list holds no mark, so the practice card shows no '
              'Discuss link');
      // Today's tools row links the list at any count (#640), so the check is the card's.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('today-card')),
              matching: find.textContaining(kDiscussWithMari)),
          findsNothing);
    });

    testWidgets('a mark carried through export and import shows in the list',
        (tester) async {
      final source = JpStoreMemory();
      final item = words[5];
      await clearOn(source, item, today - 4);
      await source.setDiscuss(item.id, note: 'ask Mari', atUtc: at(today));
      final text = await exportStudy(source, exportedAt: at(today).toUtc());

      final target = JpStoreMemory();
      await importStudy(target, text,
          lookup: catalog.byId, scheduler: const FsrsScheduler());
      await seeded(target);
      await pumpToday(tester, target);

      await tapText(tester, discussCountLabel(1));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('discuss-row-${item.id}')), findsOneWidget);
      expect(find.text('ask Mari'), findsOneWidget);
      expect(await target.srs(item.id), await source.srs(item.id));
      expect(await target.mastery(item.id), await source.mastery(item.id));
    });

    testWidgets('a refused Discussed write is reported and the row stays',
        (tester) async {
      final store = await seeded(_ClearRefusedStore());
      final item = words[6];
      await store.setDiscuss(item.id, atUtc: at(today));
      await pumpToday(tester, store);
      await tapText(tester, discussCountLabel(1));
      await tester.pumpAndSettle();

      final capture = ReportCapture();
      await tester.tap(find.byKey(ValueKey('discussed-${item.id}')));
      await settle(tester);
      final reports = capture.stop();

      expect(reports, hasLength(1));
      expect(reports.single.library, kReportCaughtLibrary);
      expect(reports.single.exception, isA<StateError>());
      expect(find.byKey(ValueKey('discuss-row-${item.id}')), findsOneWidget,
          reason: 'the store still holds the mark');
      expect(await store.discuss(item.id), isNotNull);
    });

    testWidgets(
        'back from the Discuss list on a new day resolves the launch once',
        (tester) async {
      final store = _DayWritesStore();
      await seeded(store);
      await store.setDiscuss(words[7].id, atUtc: at(today));
      final clock = FixedClock(at(today));
      final router = await pumpToday(tester, store, clock: clock);
      // Only Progress opens the Study record (plan Task 9, PIN-5).
      expect(find.text('Study record'), findsNothing);
      await tapText(tester, discussCountLabel(1));
      await tester.pumpAndSettle();
      expect(find.byType(DiscussListWidget), findsOneWidget);

      clock.set(at(today + 1));
      router.pop();
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byType(DiscussListWidget), findsNothing);
      expect(store.dayWrites[today + 1], 1,
          reason: 'one onLaunch run writes the new day, not one per caller');
    });

    // The old Japanese home's Sign in to sync link is gone with the home (plan
    // 2026-12-19-navigation-and-journeys, Task 3): signed in, Today has nothing to sign in to.
    testWidgets('Today has no Sign in to sync link', (tester) async {
      final store = await seeded();
      await pumpToday(tester, store);
      expect(find.text('Sign in to sync'), findsNothing);
    });

    test('the app router registers the sign-in pages by name', () {
      final router = createRouter(AppStateNotifier.instance);
      addTearDown(router.dispose);
      expect(router.namedLocation(QuietRoomLoginWidget.routeName),
          QuietRoomLoginWidget.routePath);
      expect(router.namedLocation(QuietRoomForgotPasswordWidget.routeName),
          QuietRoomForgotPasswordWidget.routePath);
    });

    test('the app router registers the list by name', () {
      final router = createRouter(AppStateNotifier.instance);
      addTearDown(router.dispose);
      expect(router.namedLocation(DiscussListWidget.routeName),
          DiscussListWidget.routePath);
      expect(DiscussListWidget.routePath, '/quietRoomDiscuss');
    });
  });
}

/// A memory store that counts the day records written per day: `onLaunch` writes the day's
/// record once per run, so the count tells how many runs resolved that day.
class _DayWritesStore extends JpStoreMemory {
  final Map<int, int> dayWrites = {};

  @override
  Future<void> putDay(DayRecord record) {
    dayWrites[record.day] = (dayWrites[record.day] ?? 0) + 1;
    return super.putDay(record);
  }
}

/// A memory store whose Discuss clear is refused: the seam for the reported-failure test.
class _ClearRefusedStore extends JpStoreMemory {
  @override
  Future<void> clearDiscuss(String itemId) async =>
      throw StateError('jp store: disk full');
}
