---
name: generated-auth-file-hand-edit-needs-an-adopted-files-row
description: A hand edit to a FlutterFlow-generated file needs a row in docs/architecture/adopted-files.md, or a re-export silently undoes it
metadata:
  type: project
  provenance: code-verified
  slug: generated-auth-file-hand-edit-needs-an-adopted-files-row
  phase: 5
  keywords: [adopted-files, FlutterFlow, S3, firebase_user_provider, loggedIn, nav.dart, main.dart, regenerate, sibling edit, row list survey, laterSteps, onboarding route, plan Files list]
  tags: [flutterflow, docs, recurrence]
  created: 2026-11-21
---

The `loggedIn` edit in `lib/auth/firebase_auth/firebase_user_provider.dart` was the first hand edit to a
FlutterFlow file. Standard S3 requires a register row in `docs/architecture/adopted-files.md`. Without
it, a FlutterFlow re-export restores `user != null` and anonymous users count as signed in again.
The row exists: `loggedIn` is false for an anonymous user (`user != null && !user!.isAnonymous`).

The gap recurs because a plan's list of rows to add is a survey, not a full list:
- Web sync plan, phase 3: Task 6 wired `JpSyncHost` into `lib/main.dart` and Task 7 registered `DevicesPageWidget` in `lib/flutter_flow/nav/nav.dart`. Neither row covered its edit at first. Both rows now record the 2026-11-20 change.
- Onboarding plan, phase 5: Tasks 14, 15 and 16 each hand-edited the `onboarding` route in `nav.dart`, and no task's Files list named `nav.dart` or the register. Task 16 left the row unchanged until the phase-close sweep fixed it.
- The register preamble above the rows still says the 2026-11-20 rows come from "Tasks 6 and 8".

A regenerate of `nav.dart` without its row would drop hand-registered routes, and every `context.pushNamed` to them would fail.

Rule: a plan's list of rows to add is a floor. At phase close, diff every generated file the phase touched and check each against the register.
The register's own check command, `git log --diff-filter=M --name-only`, finds the stragglers.
When one task adds a row for a file, check the sibling files the same phase edited.
When a plan builds screens that a generated router must reach, put `lib/flutter_flow/nav/nav.dart` and the register in the Files list of the task that wires them.

Locate: in `docs/architecture/adopted-files.md`, the `lib/auth/firebase_auth/firebase_user_provider.dart`, `lib/main.dart` and `lib/flutter_flow/nav/nav.dart` rows, and the `git log --diff-filter=M` check block. The `nav.dart` row says that since 2026-12-24 (navigation plan Task 13) the `onboarding` route hands `FirebaseOnboardingWidget` no step map. Verify still present before acting.
