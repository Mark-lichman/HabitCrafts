// Delete Account (End state 2, #385, plan 2026-12-11 Task 2).
//
// The order is: confirm, re-authenticate when the sign-in is older than five
// minutes (on the phone this device's ID token authTime, on the web the
// account's lastSignInTime, plan Task 17, #410), delete the Auth user, then
// forget the local record and open the launch screen. The server cascade
// deletes the data, so the app deletes no Firestore document itself. On any
// failure nothing is deleted, the learner stays signed in and the page says
// why.
//
// Firebase is faked through the manager's constructor seams, as in
// test/web_auth_test.dart.
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/auth/firebase_auth/firebase_auth_manager.dart';
import 'package:habit_craft/quiet_room/delete_account.dart';
import 'package:habit_craft/quiet_room/report_caught.dart';

final _now = DateTime.utc(2026, 12, 11, 12);

class _Meta extends UserMetadata {
  _Meta(DateTime? lastSignIn) : super(0, lastSignIn?.millisecondsSinceEpoch);
}

class _Info extends UserInfo {
  _Info(String providerId)
      : super.fromJson({
          'uid': 'p-$providerId',
          'isAnonymous': false,
          'isEmailVerified': true,
          'providerId': providerId,
        });
}

class _FakeCredential implements UserCredential {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeToken implements IdTokenResult {
  _FakeToken(this.authTime);

  @override
  final DateTime? authTime;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records each call the manager makes on the user, in order.
///
/// [lastSignIn] is the account-wide `metadata.lastSignInTime`. [tokenAuthTime]
/// is this device's ID token `authTime`, and it defaults to [lastSignIn]. Token
/// reads are counted in [tokenReads], not in [calls].
class _FakeUser implements User {
  _FakeUser({
    this.lastSignIn,
    DateTime? tokenAuthTime,
    bool tokenAuthTimeUnknown = false,
    this.tokenError,
    this.providers = const ['password'],
    this.isAnonymous = false,
    this.reauthError,
    this.deleteError,
  }) : tokenAuthTime =
            tokenAuthTimeUnknown ? null : (tokenAuthTime ?? lastSignIn);

  final DateTime? lastSignIn;
  final DateTime? tokenAuthTime;
  final Object? tokenError;
  final List<String> providers;
  final FirebaseAuthException? reauthError;
  final FirebaseAuthException? deleteError;
  final calls = <String>[];
  var tokenReads = 0;
  AuthCredential? credential;
  AuthProvider? provider;

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    tokenReads++;
    if (tokenError != null) throw tokenError!;
    return _FakeToken(tokenAuthTime);
  }

  @override
  final bool isAnonymous;
  @override
  String get uid => 'learner-uid';
  @override
  String? get email => 'learner@example.com';
  @override
  UserMetadata get metadata => _Meta(lastSignIn);
  @override
  List<UserInfo> get providerData => [for (final p in providers) _Info(p)];

  UserCredential _reauth() {
    if (reauthError != null) throw reauthError!;
    return _FakeCredential();
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(
      AuthCredential credential) async {
    calls.add('reauth:credential:${credential.providerId}');
    this.credential = credential;
    return _reauth();
  }

  @override
  Future<UserCredential> reauthenticateWithPopup(AuthProvider provider) async {
    calls.add('reauth:popup:${provider.providerId}');
    this.provider = provider;
    return _reauth();
  }

  @override
  Future<UserCredential> reauthenticateWithProvider(
      AuthProvider provider) async {
    calls.add('reauth:provider:${provider.providerId}');
    this.provider = provider;
    return _reauth();
  }

  @override
  Future<void> delete() async {
    calls.add('delete');
    if (deleteError != null) throw deleteError!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements FirebaseAuth {
  _FakeAuth(this.current);

  final User? current;

  @override
  User? get currentUser => current;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FirebaseAuthManager _manager(
  _FakeUser? user, {
  bool isWeb = false,
  Future<AuthCredential?> Function()? googleCredential,
  List<String>? events,
}) =>
    FirebaseAuthManager(
      auth: () => _FakeAuth(user),
      createUser: (_) async {},
      logAuthEvent: (_, __) {},
      logEvent: (name) => events?.add(name),
      isWeb: isWeb,
      now: () => _now,
      googleCredential: googleCredential ??
          () async => fail('the Google account picker must not open'),
    );

Future<String?> _noPassword() async =>
    fail('the password dialog must not open');

void main() {
  group('the manager re-authenticates before it deletes', () {
    test('a sign-in under five minutes old deletes with no re-authentication',
        () async {
      final user =
          _FakeUser(lastSignIn: _now.subtract(const Duration(minutes: 4)));
      final events = <String>[];

      final result = await _manager(user, events: events)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.calls, ['delete']);
      expect(events, ['DELETE_USER']);
    });

    test('an older password sign-in asks for the password, then deletes',
        () async {
      final user =
          _FakeUser(lastSignIn: _now.subtract(const Duration(minutes: 6)));
      var asked = 0;

      final result = await _manager(user).deleteUser(_FakeContext(),
          askPassword: () async {
        asked++;
        return 'secret';
      });

      expect(result.deleted, isTrue);
      expect(asked, 1);
      expect(user.calls, ['reauth:credential:password', 'delete']);
      final credential = user.credential as EmailAuthCredential;
      expect(credential.email, 'learner@example.com');
      expect(credential.password, 'secret');
    });

    test('an unknown last sign-in time counts as old', () async {
      final user = _FakeUser(lastSignIn: null);

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => 'secret');

      expect(result.deleted, isTrue);
      expect(user.calls, ['reauth:credential:password', 'delete']);
    });

    test('a closed password dialog deletes nothing', () async {
      final user =
          _FakeUser(lastSignIn: _now.subtract(const Duration(hours: 2)));

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => null);

      expect(result.deleted, isFalse);
      expect(result.cancelled, isTrue);
      expect(result.message, kDeleteCancelled);
      expect(user.calls, isEmpty);
    });

    test('a wrong password deletes nothing and says so', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(hours: 2)),
        reauthError: FirebaseAuthException(code: 'invalid-credential'),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => 'wrong');

      expect(result.deleted, isFalse);
      expect(result.message, kDeleteWrongPassword);
      expect(user.calls, ['reauth:credential:password']);
    });

    test('an older Google sign-in on the web opens the Google popup first',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['google.com'],
      );

      // Nothing past the first await has run yet, so the popup is recorded
      // only if it opens with no await ahead of it, inside the user's tap.
      final pending = _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);
      expect(user.calls, ['reauth:popup:google.com']);
      final result = await pending;

      expect(result.deleted, isTrue);
      expect(user.provider, isA<GoogleAuthProvider>());
      expect(user.calls, ['reauth:popup:google.com', 'delete']);
    });

    test('an older Google sign-in on the phone uses the Google account picker',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['google.com'],
      );
      final picked = GoogleAuthProvider.credential(idToken: 'id-token');

      final result = await _manager(user, googleCredential: () async => picked)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.credential, same(picked));
      expect(user.calls, ['reauth:credential:google.com', 'delete']);
    });

    test('a closed Google account picker deletes nothing', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['google.com'],
      );

      final result = await _manager(user, googleCredential: () async => null)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.cancelled, isTrue);
      expect(user.calls, isEmpty);
    });

    test('an older Apple sign-in re-authenticates with Apple on the phone',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['apple.com'],
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.calls, ['reauth:provider:apple.com', 'delete']);
    });

    test('an older Apple sign-in on the web opens the Apple popup', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['apple.com'],
      );

      final result = await _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.calls, ['reauth:popup:apple.com', 'delete']);
    });

    test('a closed popup deletes nothing', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['google.com'],
        reauthError: FirebaseAuthException(code: 'popup-closed-by-user'),
      );

      final result = await _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.cancelled, isTrue);
      expect(user.calls, ['reauth:popup:google.com']);
    });

    test('a different Google account deletes nothing and says so', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['google.com'],
        reauthError: FirebaseAuthException(code: 'user-mismatch'),
      );

      final result = await _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isFalse);
      expect(result.message, kDeleteOtherAccount);
      expect(user.calls, ['reauth:popup:google.com']);
    });

    test('an account with no supported provider asks to sign in again',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 3)),
        providers: ['phone'],
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isFalse);
      expect(result.message, kDeleteSignInAgain);
      expect(user.calls, isEmpty);
    });

    test('a failed Auth delete returns the reason instead of returning quietly',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        deleteError: FirebaseAuthException(code: 'requires-recent-login'),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isFalse);
      expect(result.message, kDeleteSignInAgain);
    });

    test('a network failure says nothing was deleted', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        deleteError: FirebaseAuthException(code: 'network-request-failed'),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isFalse);
      expect(result.message, kDeleteOffline);
    });

    test('an unknown Auth error still names itself', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        deleteError: FirebaseAuthException(code: 'internal-error'),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isFalse);
      expect(result.message, contains('internal-error'));
      expect(result.message, contains('Nothing was deleted'));
    });

    test('no signed-in account deletes nothing', () async {
      final result = await _manager(null)
          .deleteUser(_FakeContext(), askPassword: _noPassword);
      expect(result.deleted, isFalse);
      expect(result.message, kDeleteNotSignedIn);

      final anon = _FakeUser(isAnonymous: true, lastSignIn: _now);
      final anonResult = await _manager(anon)
          .deleteUser(_FakeContext(), askPassword: _noPassword);
      expect(anonResult.deleted, isFalse);
      expect(anon.calls, isEmpty);
    });
  });

  // Ruling A (2026-12-12): the phone reads this device's ID token authTime,
  // because metadata.lastSignInTime is the account-wide last sign-in. The web
  // keeps lastSignInTime, so no await comes before the re-auth popup.
  group('the recency check reads the right sign-in time', () {
    test(
        'on the phone a stale token time re-authenticates, '
        'though another device signed in a minute ago', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        tokenAuthTime: _now.subtract(const Duration(days: 2)),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => 'secret');

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 1);
      expect(user.calls, ['reauth:credential:password', 'delete']);
    });

    test(
        'on the phone a fresh token time deletes with no re-authentication, '
        'though the account-wide time is old', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 2)),
        tokenAuthTime: _now.subtract(const Duration(minutes: 2)),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 1);
      expect(user.calls, ['delete']);
    });

    test('on the phone an unknown token time re-authenticates', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        tokenAuthTimeUnknown: true,
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => 'secret');

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 1);
      expect(user.calls, ['reauth:credential:password', 'delete']);
    });

    test('on the phone a failed token read re-authenticates', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        tokenError: FirebaseAuthException(code: 'network-request-failed'),
      );

      final result = await _manager(user)
          .deleteUser(_FakeContext(), askPassword: () async => 'secret');

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 1);
      expect(user.calls, ['reauth:credential:password', 'delete']);
    });

    test(
        'on the web the popup opens before any token read, '
        'though this token is fresh', () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(days: 2)),
        tokenAuthTime: _now.subtract(const Duration(minutes: 1)),
        providers: ['google.com'],
      );

      // Assert before the first await: the popup must already be open.
      final pending = _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);
      expect(user.calls, ['reauth:popup:google.com']);
      expect(user.tokenReads, 0);
      final result = await pending;

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 0);
      expect(user.calls, ['reauth:popup:google.com', 'delete']);
    });

    test('on the web a recent account-wide sign-in deletes with no token read',
        () async {
      final user = _FakeUser(
        lastSignIn: _now.subtract(const Duration(minutes: 1)),
        tokenAuthTime: _now.subtract(const Duration(days: 2)),
        providers: ['google.com'],
      );

      final result = await _manager(user, isWeb: true)
          .deleteUser(_FakeContext(), askPassword: _noPassword);

      expect(result.deleted, isTrue);
      expect(user.tokenReads, 0);
      expect(user.calls, ['delete']);
    });
  });

  group('the page flow', () {
    final reasons = <String>[];
    setUp(() {
      reasons.clear();
      debugIsWebOverride = false;
      debugCrashRecorderOverride =
          (error, stack, {required String reason, required bool fatal}) async {
        reasons.add(reason);
      };
    });
    tearDown(() {
      debugIsWebOverride = null;
      debugCrashRecorderOverride = null;
    });

    Future<BuildContext> pumpPage(WidgetTester tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })),
      ));
      return ctx;
    }

    testWidgets('a failed delete shows why, forgets nothing and stays',
        (tester) async {
      final ctx = await pumpPage(tester);
      final log = <String>[];

      final left = await runDeleteAccount(
        ctx,
        deleteUser: () async {
          log.add('deleteUser');
          return const DeleteUserResult.failed(kDeleteOffline);
        },
        forget: () async => log.add('forget'),
        openLaunch: () => log.add('launch'),
      );
      await tester.pump();

      expect(left, isFalse);
      expect(log, ['deleteUser']);
      expect(find.text(kDeleteOffline), findsOneWidget);
    });

    testWidgets('a cancelled re-authentication says the account stays',
        (tester) async {
      final ctx = await pumpPage(tester);
      final log = <String>[];

      final left = await runDeleteAccount(
        ctx,
        deleteUser: () async => DeleteUserResult.cancelledResult,
        forget: () async => log.add('forget'),
        openLaunch: () => log.add('launch'),
      );
      await tester.pump();

      expect(left, isFalse);
      expect(log, isEmpty);
      expect(find.text(kDeleteCancelled), findsOneWidget);
    });

    testWidgets('a thrown error is reported and shown, and nothing else runs',
        (tester) async {
      final ctx = await pumpPage(tester);
      final log = <String>[];

      final left = await runDeleteAccount(
        ctx,
        deleteUser: () async => throw StateError('boom'),
        forget: () async => log.add('forget'),
        openLaunch: () => log.add('launch'),
      );
      await tester.pump();

      expect(left, isFalse);
      expect(log, isEmpty);
      expect(reasons, ['deleting an account']);
      expect(find.text(kDeleteFailed), findsOneWidget);
    });

    testWidgets('a deleted account forgets the local record, then opens launch',
        (tester) async {
      final ctx = await pumpPage(tester);
      final log = <String>[];

      final left = await runDeleteAccount(
        ctx,
        deleteUser: () async {
          log.add('deleteUser');
          return DeleteUserResult.deletedResult;
        },
        forget: () async => log.add('forget'),
        openLaunch: () => log.add('launch'),
      );

      expect(left, isTrue);
      expect(log, ['deleteUser', 'forget', 'launch']);
      expect(reasons, isEmpty);
    });

    testWidgets('a failed forget is reported and launch still opens',
        (tester) async {
      final ctx = await pumpPage(tester);
      final log = <String>[];

      final left = await runDeleteAccount(
        ctx,
        deleteUser: () async => DeleteUserResult.deletedResult,
        forget: () async => throw StateError('store'),
        openLaunch: () => log.add('launch'),
      );

      expect(left, isTrue);
      expect(log, ['launch']);
      expect(reasons, ['forgetting a deleted account']);
    });
  });

  test(
      'the profile page deletes no Firestore data and runs the Auth delete '
      'before the local forget', () {
    final source =
        File('lib/components/pages/profile_page/profile_page_widget.dart')
            .readAsStringSync();
    expect(source, isNot(contains('deleteAccountData(')));
    final run = source.indexOf('runDeleteAccount(');
    final delete = source.indexOf('authManager.deleteUser(');
    final forget = source.indexOf('JpSyncHost.instance.forget');
    final launch = source.indexOf('InitialPageWidget.routeName', run);
    expect(run, greaterThan(0));
    expect(
        [run < delete, delete < forget, forget < launch], everyElement(isTrue));
    expect(source, contains('askDeletePassword('));
  });

  test(
      'sign-out runs from You and Delete Account from the profile page, so each '
      'has one home (navigation plan Task 11)', () {
    final profile =
        File('lib/components/pages/profile_page/profile_page_widget.dart')
            .readAsStringSync();
    final you = File('lib/quiet_room/you_widget.dart').readAsStringSync();
    expect(you, contains('JpSyncHost.instance.signOut'));
    expect(you, isNot(contains('runDeleteAccount(')));
    expect(profile, isNot(contains('JpSyncHost.instance.signOut(')));
    expect(profile, contains('JpSyncHost.instance.forget()'));
    // The launch screen opens once on the profile page: after a deleted account.
    final launch = profile.indexOf('InitialPageWidget.routeName');
    expect(launch, greaterThan(profile.indexOf('runDeleteAccount(')));
    expect(profile.indexOf('InitialPageWidget.routeName', launch + 1), -1);
  });
}

/// The manager no longer reads the context, so any value serves.
class _FakeContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
