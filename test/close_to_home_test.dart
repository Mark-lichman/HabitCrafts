// Done, close and back never do nothing (#266 follow-up, operator ruling at the Phase 1
// Checkpoint, 2026-12-01).
//
// A screen loaded directly (a web reload or a link) is the only route, so a pop has nothing
// to return to. The session's Done, the item practice's Done and the speaking practice's back
// arrow then go to the Japanese home (`/`). With a screen below, each still pops to it.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_catalog.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/item_detail_widget.dart'
    show PracticeSessionWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_memory.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_store_sqlite.dart'
    show debugSetSharedJpStore;
import 'package:habit_craft/components/pages/quiet_room_mastery/local_day.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/plan_builder.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/session_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/quiet_room_practice_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_practice/speech_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;
import 'speech_service_test.dart' show FakeStt, FakeTts;

Map<String, dynamic> _read(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

final catalog = ItemCatalog.fromDocs(_read('assets/lessons/jp_grammar.json'),
    _read('assets/lessons/jp_lessons.json'));

const int today = 300;
const String home = 'the Japanese home';
const String screenPath = '/screen';

/// A plan with nothing left to ask: the session opens on its end card.
DayPlan emptyPlan() => DayPlan(
      day: today,
      builtAtUtc: dayStart(today).toUtc(),
      entries: const [],
      daysMissed: 0,
      backlogSeconds: 0,
      targetSeconds: kTargetSeconds,
      ceilingSeconds: kCeilingSeconds,
      gateSeconds: (kTargetSeconds * kGateFactor).round(),
      repairSlotSeconds: kRepairSlotSeconds,
      newSkip: NewSkip.none,
      keepSharpRan: false,
      dueLeft: 0,
      stretchOffer: false,
      stretchEntries: const [],
      catchUpOffer: false,
      catchUpEntries: const [],
    );

/// The router: the Japanese home at `/` and [screen] at [screenPath]. The home can push the
/// screen, so a case can put a screen below it.
GoRouter routerFor(Widget Function() screen, {String initial = screenPath}) =>
    GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Column(children: [
              const Text(home),
              TextButton(
                onPressed: () => context.push(screenPath),
                child: const Text('open the screen'),
              ),
            ]),
          ),
        ),
        GoRoute(path: screenPath, builder: (_, __) => screen()),
      ],
    );

Future<GoRouter> pumpRouter(WidgetTester tester, Widget Function() screen,
    {String initial = screenPath}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final router = routerFor(screen, initial: initial);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
  return router;
}

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await tester.tap(f);
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
  await tester.pump(const Duration(seconds: 1));
}

void expectHome(WidgetTester tester, GoRouter router) {
  expect(find.text(home), findsOneWidget);
  expect(router.routeInformationProvider.value.uri.path, '/');
}

Future<Widget Function()> sessionScreen() async {
  final store = JpStoreMemory();
  await store.putDay(DayRecord(day: today, plan: emptyPlan().encode()));
  return () => Scaffold(
        body: SessionWidget(
          plan: emptyPlan(),
          store: store,
          clock: FixedClock(dayStart(today).add(const Duration(hours: 6))),
          catalog: catalog,
          // Never called: no entry to ask. Given so the session does not load the grammar.
          probeBuilder: (_, __) => const SizedBox(),
        ),
      );
}

Widget Function() practiceScreen() {
  final store = JpStoreMemory();
  return () => Scaffold(
        body: PracticeSessionWidget(
          items: const [],
          store: store,
          catalog: catalog,
          clock: FixedClock(dayStart(today).add(const Duration(hours: 6))),
          // Never called: no item to ask. Given so practice does not load the grammar file.
          probeBuilder: (_, __) => const SizedBox(),
        ),
      );
}

Widget Function() speakingScreen() {
  final service = SpeechService.withEngines(
      stt: FakeStt(), tts: FakeTts(), micPermission: () async => true);
  return () => QuietRoomPracticeWidget(
        lesson: 25,
        speech: service,
        random: Random(7),
        store: JpStoreMemory(),
        clock: FixedClock(DateTime(2026, 11, 3, 10)),
      );
}

void main() {
  setUpAll(holdHttpRequests);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugSetSharedJpStore(JpStoreMemory());
  });
  tearDown(() => debugSetSharedJpStore(null));

  testWidgets('the session\'s Done on the only route goes to the Japanese home',
      (tester) async {
    final router = await pumpRouter(tester, await sessionScreen());
    expect(find.text(home), findsNothing);
    await tapAndSettle(tester, find.text('Done'));
    expectHome(tester, router);
  });

  testWidgets('with a screen below, the session\'s Done still pops to it',
      (tester) async {
    final screen = await sessionScreen();
    final router = await pumpRouter(tester, screen, initial: '/');
    await tapAndSettle(tester, find.text('open the screen'));
    expect(find.text('Done'), findsOneWidget);
    await tapAndSettle(tester, find.text('Done'));
    expectHome(tester, router);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets(
      'the item practice\'s Done on the only route goes to the Japanese home',
      (tester) async {
    final router = await pumpRouter(tester, practiceScreen());
    expect(find.text('Practice done'), findsOneWidget);
    await tapAndSettle(tester, find.text('Done'));
    expectHome(tester, router);
  });

  testWidgets(
      'the speaking practice\'s back arrow on the only route goes to the Japanese home',
      (tester) async {
    final router = await pumpRouter(tester, speakingScreen());
    expect(find.text(home), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Back'));
    expectHome(tester, router);
  });

  testWidgets('with a screen below, the speaking practice\'s back arrow pops',
      (tester) async {
    final router = await pumpRouter(tester, speakingScreen(), initial: '/');
    await tapAndSettle(tester, find.text('open the screen'));
    expect(find.byTooltip('Back'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Back'));
    expectHome(tester, router);
    expect(find.byTooltip('Back'), findsNothing);
  });
}
