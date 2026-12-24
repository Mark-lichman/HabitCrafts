---
name: a-best-effort-await-after-prepare-auth-event-must-catch-its-own-error-or-a-signed-in-user-stays-on-the-entry-screen
description: "An awaited setup call after prepareAuthEvent that throws leaves a signed-in learner on the entry screen with no message"
metadata:
  type: project
  keywords: [prepareAuthEvent, notifyOnAuthChange, AccountSetup, setUpAccount, stuck on login, router redirect, social sign-in, best-effort, reportCaught, email-already-in-use]
  provenance: agent-unverified
  slug: a-best-effort-await-after-prepare-auth-event-must-catch-its-own-error-or-a-signed-in-user-stays-on-the-entry-screen
  phase: 1
  tags: [auth, sign-in, error-handling, pattern]
  created: 2026-12-11
---

Pattern. `GoRouter.of(context).prepareAuthEvent()` sets `notifyOnAuthChange` to false, so the router does not redirect when the sign-in lands. The screen must navigate by hand after its own work.

If the screen awaits setup work between the sign-in and that navigation, a throw escapes the `try/finally`. The learner is signed in, the router never moves, and no message shows. On the sign-up page a retry then fails with `email-already-in-use`.

Phase 1 Task 1 added `AccountSetup` (search row and name) to the Google and Apple sign-in on the login page. Before that, the social path never touched Firestore after sign-in, so this failure was new there. The audit found it. The fix round wrapped the setup in a helper that reports the error through `reportCaught` and goes on to Today. A widget test with a throwing `setUpAccount` fake asserts the screen still reaches Today.

Rules:
- Any awaited work between a sign-in and a manual navigation must catch, report and continue, unless the failure must stop the learner.
- The setup is safe to skip here because `AccountSetup.run` checks for the search row on every sign-in. A missed row is added at the next sign-in.
- Test the throwing path with a fake, not only the happy path.

Audit finding resolved in a fix round before land, recorded as pattern, not live instance. The helper `_setUpOrReport` was found in `lib/components/pages/quiet_room_auth/quiet_room_signup_widget.dart` at the near-tip refinery worktree (branch `integration/onboarding/phase-1` at 4e08763). That worktree's path does not carry the plan slug, so the tag stays agent-unverified. Verify still present before acting: Grep `_setUpOrReport` in `lib/components/pages/quiet_room_auth`.

> archived 2026-12-23: resolved — moved to archive
