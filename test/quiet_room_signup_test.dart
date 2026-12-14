// The Quiet Room sign-up page and the login's link to it (onboarding plan, Task 1, End state 1,
// #386 and #387). The login shows "New here? Create an account" on every platform, and the link
// opens the sign-up page. Email, Google and Apple each run the same account setup: the group
// search row. The email sign-up also saves the name. The onboard flag the setup once set is
// retired (Task 9): the start gate reads the account's onboarding document instead.
//
// Firebase is faked through `QuietRoomAuthEntry` and `AccountSetup`, the screens' test seams.
// The screens sit in a small GoRouter with the app's route names, so `goNamed` and `pushNamed`
// reach a real route. The `/signupPage` test reads the app's own router, as
// signed_out_start_test.dart does.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:habit_craft/auth/base_auth_user_provider.dart';
import 'package:habit_craft/backend/push_notifications/push_notifications_handler.dart';
import 'package:habit_craft/components/pages/home_page/home_page_widget.dart';
import 'package:habit_craft/components/pages/quiet_room_auth/quiet_room_login_widget.dart';
import 'package:habit_craft/components/pages/signup_page/signup_page_widget.dart';
import 'package:habit_craft/flutter_flow/nav/nav.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

import 'jp_screen_harness.dart' show holdHttpRequests;

class _User extends BaseAuthUser {
  _User(this.id, {this.name});

  final String id;
  final String? name;

  @override
  bool get loggedIn => true;
  @override
  bool get emailVerified => true;
  @override
  AuthUserInfo get authUserInfo => AuthUserInfo(uid: id, displayName: name);
  @override
  Future? delete() => null;
  @override
  Future? updateEmail(String email) => null;
  @override
  Future? updatePassword(String password) => null;
  @override
  Future? sendEmailVerification() => null;
}

class _SignedOut extends _User {
  _SignedOut() : super('');

  @override
  bool get loggedIn => false;
}

/// Records every sign-in call and every setup run. [user] is what each sign-in returns: null
/// is a failed or cancelled sign-in, which the auth manager has already reported.
class _Fake {
  _Fake({this.user, this.showApple = false});

  BaseAuthUser? user;
  final bool showApple;
  final calls = <String>[];
  final setups = <String>[];

  /// When set, the setup throws this after it records its run, as a failed Firestore write.
  Object? setupError;

  QuietRoomAuthEntry get entry => QuietRoomAuthEntry(
        signInWithEmail: (_, email, password) async {
          calls.add('email:$email');
          return user;
        },
        createAccountWithEmail: (_, email, password) async {
          calls.add('create:$email:$password');
          return user;
        },
        signInWithGoogle: (_) async {
          calls.add('google');
          return user;
        },
        signInWithApple: (_) async {
          calls.add('apple');
          return user;
        },
        setUpAccount: (user, {name}) async {
          setups.add('${user.uid}:${name ?? '-'}');
          final error = setupError;
          if (error != null) throw error;
        },
        showApple: showApple,
      );
}

/// A router with the routes the entry screens name, starting at [initial].
GoRouter _router(_Fake fake, {String initial = '/'}) {
  final router = GoRouter(initialLocation: initial, routes: [
    GoRoute(
        path: '/', builder: (_, __) => QuietRoomLoginWidget(entry: fake.entry)),
    GoRoute(
        name: QuietRoomSignupWidget.routeName,
        path: QuietRoomSignupWidget.routePath,
        builder: (_, __) => QuietRoomSignupWidget(entry: fake.entry)),
    GoRoute(
        name: QuietRoomForgotPasswordWidget.routeName,
        path: QuietRoomForgotPasswordWidget.routePath,
        builder: (_, __) => const QuietRoomForgotPasswordWidget()),
    GoRoute(
        name: HomePageWidget.routeName,
        path: '/homePage',
        builder: (_, __) => const Scaffold(body: Text('Today screen'))),
  ]);
  addTearDown(router.dispose);
  return router;
}

Future<void> _pump(WidgetTester tester, GoRouter router) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

Finder _field(String label) =>
    find.widgetWithText(TextFormField, label, skipOffstage: false);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(holdHttpRequests);

  group('the login links to sign-up', () {
    testWidgets('"New here? Create an account" shows on every platform',
        (tester) async {
      await _pump(tester, _router(_Fake()));

      expect(find.text('New here? Create an account'), findsOneWidget);
    }, variant: TargetPlatformVariant.all());

    testWidgets('the link opens the Quiet Room sign-up page', (tester) async {
      await _pump(tester, _router(_Fake()));

      await _tap(tester, find.text('New here? Create an account'));

      expect(find.byType(QuietRoomSignupWidget), findsOneWidget);
      expect(find.byType(SignupPageWidget), findsNothing);
    });

    testWidgets('the launch screen Sign up opens the Quiet Room page too',
        (tester) async {
      final fake = _Fake();
      final router = GoRouter(initialLocation: '/', routes: [
        GoRoute(path: '/', builder: (_, __) => const QuietRoomLaunchWidget()),
        GoRoute(
            name: QuietRoomSignupWidget.routeName,
            path: QuietRoomSignupWidget.routePath,
            builder: (_, __) => QuietRoomSignupWidget(entry: fake.entry)),
      ]);
      addTearDown(router.dispose);
      await _pump(tester, router);

      await _tap(tester, find.text('Sign up'));

      expect(find.byType(QuietRoomSignupWidget), findsOneWidget);
    });
  });

  group('the sign-up page', () {
    testWidgets('asks for name, email and password, with Google',
        (tester) async {
      await _pump(tester, _router(_Fake(), initial: '/signupPage'));

      expect(_field('Name'), findsOneWidget);
      expect(_field('Email'), findsOneWidget);
      expect(_field('Password'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Apple'), findsNothing);
    });

    testWidgets('shows Apple where the platform offers it', (tester) async {
      await _pump(
          tester, _router(_Fake(showApple: true), initial: '/signupPage'));

      expect(find.text('Continue with Apple'), findsOneWidget);
    });

    testWidgets('Create account makes the account, sets it up, opens Today',
        (tester) async {
      final fake = _Fake(user: _User('new-uid'));
      await _pump(tester, _router(fake, initial: '/signupPage'));

      await tester.enterText(_field('Name'), '  Aiko ');
      await tester.enterText(_field('Email'), ' aiko@example.com ');
      await tester.enterText(_field('Password'), 'secret1');
      await _tap(tester, find.text('Create account'));

      expect(fake.calls, ['create:aiko@example.com:secret1']);
      expect(fake.setups, ['new-uid:Aiko']);
      expect(find.text('Today screen'), findsOneWidget);
    });

    testWidgets('an empty name or a short password creates nothing',
        (tester) async {
      final fake = _Fake(user: _User('new-uid'));
      await _pump(tester, _router(fake, initial: '/signupPage'));

      await tester.enterText(_field('Email'), 'aiko@example.com');
      await tester.enterText(_field('Password'), '123');
      await _tap(tester, find.text('Create account'));

      expect(fake.calls, isEmpty);
      expect(fake.setups, isEmpty);
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Use at least 6 characters.'), findsOneWidget);
    });

    testWidgets('a failed create runs no setup and stays on the page',
        (tester) async {
      final fake = _Fake();
      await _pump(tester, _router(fake, initial: '/signupPage'));

      await tester.enterText(_field('Name'), 'Aiko');
      await tester.enterText(_field('Email'), 'aiko@example.com');
      await tester.enterText(_field('Password'), 'secret1');
      await _tap(tester, find.text('Create account'));

      expect(fake.calls, hasLength(1));
      expect(fake.setups, isEmpty);
      expect(find.byType(QuietRoomSignupWidget), findsOneWidget);
    });

    testWidgets('Google on the sign-up page sets the account up',
        (tester) async {
      final fake = _Fake(user: _User('g-uid', name: 'Aiko G'));
      await _pump(tester, _router(fake, initial: '/signupPage'));

      await _tap(tester, find.text('Continue with Google'));

      expect(fake.calls, ['google']);
      expect(fake.setups, ['g-uid:-']);
      expect(find.text('Today screen'), findsOneWidget);
    });

    testWidgets('Apple on the sign-up page sets the account up',
        (tester) async {
      final fake = _Fake(user: _User('a-uid'), showApple: true);
      await _pump(tester, _router(fake, initial: '/signupPage'));

      await _tap(tester, find.text('Continue with Apple'));

      expect(fake.calls, ['apple']);
      expect(fake.setups, ['a-uid:-']);
      expect(find.text('Today screen'), findsOneWidget);
    });
  });

  group('the login runs the same setup for every sign-in', () {
    testWidgets('Google on the login sets the account up', (tester) async {
      final fake = _Fake(user: _User('g-uid'));
      await _pump(tester, _router(fake));

      await _tap(tester, find.text('Continue with Google'));

      expect(fake.calls, ['google']);
      expect(fake.setups, ['g-uid:-']);
      expect(find.text('Today screen'), findsOneWidget);
    });

    testWidgets('Apple on the login sets the account up', (tester) async {
      final fake = _Fake(user: _User('a-uid'), showApple: true);
      await _pump(tester, _router(fake));

      await _tap(tester, find.text('Continue with Apple'));

      expect(fake.calls, ['apple']);
      expect(fake.setups, ['a-uid:-']);
    });

    testWidgets('a cancelled Google sign-in runs no setup', (tester) async {
      final fake = _Fake();
      await _pump(tester, _router(fake));

      await _tap(tester, find.text('Continue with Google'));

      expect(fake.calls, ['google']);
      expect(fake.setups, isEmpty);
      expect(find.byType(QuietRoomLoginWidget), findsOneWidget);
    });

    testWidgets('email sign-in still sets the account up', (tester) async {
      final fake = _Fake(user: _User('e-uid'));
      await _pump(tester, _router(fake));

      await tester.enterText(_field('Email'), 'mark@example.com');
      await tester.enterText(_field('Password'), 'pw');
      await _tap(tester, find.text('Log in'));

      expect(fake.calls, ['email:mark@example.com']);
      expect(fake.setups, ['e-uid:-']);
      expect(find.text('Today screen'), findsOneWidget);
    });
  });

  // A failed setup must not strand a signed-in user on the entry screen. The setup is
  // best-effort, so each entry path reports the error as non-fatal and still opens Today.
  group('a failed account setup is reported and still opens Today', () {
    final reports = <String>[];

    setUp(() {
      reports.clear();
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required reason, required fatal}) async {
        reports.add('$reason|$error|fatal=$fatal');
      };
    });
    tearDown(() {
      debugCrashRecorderOverride = null;
      debugIsWebOverride = null;
    });

    const expected = [
      'sign-in: account setup failed|Exception: firestore down|fatal=false'
    ];

    Future<void> runPath(WidgetTester tester, String path) async {
      final fake = _Fake(user: _User('x-uid'), showApple: true)
        ..setupError = Exception('firestore down');
      await _pump(
          tester,
          _router(fake,
              initial: path.startsWith('signup') ? '/signupPage' : '/'));

      switch (path) {
        case 'login email':
          await tester.enterText(_field('Email'), 'mark@example.com');
          await tester.enterText(_field('Password'), 'pw');
          await _tap(tester, find.text('Log in'));
        case 'login google':
          await _tap(tester, find.text('Continue with Google'));
        case 'login apple':
          await _tap(tester, find.text('Continue with Apple'));
        case 'signup create':
          await tester.enterText(_field('Name'), 'Aiko');
          await tester.enterText(_field('Email'), 'aiko@example.com');
          await tester.enterText(_field('Password'), 'secret1');
          await _tap(tester, find.text('Create account'));
        case 'signup google':
          await _tap(tester, find.text('Continue with Google'));
      }

      expect(fake.setups, hasLength(1));
      expect(reports, expected);
      expect(tester.takeException(), isNull);
      expect(find.text('Today screen'), findsOneWidget);
    }

    for (final path in [
      'login email',
      'login google',
      'login apple',
      'signup create',
      'signup google',
    ]) {
      testWidgets('on $path', (tester) => runPath(tester, path));
    }
  });

  group('AccountSetup', () {
    late List<String> log;
    late int searchRows;

    AccountSetup setup() => AccountSetup(
          saveName: (uid, name) async => log.add('name:$uid:$name'),
          countSearchRows: (uid) async {
            log.add('count:$uid');
            return searchRows;
          },
          addSearchRow: (uid, term) async => log.add('row:$uid:$term'),
          fallbackName: () => 'Doc Name',
        );

    setUp(() {
      log = [];
      searchRows = 0;
    });

    test('a new email account saves its name and gets a search row named so',
        () async {
      await setup().run(_User('u1'), name: 'Aiko');

      expect(log, ['name:u1:Aiko', 'count:u1', 'row:u1:Aiko']);
    });

    test('a new social account gets a search row under its own name', () async {
      await setup().run(_User('u2', name: 'Aiko G'));

      expect(log, ['count:u2', 'row:u2:Aiko G']);
    });

    test('with no name anywhere, the search row takes the profile name',
        () async {
      await setup().run(_User('u3'));

      expect(log, ['count:u3', 'row:u3:Doc Name']);
    });

    test('an account that has its search row gets no second one', () async {
      searchRows = 1;
      await setup().run(_User('u4', name: 'Aiko'));

      expect(log, ['count:u4']);
    });
  });

  group('the app router', () {
    testWidgets('/signupPage builds the Quiet Room sign-up page',
        (tester) async {
      // A signed-out user with the splash off, so the route builds its screen.
      final app = AppStateNotifier.instance;
      app.user = _SignedOut();
      app.showSplashImage = false;
      addTearDown(() {
        app.user = null;
        app.showSplashImage = true;
      });
      final router = createRouter(app);
      addTearDown(router.dispose);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      final list = router.configuration.findMatch('/signupPage');
      expect(list.error, isNull);
      final m = list.matches.single;
      expect(m.route, isA<GoRoute>());
      expect((m.route as GoRoute).name, QuietRoomSignupWidget.routeName);
      expect(QuietRoomSignupWidget.routeName, SignupPageWidget.routeName,
          reason: 'generated callers keep their route name');
      final state = router.routerDelegate.builder.buildState(list, m);
      final context = tester.element(find.byType(SizedBox));
      final page = (m.route as GoRoute).pageBuilder!(context, state);
      final child = page is MaterialPage
          ? page.child
          : (page as CustomTransitionPage).child;
      expect((child as PushNotificationsHandler).child,
          isA<QuietRoomSignupWidget>());
    });
  });
}
