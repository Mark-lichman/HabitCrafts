import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../auth_manager.dart';
import '../base_auth_user_provider.dart';
import '../../flutter_flow/flutter_flow_util.dart';

import '/backend/backend.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:stream_transform/stream_transform.dart';
import '/quiet_room/delete_account.dart';
import 'anonymous_auth.dart';
import 'apple_auth.dart';
import 'firebase_user_provider.dart';
import 'google_auth.dart';
import 'jwt_token_auth.dart';
import 'github_auth.dart';

export '../base_auth_user_provider.dart';

class FirebasePhoneAuthManager extends ChangeNotifier {
  bool? _triggerOnCodeSent;
  FirebaseAuthException? phoneAuthError;
  // Set when using phone verification (after phone number is provided).
  String? phoneAuthVerificationCode;
  // Set when using phone sign in in web mode (ignored otherwise).
  ConfirmationResult? webPhoneAuthConfirmationResult;
  // Used for handling verification codes for phone sign in.
  void Function(BuildContext)? _onCodeSent;

  bool get triggerOnCodeSent => _triggerOnCodeSent ?? false;
  set triggerOnCodeSent(bool val) => _triggerOnCodeSent = val;

  void Function(BuildContext) get onCodeSent =>
      _onCodeSent == null ? (_) {} : _onCodeSent!;
  set onCodeSent(void Function(BuildContext) func) => _onCodeSent = func;

  void update(VoidCallback callback) {
    callback();
    notifyListeners();
  }
}

class FirebaseAuthManager extends AuthManager
    with
        EmailSignInManager,
        GoogleSignInManager,
        AppleSignInManager,
        AnonymousSignInManager,
        JwtSignInManager,
        GithubSignInManager,
        PhoneSignInManager {
  /// Every argument is a test seam. The defaults are the live Firebase
  /// instance, the `users/{uid}` profile create, analytics, the platform, the
  /// clock and the phone's Google account picker.
  FirebaseAuthManager({
    FirebaseAuth Function()? auth,
    Future Function(User user) createUser = maybeCreateUser,
    void Function(User? user, String method) logAuthEvent =
        logFirebaseAuthEvent,
    void Function(String name) logEvent = logFirebaseEvent,
    bool isWeb = kIsWeb,
    DateTime Function() now = DateTime.now,
    Future<AuthCredential?> Function() googleCredential = googleAuthCredential,
  })  : _authOf = auth ?? _liveAuth,
        _createUser = createUser,
        _logAuthEvent = logAuthEvent,
        _logEvent = logEvent,
        _isWeb = isWeb,
        _now = now,
        _googleCredential = googleCredential;

  static FirebaseAuth _liveAuth() => FirebaseAuth.instance;

  final FirebaseAuth Function() _authOf;
  final Future Function(User user) _createUser;
  final void Function(User? user, String method) _logAuthEvent;
  final void Function(String name) _logEvent;
  final bool _isWeb;
  final DateTime Function() _now;
  final Future<AuthCredential?> Function() _googleCredential;

  /// An Auth delete needs a sign-in younger than this, so an older one
  /// re-authenticates first.
  static const Duration recentSignIn = Duration(minutes: 5);

  FirebaseAuth get _auth => _authOf();

  // Set when using phone verification (after phone number is provided).
  String? _phoneAuthVerificationCode;
  // Set when using phone sign in in web mode (ignored otherwise).
  ConfirmationResult? _webPhoneAuthConfirmationResult;
  FirebasePhoneAuthManager phoneAuthManager = FirebasePhoneAuthManager();

  @override
  Future signOut() {
    _logEvent("SIGN_OUT");
    return _auth.signOut();
  }

  /// Deletes the signed-in Auth user, and returns how the attempt ended.
  ///
  /// A sign-in older than [recentSignIn] re-authenticates first: the password
  /// through [askPassword], or the same Google or Apple provider. The server
  /// trigger `deleteAllUserData` then deletes the account's data. Any result
  /// other than [DeleteUserResult.deleted] means nothing was deleted and the
  /// learner is still signed in. The method shows nothing itself, because the
  /// page checks the result. An error that is not a `FirebaseAuthException`
  /// reaches the caller. [context] is unused and kept for [AuthManager].
  @override
  Future<DeleteUserResult> deleteUser(
    BuildContext context, {
    Future<String?> Function()? askPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return const DeleteUserResult.failed(kDeleteNotSignedIn);
    }
    try {
      final recent =
          _isWeb ? _signedInRecentlyWeb(user) : await _signedInRecently(user);
      if (!recent) {
        final reauthenticated = await _reauthenticate(user, askPassword);
        if (reauthenticated == null) {
          return const DeleteUserResult.failed(kDeleteSignInAgain);
        }
        if (!reauthenticated) return DeleteUserResult.cancelledResult;
      }
      _logEvent('DELETE_USER');
      await user.delete();
      return DeleteUserResult.deletedResult;
    } on FirebaseAuthException catch (e) {
      final message = deleteFailureMessage(e.code, e.message);
      return message == null
          ? DeleteUserResult.cancelledResult
          : DeleteUserResult.failed(message);
    }
  }

  bool _isRecent(DateTime? signIn) =>
      signIn != null && _now().difference(signIn) < recentSignIn;

  /// On the phone the check reads this device's ID token `authTime`. The
  /// account-wide `metadata.lastSignInTime` also moves when another device
  /// signs in, and then `user.delete` throws `requires-recent-login`. A token
  /// read that throws counts as not recent, so the learner re-authenticates.
  Future<bool> _signedInRecently(User user) async {
    try {
      return _isRecent((await user.getIdTokenResult()).authTime);
    } catch (_) {
      return false;
    }
  }

  /// On the web the check reads `metadata.lastSignInTime` with no `await`, so
  /// the re-auth popup still opens inside the learner's tap. A recent sign-in
  /// on another device can skip re-auth here, and the delete then fails safe
  /// with [kDeleteSignInAgain].
  bool _signedInRecentlyWeb(User user) =>
      _isRecent(user.metadata.lastSignInTime);

  /// Re-authenticates [user] with the first provider it signed in with that
  /// the app supports. Returns true when it did, false when the learner
  /// cancelled, and null when no supported provider is linked. On the web the
  /// popup opens with no `await` ahead of it, so it stays inside the tap.
  Future<bool?> _reauthenticate(
    User user,
    Future<String?> Function()? askPassword,
  ) async {
    for (final info in user.providerData) {
      switch (info.providerId) {
        case 'password':
          final email = user.email;
          if (email == null || askPassword == null) continue;
          final password = await askPassword();
          if (password == null || password.isEmpty) return false;
          await user.reauthenticateWithCredential(
              EmailAuthProvider.credential(email: email, password: password));
          return true;
        case 'google.com':
          if (_isWeb) {
            await user.reauthenticateWithPopup(GoogleAuthProvider());
            return true;
          }
          final credential = await _googleCredential();
          if (credential == null) return false;
          await user.reauthenticateWithCredential(credential);
          return true;
        case 'apple.com':
          if (_isWeb) {
            await user.reauthenticateWithPopup(OAuthProvider('apple.com')
              ..addScope('email')
              ..addScope('name'));
          } else {
            await user.reauthenticateWithProvider(AppleAuthProvider());
          }
          return true;
      }
    }
    return null;
  }

  @override
  Future updateEmail({
    required String email,
    required BuildContext context,
  }) async {
    try {
      if (!loggedIn) {
        print('Error: update email attempted with no logged in user!');
        return;
      }
      await currentUser?.updateEmail(email);
      await updateUserDocument(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Too long since most recent sign in. Sign in again before updating your email.')),
        );
      }
    }
  }

  @override
  Future updatePassword({
    required String newPassword,
    required BuildContext context,
  }) async {
    try {
      if (!loggedIn) {
        print('Error: update password attempted with no logged in user!');
        return;
      }
      await currentUser?.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.message!}')),
        );
      }
    }
  }

  @override
  Future resetPassword({
    required String email,
    required BuildContext context,
  }) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.message ?? e.code}')),
      );
      return null;
    }
    if (!context.mounted) return null;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Password reset email sent')),
    );
  }

  @override
  Future<BaseAuthUser?> signInWithEmail(
    BuildContext context,
    String email,
    String password,
  ) =>
      _signInOrCreateAccount(
        context,
        () => _auth.signInWithEmailAndPassword(
            email: email.trim(), password: password),
        'EMAIL',
      );

  @override
  Future<BaseAuthUser?> createAccountWithEmail(
    BuildContext context,
    String email,
    String password,
  ) =>
      _signInOrCreateAccount(
        context,
        () => _auth.createUserWithEmailAndPassword(
            email: email.trim(), password: password),
        'EMAIL',
      );

  @override
  Future<BaseAuthUser?> signInAnonymously(
    BuildContext context,
  ) =>
      _signInOrCreateAccount(context, anonymousSignInFunc, 'ANONYMOUS');

  @override
  Future<BaseAuthUser?> signInWithApple(BuildContext context) =>
      _signInOrCreateAccount(context, appleSignIn, 'APPLE');

  @override
  Future<BaseAuthUser?> signInWithGoogle(BuildContext context) =>
      _signInOrCreateAccount(
        context,
        () => googleSignInFunc(auth: _auth, isWeb: _isWeb),
        'GOOGLE',
      );

  @override
  Future<BaseAuthUser?> signInWithGithub(BuildContext context) =>
      _signInOrCreateAccount(context, githubSignInFunc, 'GITHUB');

  @override
  Future<BaseAuthUser?> signInWithJwtToken(
    BuildContext context,
    String jwtToken,
  ) =>
      _signInOrCreateAccount(context, () => jwtTokenSignIn(jwtToken), 'JWT');

  void handlePhoneAuthStateChanges(BuildContext context) {
    phoneAuthManager.addListener(() {
      if (!context.mounted) {
        return;
      }

      if (phoneAuthManager.triggerOnCodeSent) {
        phoneAuthManager.onCodeSent(context);
        phoneAuthManager
            .update(() => phoneAuthManager.triggerOnCodeSent = false);
      } else if (phoneAuthManager.phoneAuthError != null) {
        final e = phoneAuthManager.phoneAuthError!;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: ${e.message!}'),
        ));
        phoneAuthManager.update(() => phoneAuthManager.phoneAuthError = null);
      }
    });
  }

  @override
  Future beginPhoneAuth({
    required BuildContext context,
    required String phoneNumber,
    required void Function(BuildContext) onCodeSent,
  }) async {
    phoneAuthManager.update(() => phoneAuthManager.onCodeSent = onCodeSent);
    if (kIsWeb) {
      phoneAuthManager.webPhoneAuthConfirmationResult =
          await FirebaseAuth.instance.signInWithPhoneNumber(phoneNumber);
      phoneAuthManager.update(() => phoneAuthManager.triggerOnCodeSent = true);
      return;
    }
    final completer = Completer<bool>();
    // If you'd like auto-verification, without the user having to enter the SMS
    // code manually. Follow these instructions:
    // * For Android: https://firebase.google.com/docs/auth/android/phone-auth?authuser=0#enable-app-verification (SafetyNet set up)
    // * For iOS: https://firebase.google.com/docs/auth/ios/phone-auth?authuser=0#start-receiving-silent-notifications
    // * Finally modify verificationCompleted below as instructed.
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout:
          Duration(seconds: 0), // Skips Android's default auto-verification
      verificationCompleted: (phoneAuthCredential) async {
        await FirebaseAuth.instance.signInWithCredential(phoneAuthCredential);
        phoneAuthManager.update(() {
          phoneAuthManager.triggerOnCodeSent = false;
          phoneAuthManager.phoneAuthError = null;
        });
        // If you've implemented auto-verification, navigate to home page or
        // onboarding page here manually. Uncomment the lines below and replace
        // DestinationPage() with the desired widget.
        // await Navigator.push(
        //   context,
        //   MaterialPageRoute(builder: (_) => DestinationPage()),
        // );
      },
      verificationFailed: (e) {
        phoneAuthManager.update(() {
          phoneAuthManager.triggerOnCodeSent = false;
          phoneAuthManager.phoneAuthError = e;
        });
        completer.complete(false);
      },
      codeSent: (verificationId, _) {
        phoneAuthManager.update(() {
          phoneAuthManager.phoneAuthVerificationCode = verificationId;
          phoneAuthManager.triggerOnCodeSent = true;
          phoneAuthManager.phoneAuthError = null;
        });
        completer.complete(true);
      },
      codeAutoRetrievalTimeout: (_) {},
    );

    return completer.future;
  }

  @override
  Future verifySmsCode({
    required BuildContext context,
    required String smsCode,
  }) {
    if (kIsWeb) {
      return _signInOrCreateAccount(
        context,
        () => phoneAuthManager.webPhoneAuthConfirmationResult!.confirm(smsCode),
        'PHONE',
      );
    } else {
      final authCredential = PhoneAuthProvider.credential(
        verificationId: phoneAuthManager.phoneAuthVerificationCode!,
        smsCode: smsCode,
      );
      return _signInOrCreateAccount(
        context,
        () => FirebaseAuth.instance.signInWithCredential(authCredential),
        'PHONE',
      );
    }
  }

  /// Tries to sign in or create an account using Firebase Auth.
  /// Returns the User object if sign in was successful.
  ///
  /// [signInFunc] runs before any `await`, so a web popup still opens inside
  /// the user's tap. A sign-in replaces an anonymous speaking-drill user and
  /// never links onto it, so the uid is the account's own uid (PIN-9).
  Future<BaseAuthUser?> _signInOrCreateAccount(
    BuildContext context,
    Future<UserCredential?> Function() signInFunc,
    String authProvider,
  ) async {
    try {
      final userCredential = await signInFunc();
      _logAuthEvent(userCredential?.user, authProvider);
      if (userCredential?.user != null) {
        await _createUser(userCredential!.user!);
        await _keepWebSession();
      }
      return userCredential == null
          ? null
          : HabitCraftFirebaseUser.fromUserCredential(userCredential);
    } on FirebaseAuthException catch (e) {
      // The user closed the popup or opened a second one: nothing to report.
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return null;
      }
      final errorMsg = switch (e.code) {
        'email-already-in-use' =>
          'Error: The email is already in use by a different account',
        'INVALID_LOGIN_CREDENTIALS' =>
          'Error: The supplied auth credential is incorrect, malformed or has expired',
        'popup-blocked' =>
          'The browser blocked the sign-in window. Allow pop-ups for this site, then try again.',
        'account-exists-with-different-credential' =>
          'This email already signs in another way. Use that sign-in method.',
        _ => 'Error: ${e.message ?? e.code}',
      };
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMsg)),
      );
      return null;
    }
  }

  /// Keeps a web session in IndexedDB, so it survives a reload and a closed
  /// tab. This is the web SDK's default too; the call pins it. It runs after
  /// the sign-in, never before, because an `await` ahead of a popup gets the
  /// popup blocked. A failure here leaves the user signed in for this tab.
  Future<void> _keepWebSession() async {
    if (!_isWeb) return;
    try {
      await _auth.setPersistence(Persistence.INDEXED_DB);
    } catch (_) {}
  }
}
