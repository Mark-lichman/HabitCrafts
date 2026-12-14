---
name: the-onboarding-gate-fails-open-on-any-read-error-so-a-new-account-reaches-today-if-a-sign-in-path-skips-prepareauthevent
description: "The start gate shows Today when its read fails, so a new account skips onboarding if the gate builds before users/{uid} exists."
metadata:
  type: project
  keywords: [OnboardingGate, onboarding gate, fail open, jpOwner, users/{uid}, prepareAuthEvent, maybeCreateUser, sign-in path, jp_profile onboarding, start screen, new account skips onboarding]
  provenance: code-verified
  slug: the-onboarding-gate-fails-open-on-any-read-error-so-a-new-account-reaches-today-if-a-sign-in-path-skips-prepareauthevent
  phase: 3
  tags: [onboarding, gate, auth, rules, open-risk]
  created: 2026-12-13
---

`OnboardingGate` in `lib/quiet_room/onboarding/onboarding_gate.dart` wraps Today for a signed-in account.
It reads the step from `users/{uid}/jp_profile/onboarding`.
If that read throws, `_ask` reports the error and sets `_open` to true. The learner sees Today.
This is on purpose: a Firestore outage must not trap an existing learner in onboarding.

The cost: the rules `jpOwner(uid)` refuse a read until `users/{uid}` exists.
A new account whose gate builds before `maybeCreateUser` has written that document gets a refused read.
It then opens Today and skips onboarding. The gate instance does not ask again.

Why it does not happen today (audit of Task 9, at the audit pin):
- The login and sign-up widgets call `prepareAuthEvent` before sign-in, so the auth change does not rebuild `/`.
- `firebase_auth_manager.dart` awaits `_createUser` before sign-in returns.
- The widget then calls `goNamed('homePage')`, which builds a new gate when the profile exists.
- A test covers the failed read opening Today and being reported.
- No test covers the race. The audit left it to the End state 8 journey in Phase 5.

What to do:
- A new sign-in path (Google, Apple, a re-auth link, a profile-page flow) must call `prepareAuthEvent` before it signs in, and must not navigate until the profile exists.
- If a new account is seen skipping onboarding, look first at which path built the gate before the profile write.
- Do not turn the fail-open into a fail-closed to fix it. That traps an existing learner in an outage.

Locate-cue: verify still present before acting. Found at `lib/quiet_room/onboarding/onboarding_gate.dart` (`_ask`, `kOnboardingGateReadFailed`) and `lib/components/pages/quiet_room_auth/quiet_room_signup_widget.dart` (`prepareAuthEvent`) @ phase 3. Read in the `_refinery` worktree on `integration/onboarding/phase-3` (HEAD `01c02e5`, the non-base parent of landed tip `097e744`), rung 2 by branch not exact SHA. The ordering claim comes from the audit text, not a run.
Related: [[a-best-effort-await-after-prepare-auth-event-must-catch-its-own-error-or-a-signed-in-user-stays-on-the-entry-screen]], [[jpowner-gate-leaves-a-recreate-users-profile-window-after-account-delete]].
