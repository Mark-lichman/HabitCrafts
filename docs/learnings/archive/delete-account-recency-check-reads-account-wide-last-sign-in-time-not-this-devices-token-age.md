---
name: delete-account-recency-check-reads-account-wide-last-sign-in-time-not-this-devices-token-age
description: "Resolved in phase 2, Delete Account reads this device's token time on the phone and keeps the account-wide time on the web"
metadata:
  type: project
  keywords: [delete account, requires-recent-login, lastSignInTime, auth_time, authTime, getIdTokenResult, reauthenticate, recentSignIn, popup user gesture, FirebaseAuthManager, ruling A, resolved]
  provenance: code-verified
  slug: delete-account-recency-check-reads-account-wide-last-sign-in-time-not-this-devices-token-age
  phase: 2
  tags: [auth, delete-account, resolved, security]
  created: 2026-12-11
---

Resolved in phase 2 (Task 17). The recency check now splits by platform.

On the phone, `FirebaseAuthManager._signedInRecently` awaits `user.getIdTokenResult()` and reads `authTime`. That is this device's token age. A token read that throws counts as not recent, so the learner re-authenticates.

On the web, `_signedInRecentlyWeb` still reads `user.metadata.lastSignInTime`. That field is account-wide. The code takes no `await` before the re-auth popup, so the popup keeps the learner's tap gesture.

The plan ruled this split as Ruling A. The trade-off is known:
- A sign-in on another device less than five minutes ago can skip re-auth on the web.
- `user.delete()` then throws `requires-recent-login`. `deleteFailureMessage` maps it to `kDeleteSignInAgain`. Nothing is deleted.
- The server enforces recency through the token `auth_time`. The client check is UX only and opens no bypass.

Rule: if you change the recency check, keep the web popup call free of any `await` ahead of it. `test/delete_account_test.dart` pins the web popup order and counts token reads: one on the phone, zero on the web.


Related: [[delete-account-deletes-the-auth-user-only-and-a-server-trigger-deletes-the-data-so-delete-account-data-has-no-caller]], [[jpowner-gate-leaves-a-recreate-users-profile-window-after-account-delete]], [[a-no-await-before-popup-test-must-assert-before-the-first-await]].

Grounding: landed tip 5291fc3 was read through the refinery worktree whose HEAD equals the tip (rung 2). Verify still present before acting: Grep `_signedInRecentlyWeb` in `lib/auth/firebase_auth/firebase_auth_manager.dart` (found at line 161 @ phase 2).

> archived 2026-12-26: resolved — moved to archive
