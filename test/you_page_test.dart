// Tests for the You page (plan 2026-12-06 design update, Task 2, D3 and D7).
//
// The page shows the account name, Devices, Sign out and "Account and community", which opens
// the old profile page. It shows the shared Quiet Room nav bar with You current. It has no
// Study record row: Progress holds the only one (plan 2026-12-19 navigation and journeys,
// Task 11, PIN-5). Sign out is the app's one sign-out, and runs in order: the "Logout?"
// confirm, the host's last sync (JpSyncHost.signOut, with the unsynced and store-unavailable
// dialogs), the router's auth-event guard, the auth sign-out, then the initial page.
//
// One router holds the You page and stubs for every screen it opens, so a tap lands on a route
// by name. The sign-out calls are fakes that log what ran.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/components/pages/devices_page/devices_page_widget.dart'
    show DevicesPageWidget;
import 'package:habit_craft/components/pages/initial_page/initial_page_widget.dart'
    show InitialPageWidget;
import 'package:habit_craft/components/pages/profile_page/profile_page_widget.dart'
    show ProfilePageWidget;
import 'package:habit_craft/components/pages/quiet_room_mastery/jp_sync_host_service.dart'
    show
        kNoStoreStay,
        kNoStoreTitle,
        kUnsyncedSignOutAnyway,
        kUnsyncedTitle,
        kUnsyncedWait;
import 'package:habit_craft/flutter_flow/nav/nav.dart'
    show AppStateNotifier, createRouter;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';
import 'package:habit_craft/quiet_room/you_widget.dart';

import 'jp_screen_harness.dart';

const String name = 'Aiko Tanaka';

/// What the host's fake sign-out does with the dialogs it is handed.
enum HostPath { synced, unsynced, noStore }

/// The sign-out calls, as fakes. [log] holds each call in the order it ran.
class FakeSignOut {
  FakeSignOut(this.path);

  final HostPath path;
  final List<String> log = [];

  /// Whether the auth event guard was set when the auth sign-out ran.
  bool? notifyWhenAuthRan;

  bool handedSignOutAnyway = false;
  bool handedSignOutWithoutStore = false;

  YouSignOutCalls get calls => YouSignOutCalls(
        hostSignOut: (
            {Future<bool> Function()? signOutAnyway,
            Future<bool> Function()? signOutWithoutStore}) async {
          log.add('host');
          handedSignOutAnyway = signOutAnyway != null;
          handedSignOutWithoutStore = signOutWithoutStore != null;
          return switch (path) {
            HostPath.synced => true,
            HostPath.unsynced => await signOutAnyway!(),
            HostPath.noStore => await signOutWithoutStore!(),
          };
        },
        authSignOut: () async {
          log.add('auth');
          notifyWhenAuthRan = AppStateNotifier.instance.notifyOnAuthChange;
        },
      );
}

class YouApp {
  YouApp(this.router, this.opened);

  final GoRouter router;
  final List<String> opened;

  String get location => router.routerDelegate.currentConfiguration.uri.path;
}

Future<YouApp> pumpYou(WidgetTester tester,
    {FakeSignOut? signOut, String? accountName = name}) async {
  final opened = <String>[];
  GoRoute stub(String routeName, String path) => GoRoute(
        name: routeName,
        path: path,
        builder: (_, __) {
          opened.add(routeName);
          return Scaffold(body: Text('opened $routeName'));
        },
      );
  final router = GoRouter(
    initialLocation: YouWidget.routePath,
    routes: [
      GoRoute(
        name: YouWidget.routeName,
        path: YouWidget.routePath,
        builder: (_, __) => YouWidget(
          accountName: accountName,
          signOutCalls: (signOut ?? FakeSignOut(HostPath.synced)).calls,
        ),
      ),
      stub(DevicesPageWidget.routeName, DevicesPageWidget.routePath),
      stub(ProfilePageWidget.routeName, ProfilePageWidget.routePath),
      stub(InitialPageWidget.routeName, InitialPageWidget.routePath),
      for (final tab in QuietRoomTab.values)
        if (tab != QuietRoomTab.you) stub(tab.routeName, '/${tab.routeName}'),
    ],
  );
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router),
      size: const Size(400, 900));
  await tester.pumpAndSettle();
  return YouApp(router, opened);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// Taps Sign out and answers the "Logout?" confirm with [answer].
Future<void> signOutAnd(WidgetTester tester, String answer) async {
  await tapKey(tester, 'you-sign-out');
  expect(find.text(kLogOutTitle), findsOneWidget);
  expect(find.text(kLogOutBody), findsOneWidget);
  await tester.tap(find.text(answer));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(holdHttpRequests);
  tearDown(() {
    AppStateNotifier.instance.updateNotifyOnAuthChange(true);
    AppStateNotifier.instance.clearRedirectLocation();
  });

  test(
      'the app router registers the You page at /quietRoomYou, the nav bar\'s You tab',
      () {
    expect(YouWidget.routeName, kQuietRoomYouRoute);
    expect(YouWidget.routePath, '/quietRoomYou');
    final router = createRouter(AppStateNotifier.instance);
    addTearDown(router.dispose);
    expect(router.namedLocation(kQuietRoomYouRoute), '/quietRoomYou');
  });

  testWidgets(
      'shows the account name, Devices, Sign out, Account and community, '
      'and the nav bar with You current', (tester) async {
    await pumpYou(tester);

    expect(find.text(name), findsOneWidget);
    expect(find.text(kYouDevices), findsOneWidget);
    expect(find.text(kYouSignOut), findsOneWidget);
    expect(find.text(kYouAccount), findsOneWidget);
    expect(find.byType(QuietRoomNavBar), findsOneWidget);
    expect(tester.widget<QuietRoomNavBar>(find.byType(QuietRoomNavBar)).current,
        QuietRoomTab.you);
  });

  testWidgets('with no name, the page still shows its rows', (tester) async {
    await pumpYou(tester, accountName: '');

    expect(find.text(kYouDevices), findsOneWidget);
    expect(find.text(kYouSignOut), findsOneWidget);
  });

  testWidgets('Devices opens the devices page', (tester) async {
    final app = await pumpYou(tester);
    await tapKey(tester, 'you-devices');
    expect(app.opened, [DevicesPageWidget.routeName]);
  });

  testWidgets('You has no Study record row (PIN-5)', (tester) async {
    await pumpYou(tester);
    expect(find.text('Study record'), findsNothing);
    expect(find.byKey(const ValueKey('you-study-record')), findsNothing);
    final source = File('lib/quiet_room/you_widget.dart').readAsStringSync();
    expect(source, isNot(contains('MasteryDebugWidget')));
  });

  testWidgets('Account and community opens the old profile page',
      (tester) async {
    final app = await pumpYou(tester);
    await tapKey(tester, 'you-account');
    expect(app.opened, [ProfilePageWidget.routeName]);
  });

  group('Sign out', () {
    testWidgets('Cancel on the confirm runs no sign-out call', (tester) async {
      final fake = FakeSignOut(HostPath.synced);
      final app = await pumpYou(tester, signOut: fake);

      await signOutAnd(tester, 'Cancel');

      expect(fake.log, isEmpty);
      expect(app.location, YouWidget.routePath);
    });

    testWidgets(
        'Confirm runs the host\'s last sync, then the auth sign-out with the auth event '
        'guard set, then opens the initial page', (tester) async {
      final fake = FakeSignOut(HostPath.synced);
      final app = await pumpYou(tester, signOut: fake);

      await signOutAnd(tester, 'Confirm');

      expect(fake.log, ['host', 'auth']);
      expect(fake.handedSignOutAnyway, isTrue);
      expect(fake.handedSignOutWithoutStore, isTrue);
      expect(fake.notifyWhenAuthRan, isFalse);
      expect(app.opened, [InitialPageWidget.routeName]);
    });

    testWidgets(
        'unsynced answers show the unsynced dialog: Wait stays signed in',
        (tester) async {
      final fake = FakeSignOut(HostPath.unsynced);
      final app = await pumpYou(tester, signOut: fake);

      await signOutAnd(tester, 'Confirm');
      expect(find.text(kUnsyncedTitle), findsOneWidget);
      await tester.tap(find.text(kUnsyncedWait));
      await tester.pumpAndSettle();

      expect(fake.log, ['host']);
      expect(app.opened, isEmpty);
      expect(app.location, YouWidget.routePath);
    });

    testWidgets(
        'unsynced answers show the unsynced dialog: Sign out anyway signs out',
        (tester) async {
      final fake = FakeSignOut(HostPath.unsynced);
      final app = await pumpYou(tester, signOut: fake);

      await signOutAnd(tester, 'Confirm');
      await tester.tap(find.text(kUnsyncedSignOutAnyway));
      await tester.pumpAndSettle();

      expect(fake.log, ['host', 'auth']);
      expect(app.opened, [InitialPageWidget.routeName]);
    });

    testWidgets(
        'a store that will not open shows the store dialog: Stay signed in stays',
        (tester) async {
      final fake = FakeSignOut(HostPath.noStore);
      final app = await pumpYou(tester, signOut: fake);

      await signOutAnd(tester, 'Confirm');
      expect(find.text(kNoStoreTitle), findsOneWidget);
      await tester.tap(find.text(kNoStoreStay));
      await tester.pumpAndSettle();

      expect(fake.log, ['host']);
      expect(app.opened, isEmpty);
    });
  });

  test(
      'You\'s sign-out keeps the confirm and the call order: last sync, auth-event guard, '
      'auth sign-out, redirect clear, initial page', () {
    final source = File('lib/quiet_room/you_widget.dart').readAsStringSync();
    expect(source, contains('Text(kLogOutTitle)'));
    expect(source, contains('Text(kLogOutBody)'));
    expect(kLogOutTitle, 'Logout?');
    expect(kLogOutBody, "Are you sure you'd like to logout?");
    final run = source.indexOf('Future<void> _runSignOut(');
    final host = source.indexOf('calls.hostSignOut(', run);
    final prepare = source.indexOf('prepareAuthEvent()', run);
    final auth = source.indexOf('calls.authSignOut()', run);
    final clear = source.indexOf('clearRedirectLocation()', run);
    final initial = source.indexOf('InitialPageWidget.routeName', run);
    expect(run, greaterThan(0));
    expect(host, greaterThan(run));
    expect([host < prepare, prepare < auth, auth < clear, clear < initial],
        everyElement(isTrue));
    expect(source, contains('confirmUnsyncedSignOut('));
    expect(source, contains('confirmStoreUnavailableSignOut('));
  });
}
