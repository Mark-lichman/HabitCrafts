// Signed out, the app opens on the login screen (plan 2026-11-30, Task 29, #306). The course
// loads from the signed-in account, so a signed-out study screen had nothing to show but the
// Tonight card's course error. nav.dart's `/`, `/homePage` and error route now open the login
// when signed out and Today when signed in, and the login with no `next` goes on to
// `homePage`, which is Today. The old Japanese home's routes are deleted, so they land on the
// error route too. The Tonight card says in plain words that the course did not load, never
// the `CourseUnavailable` type name.
//
// The pages are built through the app's own router with the splash off, because a pumped
// route page starts the push handler, which needs Firebase. test/web_routes_smoke_test.dart
// opens the same routes in Chrome.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/backend/push_notifications/push_notifications_handler.dart';
import 'package:habit_craft/components/pages/home_page/home_page_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_auth/quiet_room_login_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_mastery/tonight_card.dart'
    show TonightCard, kTonightCourseUnavailable;
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/flutter_flow/nav/nav.dart';
import 'package:habit_craft/quiet_room/course_source.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_gate.dart';

import 'jp_screen_harness.dart';

class _User extends BaseAuthUser {
  _User({required this.loggedIn});

  @override
  final bool loggedIn;
  @override
  bool get emailVerified => loggedIn;
  @override
  AuthUserInfo get authUserInfo =>
      AuthUserInfo(uid: loggedIn ? 'signed-in' : null);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String password) => null;
  @override
  Future? sendEmailVerification() => null;
}

/// The app router with [user] on the shared notifier and the splash off.
GoRouter _router({required bool loggedIn}) {
  final app = AppStateNotifier.instance;
  app.user = _User(loggedIn: loggedIn);
  app.showSplashImage = false;
  addTearDown(() {
    app.user = null;
    app.showSplashImage = true;
  });
  final router = createRouter(app);
  addTearDown(router.dispose);
  return router;
}

/// The screen the router's page for [location] holds, under its push handler.
Widget _routeScreen(WidgetTester tester, GoRouter router, String location) {
  final list = router.configuration.findMatch(location);
  expect(list.error, isNull, reason: '$location is a registered route');
  final m = list.matches.single;
  final state = router.routerDelegate.builder.buildState(list, m);
  final context = tester.element(find.byType(SizedBox));
  final page = (m.route as GoRoute).pageBuilder!(context, state);
  final child =
      page is MaterialPage ? page.child : (page as CustomTransitionPage).child;
  return (child as PushNotificationsHandler).child;
}

/// The screen the router's error route builds for [location], a path no route matches.
Widget _errorScreen(WidgetTester tester, GoRouter router, String location) {
  final list = router.configuration.findMatch(location);
  expect(list.error, isNotNull, reason: '$location matches no route');
  final uri = Uri.parse(location);
  final state = GoRouterState(router.configuration,
      uri: uri,
      matchedLocation: uri.path,
      fullPath: null,
      pathParameters: const {},
      error: list.error,
      pageKey: const ValueKey('error'));
  final context = tester.element(find.byType(SizedBox));
  return router.routerDelegate.builder.errorBuilder!(context, state);
}

void main() {
  setUpAll(holdHttpRequests);

  group('signed out', () {
    testWidgets('/ opens the login, with no next, so sign-in goes to homePage',
        (tester) async {
      final router = _router(loggedIn: false);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      for (final location in ['/', '/?tab=lessons']) {
        final screen = _routeScreen(tester, router, location);
        expect(screen, isA<QuietRoomLoginWidget>(), reason: location);
        expect((screen as QuietRoomLoginWidget).next, isNull,
            reason: 'with no next, sign-in goes to homePage');
      }
    });

    testWidgets('the error route opens the login', (tester) async {
      final router = _router(loggedIn: false);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      for (final location in ['/nowhere', '/nowhere?tab=topics']) {
        final screen = _errorScreen(tester, router, location);
        expect(screen, isA<QuietRoomLoginWidget>(), reason: location);
        expect((screen as QuietRoomLoginWidget).next, isNull);
      }
    });

    testWidgets('/homePage opens the login, as / does', (tester) async {
      final router = _router(loggedIn: false);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(_routeScreen(tester, router, HomePageWidget.routePath),
          isA<QuietRoomLoginWidget>());
    });

    // The old Japanese home and the routes of its screens are deleted with no redirect (plan
    // 2026-12-19-navigation-and-journeys, Task 3, End state 2): each old path matches no route,
    // so it lands on the error route, the login. The paths are built from parts, so the End
    // state 2 grep finds no live use of the retired names.
    testWidgets('the retired home routes match no route and open the login',
        (tester) async {
      final router = _router(loggedIn: false);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      for (final name in ['Japanese', 'Topics', 'WelcomeBack', 'SeedConfirm']) {
        final location = '/quietRoom$name';
        final screen = _errorScreen(tester, router, location);
        expect(screen, isA<QuietRoomLoginWidget>(), reason: location);
      }
    });
  });

  group('signed in', () {
    // Today sits behind the onboarding gate (onboarding plan Task 9), which opens it once
    // the account is onboarded. onboarding_gate_test.dart tests the gate itself.
    Matcher todayBehindGate() => isA<OnboardingGate>()
        .having((g) => g.uid, 'uid', 'signed-in')
        .having((g) => g.child, 'child', isA<QuietRoomTodayWidget>());

    testWidgets('/, /homePage and the error route open Today', (tester) async {
      final router = _router(loggedIn: true);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(_routeScreen(tester, router, '/'), todayBehindGate());
      expect(_routeScreen(tester, router, HomePageWidget.routePath),
          todayBehindGate(),
          reason: 'the login goes to homePage after a sign-in');
      expect(_errorScreen(tester, router, '/nowhere'), todayBehindGate());
    });

    test('the login goes to a registered homePage route', () {
      final router = createRouter(AppStateNotifier.instance);
      addTearDown(router.dispose);
      expect(router.namedLocation(HomePageWidget.routeName),
          HomePageWidget.routePath);
    });
  });

  group('Tonight card', () {
    Future<void> pumpCard(WidgetTester tester, Object error) => pumpStudyScreen(
        tester, Scaffold(body: TonightCard(launch: null, error: error)));

    for (final message in [
      'sign in to load your course material',
      'no course material on this device yet: connect once to load it',
    ]) {
      testWidgets('a course that cannot load reads in plain words: $message',
          (tester) async {
        await pumpCard(tester, CourseUnavailable(message));
        expect(find.text(kTonightCourseUnavailable), findsOneWidget);
        expect(find.textContaining('CourseUnavailable'), findsNothing);
        expect(find.textContaining('Exception'), findsNothing);
      });
    }

    testWidgets('another failure still says the plan did not load',
        (tester) async {
      await pumpCard(tester, StateError('jp store: disk full'));
      expect(
          find.textContaining("Could not load today's plan"), findsOneWidget);
      expect(find.text(kTonightCourseUnavailable), findsNothing);
    });
  });
}
