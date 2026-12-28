// Community stays hidden (plan 2026-12-26 two trees and design gaps, Task 1.4, #559, PIN-5;
// End state 5).
//
// Community and its chat screens still use the old design, and the new design has no entry for
// them. This guard pumps the Quiet Room nav bar and the You page under one router that holds a
// stub for every route the app registers. It taps every tab and every row, and fails when a tap
// opens a Community page: `GroupsPageWidget` or a chat route.
//
// The Community routes stay registered, so an app link still opens them. The legacy
// `/progressPage` route is out of scope (plan D5).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/chat_groupwbubbles/chat_2_details/chat2_details_widget.dart'
    show Chat2DetailsWidget;
import 'package:habit_craft/chat_groupwbubbles/chat_2_invite_users/chat2_invite_users_widget.dart'
    show Chat2InviteUsersWidget;
import 'package:habit_craft/chat_groupwbubbles/chat_2_main/chat2_main_widget.dart'
    show Chat2MainWidget;
import 'package:habit_craft/chat_groupwbubbles/image_details/image_details_widget.dart'
    show ImageDetailsWidget;
import 'package:habit_craft/components/pages/groups_page/groups_page_widget.dart'
    show GroupsPageWidget;
import 'package:habit_craft/components/pages/quiet_room_grammar/jp_study_kit.dart'
    show QrCard;
import 'package:habit_craft/flutter_flow/nav/nav.dart'
    show AppStateNotifier, createRouter;
import 'package:habit_craft/quiet_room/quiet_room_nav_bar.dart';
import 'package:habit_craft/quiet_room/you_widget.dart';

import 'jp_screen_harness.dart';

/// The Community route names: the groups page and the chat screens.
final Set<String> communityRoutes = {
  GroupsPageWidget.routeName,
  Chat2MainWidget.routeName,
  Chat2DetailsWidget.routeName,
  Chat2InviteUsersWidget.routeName,
  ImageDetailsWidget.routeName,
};

/// The route a test screen shows the bare nav bar on, with no tab current.
const String hostRoute = 'communityGuardHost';
const String hostPath = '/communityGuardHost';

/// Every named route the app registers, as name to path.
Map<String, String> appRoutes() {
  final router = createRouter(AppStateNotifier.instance);
  final out = <String, String>{};
  void walk(List<RouteBase> routes, String parent) {
    for (final r in routes) {
      var next = parent;
      if (r is GoRoute) {
        next = r.path.startsWith('/')
            ? r.path
            : '${parent.endsWith('/') ? parent : '$parent/'}${r.path}';
        if (r.name != null) out[r.name!] = next;
      }
      walk(r.routes, next);
    }
  }

  walk(router.configuration.routes, '');
  router.dispose();
  return out;
}

class GuardApp {
  GuardApp(this.router, this.opened);

  final GoRouter router;

  /// Each stub route's name, in the order it built.
  final List<String> opened;

  /// The Community routes a tap opened.
  List<String> get community => opened.where(communityRoutes.contains).toList();
}

/// The You page, the bare nav bar, and a stub for every other route the app registers.
Future<GuardApp> pumpGuard(WidgetTester tester, {required String start}) async {
  final opened = <String>[];
  final routes = appRoutes();
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        name: YouWidget.routeName,
        path: YouWidget.routePath,
        builder: (_, __) => YouWidget(
          accountName: 'Aiko Tanaka',
          signOutCalls: YouSignOutCalls(
            hostSignOut: (
                    {Future<bool> Function()? signOutAnyway,
                    Future<bool> Function()? signOutWithoutStore}) async =>
                true,
            authSignOut: () async {},
          ),
        ),
      ),
      GoRoute(
        name: hostRoute,
        path: hostPath,
        builder: (_, __) => const QuietRoomNavFrame(
            current: null, child: Center(child: Text('host'))),
      ),
      for (final e in routes.entries)
        if (e.key != YouWidget.routeName)
          GoRoute(
            name: e.key,
            path: e.value,
            builder: (_, __) {
              opened.add(e.key);
              return Scaffold(body: Text('opened ${e.key}'));
            },
          ),
    ],
  );
  addTearDown(router.dispose);
  await pumpStudyScreen(tester, MaterialApp.router(routerConfig: router),
      size: const Size(400, 900));
  await tester.pumpAndSettle();
  return GuardApp(router, opened);
}

/// Taps [target], confirms any dialog the tap opens, and waits for the screen to settle.
Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
  final confirm = find.text('Confirm');
  if (confirm.evaluate().isNotEmpty) {
    await tester.tap(confirm.first);
    await tester.pumpAndSettle();
  }
}

/// Fails when a Community widget is on screen. This covers an imperative open (Navigator.push
/// of a widget), which no stub route sees: GroupsPageWidget, Chat2MainWidget,
/// Chat2DetailsWidget, Chat2InviteUsersWidget and ImageDetailsWidget.
void expectNoCommunityOnScreen() {
  expect(find.byType(GroupsPageWidget), findsNothing);
  expect(find.byType(Chat2MainWidget), findsNothing);
  expect(find.byType(Chat2DetailsWidget), findsNothing);
  expect(find.byType(Chat2InviteUsersWidget), findsNothing);
  expect(find.byType(ImageDetailsWidget), findsNothing);
}

void main() {
  setUpAll(holdHttpRequests);
  // The You page sign-out row calls prepareAuthEvent, which turns off the
  // singleton's auth notify flag. Reset it so no later test sees that state.
  tearDown(() {
    AppStateNotifier.instance.updateNotifyOnAuthChange(true);
    AppStateNotifier.instance.clearRedirectLocation();
  });

  test('the Community routes stay registered for app links', () {
    final routes = appRoutes();
    for (final name in communityRoutes) {
      expect(routes, contains(name), reason: '$name lost its route');
    }
    expect(routes[GroupsPageWidget.routeName], GroupsPageWidget.routePath);
  });

  test('no nav bar tab names a Community route', () {
    for (final tab in QuietRoomTab.values) {
      expect(communityRoutes, isNot(contains(tab.routeName)),
          reason: 'the ${tab.label} tab opens Community');
    }
  });

  testWidgets('no nav bar tab opens a Community page', (tester) async {
    final app = await pumpGuard(tester, start: hostPath);
    expect(find.text('host'), findsOneWidget);

    for (final tab in QuietRoomTab.values) {
      await tapAndSettle(tester, find.byKey(ValueKey('nav-${tab.name}')));
      expect(app.community, isEmpty,
          reason: 'the ${tab.label} tab opened ${app.community}');
      expectNoCommunityOnScreen();
      app.router.goNamed(hostRoute);
      await tester.pumpAndSettle();
    }
    // Each tab opened its own route, so the guard saw every tap land.
    expect(
        app.opened.toSet(),
        containsAll(QuietRoomTab.values
            .where((t) => t != QuietRoomTab.you)
            .map((t) => t.routeName)));
  });

  testWidgets('no row or tab on the You page opens a Community page',
      (tester) async {
    final app = await pumpGuard(tester, start: YouWidget.routePath);
    final rows = find.byType(QrCard).evaluate().length;
    expect(rows, greaterThanOrEqualTo(3));

    for (var i = 0; i < rows; i++) {
      final before = app.opened.length;
      await tapAndSettle(tester, find.byType(QrCard).at(i));
      // The tap landed: the row opened a route.
      expect(app.opened.length, greaterThan(before),
          reason: 'You page row $i opened no route');
      expect(app.community, isEmpty,
          reason: 'You page row $i opened ${app.community}');
      expectNoCommunityOnScreen();
      app.router.goNamed(YouWidget.routeName);
      await tester.pumpAndSettle();
    }

    for (final tab in QuietRoomTab.values) {
      if (tab == QuietRoomTab.you) continue;
      await tapAndSettle(tester, find.byKey(ValueKey('nav-${tab.name}')));
      expect(app.community, isEmpty,
          reason: 'the ${tab.label} tab on You opened ${app.community}');
      expectNoCommunityOnScreen();
      app.router.goNamed(YouWidget.routeName);
      await tester.pumpAndSettle();
    }
  });

  // Runs after the You page test above, so it sees what the tearDown left.
  test('the sign-out row leaves no auth state for a later test', () {
    expect(AppStateNotifier.instance.notifyOnAuthChange, isTrue);
  });
}
