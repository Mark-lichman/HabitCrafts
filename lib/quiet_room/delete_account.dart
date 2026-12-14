// Delete Account (#385, plan 2026-12-11 Task 2, End state 2).
//
// The order: the page confirms, `FirebaseAuthManager.deleteUser`
// re-authenticates when the sign-in is older than five minutes (on the phone
// this device's token sign-in time, on the web the account's last sign-in),
// then deletes the Auth user. Only then does [runDeleteAccount] forget the local
// study record and open the launch screen. The app deletes no Firestore data:
// the server trigger `deleteAllUserData` (`auth.user().onDelete`) deletes the
// account's data once the Auth user is gone. So a failed step leaves the
// account whole: its data, its login and its sign-in on this device.

import 'package:flutter/material.dart';

import 'report_caught.dart';

const String kDeleteCancelled = 'Your account was not deleted.';
const String kDeleteWrongPassword =
    'That password is not right. Nothing was deleted.';
const String kDeleteOtherAccount =
    'That is a different account. Sign in with the account you want to '
    'delete. Nothing was deleted.';
const String kDeleteSignInAgain =
    'Your last sign-in is too old. Sign out, sign in again, then delete '
    'your account. Nothing was deleted.';
const String kDeleteOffline =
    'No connection. Nothing was deleted. Try again when you are online.';
const String kDeleteTooManyTries =
    'Too many tries. Nothing was deleted. Wait a moment, then try again.';
const String kDeletePopupBlocked =
    'The browser blocked the sign-in window. Allow pop-ups for this site, '
    'then try again. Nothing was deleted.';
const String kDeleteNotSignedIn =
    'You are not signed in, so there is no account to delete.';
const String kDeleteFailed =
    'Could not delete your account. Nothing was deleted. Please try again.';

/// How a Delete Account attempt ended. Only [deleted] means the Auth user is
/// gone. Any other result means nothing was deleted, and [message] says why.
class DeleteUserResult {
  const DeleteUserResult._(this.deleted, this.cancelled, this.message);

  /// The Auth user is deleted.
  static const DeleteUserResult deletedResult =
      DeleteUserResult._(true, false, null);

  /// The learner closed the password dialog, the popup or the account picker.
  static const DeleteUserResult cancelledResult =
      DeleteUserResult._(false, true, kDeleteCancelled);

  /// A step failed. [message] is shown to the learner.
  const DeleteUserResult.failed(String message) : this._(false, false, message);

  final bool deleted;
  final bool cancelled;
  final String? message;
}

/// The message for a `FirebaseAuthException` code from a re-authentication or
/// the Auth delete, or null when the code means the learner cancelled.
String? deleteFailureMessage(String code, String? detail) => switch (code) {
      'popup-closed-by-user' ||
      'cancelled-popup-request' ||
      'web-context-cancelled' ||
      'web-context-canceled' ||
      'canceled' =>
        null,
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' =>
        kDeleteWrongPassword,
      'user-mismatch' => kDeleteOtherAccount,
      'requires-recent-login' || 'user-token-expired' => kDeleteSignInAgain,
      'network-request-failed' => kDeleteOffline,
      'too-many-requests' => kDeleteTooManyTries,
      'popup-blocked' => kDeletePopupBlocked,
      _ => 'Could not delete your account (${detail ?? code}). '
          'Nothing was deleted.',
    };

/// Asks for the account password before an Auth delete. Returns null when the
/// learner cancels or leaves it empty.
Future<String?> askDeletePassword(BuildContext context) async {
  final controller = TextEditingController();
  try {
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm your password'),
        content: TextField(
          key: const ValueKey('delete-account-password'),
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Password'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    return (password == null || password.isEmpty) ? null : password;
  } finally {
    controller.dispose();
  }
}

/// Runs Delete Account after the learner confirmed it.
///
/// [deleteUser] re-authenticates and deletes the Auth user. If it does not
/// return [DeleteUserResult.deleted], or throws, the page shows why and
/// stops: [forget] and [openLaunch] never run, so the learner stays signed in
/// with every record. After the Auth delete, [forget] clears this device's
/// study record and [openLaunch] opens the launch screen. A failed [forget]
/// is reported, and the launch screen still opens, because the account is
/// already gone. Returns whether the account was deleted.
Future<bool> runDeleteAccount(
  BuildContext context, {
  required Future<DeleteUserResult> Function() deleteUser,
  required Future<void> Function() forget,
  required void Function() openLaunch,
}) async {
  DeleteUserResult result;
  try {
    result = await deleteUser();
  } catch (error, stack) {
    reportCaught(error, stack, reason: 'deleting an account');
    result = const DeleteUserResult.failed(kDeleteFailed);
  }
  if (!result.deleted) {
    final message = result.message;
    if (message != null && context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 6000),
      ));
    }
    return false;
  }
  try {
    await forget();
  } catch (error, stack) {
    reportCaught(error, stack, reason: 'forgetting a deleted account');
  }
  if (context.mounted) openLaunch();
  return true;
}
