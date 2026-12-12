---
name: delete-account-deletes-the-auth-user-only-and-a-server-trigger-deletes-the-data-so-delete-account-data-has-no-caller
description: "Delete Account now deletes the Auth user first and leaves all data to the deleteAllUserData trigger, so the client deleteAccountData action has no caller"
metadata:
  type: project
  keywords: [delete account, deleteAccountData, deleteAllUserData, auth.user().onDelete, batchDeleteHabits, runDeleteAccount, orphaned action, order of deletion, #385]
  provenance: code-verified
  slug: delete-account-deletes-the-auth-user-only-and-a-server-trigger-deletes-the-data-so-delete-account-data-has-no-caller
  phase: 1
  tags: [auth, delete-account, dead-code, cloud-function]
  created: 2026-12-11
---

Before #385 the Delete Account button deleted Firestore data on the client, then the Auth user. A failed Auth delete (`requires-recent-login`) then left an account with no data and a login.

Now `runDeleteAccount` in `lib/quiet_room/delete_account.dart` does this order:
1. Confirm on the page.
2. `FirebaseAuthManager.deleteUser` re-authenticates if the sign-in is older than five minutes, then deletes the Auth user.
3. Only on success, `forget` clears the local study record and `openLaunch` opens the launch screen.

The app deletes no Firestore data. The server trigger `deleteAllUserData` (`firebase/custom_cloud_functions/delete_all_user_data.js`, an `auth.user().onDelete` trigger) deletes the account data once the Auth user is gone. `firebase/rules-tests/delete_cascade.test.js` covers the cascade.

Consequences for later work:
- `deleteAccountData` in `lib/custom_code/actions/delete_account_data.dart` and the two batch deletes it calls are exported but have no caller in `lib`. Tests still cover them. Do not wire them back into the button. That brings back the half-deleted account.
- If a new collection holds user data, extend the server trigger and its cascade test, not the client action.
- Audit rounds drew the same Nit three times: comments and test headers still named the Delete Account button as the caller of the batch deletes. Task 2 fixed them. See [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Related: [[delete-account-has-no-try-so-a-failed-batch-delete-shows-no-message]] (retired by this change), [[jpowner-gate-leaves-a-recreate-users-profile-window-after-account-delete]], [[delete-account-recency-check-reads-account-wide-last-sign-in-time-not-this-devices-token-age]].

Grounding: landed tip 1a3fe08 has no live worktree. Rung 2 near-match: the refinery worktree on branch `integration/onboarding/phase-1` at 4e08763, the second parent of the landed tip, with an equal tree. Its path does not carry the plan slug. Verify still present before acting: Grep `deleteAccountData` under `lib` (definition and index export only @ phase 1).
