// The onboarding step and the start gate (plan 2026-12-11-onboarding, Task 9, End state 5,
// A4). `users/{uid}/jp_profile/onboarding` holds the step, the material choice and `done`.
// Since the one-screen start (plan 2026-12-19-navigation-and-journeys, Task 13), a new
// document starts at the one question, the material step.
// The start screen sends a signed-in account to `/onboarding` until `done`. An account with
// no onboarding document but a goal or a course manifest counts as done, so an account made
// before onboarding opens Today. The old `showOnboard` flag and the old FlutterFlow
// onboarding route are gone.
//
// Firestore is fake_cloud_firestore. A second store on the same fake is a restart or a
// second device: both read the same document. The gate sits in a small GoRouter with the
// app's onboarding route name, so its `goNamed` reaches a real route.

import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/backend/push_notifications/push_notifications_handler.dart';
import 'package:habit_craft/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import 'package:habit_craft/flutter_flow/nav/nav.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_gate.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_state.dart';
import 'package:habit_craft/quiet_room/onboarding/onboarding_widget.dart'
    show FirebaseOnboardingWidget, OnboardingWidget;

import 'caught_capture.dart';
import 'jp_screen_harness.dart' show holdHttpRequests;

class _User extends BaseAuthUser {
  _User(this.id);

  final String id;

  @override
  bool get loggedIn => true;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: id);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String password) => null;
  @override
  Future? sendEmailVerification() => null;
}

const _today = Text('Today stand-in');

/// The gate at `/` and the onboarding route, in a router of their own. [check] answers
/// whether the account is onboarded.
GoRouter _gateRouter(OnboardingCheck check, {String uid = 'u1'}) {
  final router = GoRouter(initialLocation: '/', routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => OnboardingGate(uid: uid, check: check, child: _today),
    ),
    GoRoute(
      name: OnboardingPlaceholderWidget.routeName,
      path: OnboardingPlaceholderWidget.routePath,
      builder: (_, __) => const OnboardingPlaceholderWidget(),
    ),
  ]);
  addTearDown(router.dispose);
  return router;
}

Future<GoRouter> _pumpGate(WidgetTester tester, OnboardingCheck check,
    {String uid = 'u1'}) async {
  final router = _gateRouter(check, uid: uid);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pump();
  await tester.pump();
  return router;
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

void main() {
  setUpAll(holdHttpRequests);
  setUp(debugResetOnboardingGate);

  group('the onboarding document', () {
    test('keeps the step, the material choice and done', () {
      const state = OnboardingState(
          step: kOnboardingStepMaterial,
          material: 'sample',
          sampleId: 'cafe',
          done: false);
      final back = OnboardingState.fromMap(state.toMap());
      expect(back.step, kOnboardingStepMaterial);
      expect(back.material, 'sample');
      expect(back.sampleId, 'cafe');
      expect(back.done, isFalse);
    });

    test('a document with no fields starts at the one question, not done', () {
      final state = OnboardingState.fromMap(const {});
      expect(state.step, kOnboardingStepMaterial);
      expect(const OnboardingState().step, kOnboardingStepMaterial,
          reason: 'the welcome step is gone (navigation and journeys Task 13)');
      expect(state.material, isNull);
      expect(state.sampleId, isNull);
      expect(state.done, isFalse);
    });

    test('a step this build does not know is kept as written', () {
      final state = OnboardingState.fromMap(const {'step': 'later-step'});
      expect(state.step, 'later-step');
      expect(state.toMap()['step'], 'later-step');
    });

    test('a field of the wrong type reads as its default', () {
      final state = OnboardingState.fromMap(
          const {'step': 3, 'material': 7, 'sampleId': true, 'done': 'yes'});
      expect(state.step, kOnboardingStepMaterial);
      expect(state.material, isNull);
      expect(state.sampleId, isNull);
      expect(state.done, isFalse);
    });

    test('no material leaves the material fields out', () {
      final map = const OnboardingState(step: kOnboardingStepMaterial).toMap();
      expect(map.containsKey('material'), isFalse);
      expect(map.containsKey('sampleId'), isFalse);
    });
  });

  group('OnboardingStore', () {
    late FakeFirebaseFirestore firestore;

    setUp(() => firestore = FakeFirebaseFirestore());

    OnboardingStore store([String uid = 'u1']) =>
        OnboardingStore(firestore: firestore, uid: uid);

    test('saves to users/{uid}/jp_profile/onboarding', () async {
      await store().save(const OnboardingState(
          step: kOnboardingStepMaterial, material: 'starter'));
      final doc = await firestore.doc('users/u1/jp_profile/onboarding').get();
      expect(doc.exists, isTrue);
      expect(doc.data(), {
        'step': kOnboardingStepMaterial,
        'material': 'starter',
        'done': false,
      });
    });

    test('a new account has no onboarding document', () async {
      expect(await store().load(), isNull);
    });

    test('the step survives a restart and a device switch', () async {
      await store().save(const OnboardingState(
          step: kOnboardingStepMaterial, material: 'sample', sampleId: 'cafe'));

      // A restart, or a second device signed in to the account: a new store reads the
      // same document.
      final again = await store().load();
      expect(again, isNotNull);
      expect(again!.step, kOnboardingStepMaterial);
      expect(again.material, 'sample');
      expect(again.sampleId, 'cafe');
      expect(again.done, isFalse);
      expect(await store().isOnboarded(), isFalse);
    });

    test('a save keeps a field a later build wrote', () async {
      await firestore
          .doc('users/u1/jp_profile/onboarding')
          .set({'step': 'later-step', 'level': 'some'});
      await store().save(const OnboardingState(step: kOnboardingStepMaterial));
      final data =
          (await firestore.doc('users/u1/jp_profile/onboarding').get()).data();
      expect(data!['level'], 'some');
      expect(data['step'], kOnboardingStepMaterial);
    });

    group('isOnboarded', () {
      test('a new account with nothing is not onboarded', () async {
        expect(await store().isOnboarded(), isFalse);
      });

      test('done in the document is onboarded', () async {
        await store().save(
            const OnboardingState(step: kOnboardingStepFirstDay, done: true));
        expect(await store().isOnboarded(), isTrue);
      });

      test('a goal with no onboarding document counts as done (A4)', () async {
        await firestore
            .doc('users/u1/jp_goals/big-g1')
            .set({'kind': 'big', 'id': 'g1'});
        expect(await store().isOnboarded(), isTrue);
      });

      test('a course manifest with no onboarding document counts as done (A4)',
          () async {
        await firestore
            .doc('users/u1/jp_course/manifest')
            .set({'version': 1, 'files': []});
        expect(await store().isOnboarded(), isTrue);
      });

      test('a document not yet done wins over a goal saved during onboarding',
          () async {
        await store()
            .save(const OnboardingState(step: kOnboardingStepMaterial));
        await firestore
            .doc('users/u1/jp_goals/big-g1')
            .set({'kind': 'big', 'id': 'g1'});
        expect(await store().isOnboarded(), isFalse);
      });

      test("another account's goal and course do not count", () async {
        await firestore
            .doc('users/u2/jp_goals/big-g1')
            .set({'kind': 'big', 'id': 'g1'});
        await firestore.doc('users/u2/jp_course/manifest').set({'version': 1});
        expect(await store().isOnboarded(), isFalse);
      });
    });
  });

  group('OnboardingGate', () {
    testWidgets('a new account is sent to /onboarding', (tester) async {
      final router = await _pumpGate(tester, (_) async => false);
      await tester.pumpAndSettle();

      expect(_location(router), OnboardingPlaceholderWidget.routePath);
      expect(find.byType(OnboardingPlaceholderWidget), findsOneWidget);
      expect(find.text('Today stand-in'), findsNothing);
    });

    testWidgets('an onboarded account opens Today', (tester) async {
      final router = await _pumpGate(tester, (_) async => true);
      await tester.pumpAndSettle();

      expect(_location(router), '/');
      expect(find.text('Today stand-in'), findsOneWidget);
      expect(find.byType(OnboardingPlaceholderWidget), findsNothing);
    });

    testWidgets('the gate asks about the signed-in account', (tester) async {
      final asked = <String>[];
      await _pumpGate(tester, (uid) async {
        asked.add(uid);
        return true;
      }, uid: 'u9');
      await tester.pumpAndSettle();
      expect(asked, ['u9']);
    });

    testWidgets('while the answer is pending, it shows neither screen',
        (tester) async {
      final router = _gateRouter(
          (_) => Future<bool>.delayed(const Duration(seconds: 1), () => true));
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pump();

      expect(find.text('Today stand-in'), findsNothing);
      expect(find.byType(OnboardingPlaceholderWidget), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Today stand-in'), findsOneWidget);
    });

    testWidgets('a failed read is reported and opens Today', (tester) async {
      final caught = CaughtCapture();
      final router = await _pumpGate(
          tester, (_) async => throw StateError('firestore: unavailable'));
      await tester.pumpAndSettle();

      expect(_location(router), '/');
      expect(find.text('Today stand-in'), findsOneWidget);
      expect(caught.stop().map((r) => r.reason), [kOnboardingGateReadFailed]);
    });

    testWidgets('an onboarded account is asked once, not on every rebuild',
        (tester) async {
      var asks = 0;
      Future<bool> check(String _) async {
        asks++;
        return true;
      }

      await _pumpGate(tester, check);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await _pumpGate(tester, check);

      expect(find.text('Today stand-in'), findsOneWidget,
          reason: 'a known onboarded account shows Today on the first frame');
      expect(asks, 1);
    });

    testWidgets('an account not yet onboarded is asked again next time',
        (tester) async {
      var asks = 0;
      Future<bool> check(String _) async {
        asks++;
        return false;
      }

      await _pumpGate(tester, check);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await _pumpGate(tester, check);
      await tester.pumpAndSettle();

      expect(asks, 2);
    });

    testWidgets('a new account and its own uid', (tester) async {
      final firestore = FakeFirebaseFirestore();
      await firestore
          .doc('users/u1/jp_profile/onboarding')
          .set({'step': kOnboardingStepMaterial, 'done': false});
      final router = await _pumpGate(
          tester,
          (uid) =>
              OnboardingStore(firestore: firestore, uid: uid).isOnboarded());
      await tester.pumpAndSettle();
      expect(_location(router), OnboardingPlaceholderWidget.routePath);
    });
  });

  group('the onboarding placeholder', () {
    testWidgets('is a Quiet Room screen with no kana or exam name',
        (tester) async {
      await tester
          .pumpWidget(const MaterialApp(home: OnboardingPlaceholderWidget()));
      await tester.pump();

      final texts = [
        for (final t in tester.widgetList<Text>(find.byType(Text)))
          t.data ?? t.textSpan?.toPlainText() ?? ''
      ].join(' ');
      expect(texts, isNotEmpty);
      expect(texts.toLowerCase(), isNot(contains('kana')));
      expect(texts, isNot(matches(RegExp(r'\bN[1-5]\b|JLPT'))));
    });
  });

  group('the app router', () {
    GoRouter appRouter() {
      final app = AppStateNotifier.instance;
      app.user = _User('u1');
      app.showSplashImage = false;
      addTearDown(() {
        app.user = null;
        app.showSplashImage = true;
      });
      final router = createRouter(app);
      addTearDown(router.dispose);
      return router;
    }

    Widget routeScreen(WidgetTester tester, GoRouter router, String location) {
      final list = router.configuration.findMatch(location);
      expect(list.error, isNull, reason: '$location is a registered route');
      final m = list.matches.single;
      final state = router.routerDelegate.builder.buildState(list, m);
      final context = tester.element(find.byType(SizedBox));
      final page = (m.route as GoRoute).pageBuilder!(context, state);
      final child = page is MaterialPage
          ? page.child
          : (page as CustomTransitionPage).child;
      return (child as PushNotificationsHandler).child;
    }

    testWidgets('signed in, / and /homePage open the gate in front of Today',
        (tester) async {
      final router = appRouter();
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      for (final location in ['/', '/homePage']) {
        final screen = routeScreen(tester, router, location);
        expect(screen, isA<OnboardingGate>(), reason: location);
        final gate = screen as OnboardingGate;
        expect(gate.uid, 'u1', reason: location);
        expect(gate.child, isA<QuietRoomTodayWidget>(), reason: location);
      }
    });

    testWidgets('/onboarding builds the one-screen start (Tasks 14 and 13)',
        (tester) async {
      final router = appRouter();
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(routeScreen(tester, router, '/onboarding'),
          isA<FirebaseOnboardingWidget>());
      expect(OnboardingWidget.routeName, OnboardingPlaceholderWidget.routeName);
      expect(router.namedLocation(OnboardingPlaceholderWidget.routeName),
          '/onboarding');
    });
  });

  group('the old onboarding is retired', () {
    test('no Dart file under lib/ reads or writes showOnboard', () {
      final hits = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.readAsStringSync().contains('showOnboard')) hits.add(f.path);
      }
      expect(hits, isEmpty);
    });

    test('the generated onboarding page is gone', () {
      expect(
          Directory('lib/components/pages/onboarding').existsSync(), isFalse);
    });
  });
}
