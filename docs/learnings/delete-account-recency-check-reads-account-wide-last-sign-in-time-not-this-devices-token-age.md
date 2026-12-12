---
name: delete-account-recency-check-reads-account-wide-last-sign-in-time-not-this-devices-token-age
description: "Delete Account skips re-authentication after a recent sign-in on another device, then the Auth delete fails safe with a sign-in-again message"
metadata:
  type: project
  keywords: [delete account, requires-recent-login, lastSignInTime, auth_time, getIdTokenResult, reauthenticate, recentSignIn, popup user gesture, FirebaseAuthManager, open question]
  provenance: code-verified
  slug: delete-account-recency-check-reads-account-wide-last-sign-in-time-not-this-devices-token-age
  phase: 1
  tags: [auth, delete-account, open-question, security]
  created: 2026-12-11
---

`FirebaseAuthManager._signedInRecently` reads `user.metadata.lastSignInTime`. That field is account-wide.

A sign-in on another device less than five minutes ago counts as recent here. Firebase gates the delete on this device's ID token `auth_time` instead. So re-authentication is skipped and `user.delete()` throws `requires-recent-login`.

The path fails safe. `deleteFailureMessage` maps the code to `kDeleteSignInAgain`, nothing is deleted, and the learner stays signed in. The cost is a detour: sign out, sign in, delete again.

Why the code was left as it is:
- `(await user.getIdTokenResult()).authTime` is the exact check. It adds an `await` before the web re-auth popup.
- That `await` can cost the popup its user-gesture activation in strict browsers. The popup would then block.
- The audit raised this as a Minor `ask`. No operator ruling was recorded in phase 1. The two options are the token `authTime` (all platforms, or phone only) or keeping `lastSignInTime` and accepting the detour.

Rule: if you change the recency check, keep the popup call free of any `await` ahead of it on the web. The test `test/delete_account_test.dart` pins the web popup order.

Related: [[jpowner-gate-leaves-a-recreate-users-profile-window-after-account-delete]], [[a-no-await-before-popup-test-must-assert-before-the-first-await]].

Grounding: landed tip 1a3fe08 has no live worktree. Rung 2 near-match: the refinery worktree on branch `integration/onboarding/phase-1` at 4e08763, the second parent of the landed tip, with an equal tree. Its path does not carry the plan slug. Verify still present before acting: Grep `lastSignInTime` in `lib/auth/firebase_auth/firebase_auth_manager.dart` (found at line 141 @ phase 1).
