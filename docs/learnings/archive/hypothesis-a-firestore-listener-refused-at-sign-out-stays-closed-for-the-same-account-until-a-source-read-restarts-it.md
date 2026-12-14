---
name: hypothesis-a-firestore-listener-refused-at-sign-out-stays-closed-for-the-same-account-until-a-source-read-restarts-it
description: Hypothesis, a manifest watch that sign-out ends does not reopen when the same account signs in again
metadata:
  type: project
  keywords: [manifest watch, _watchFailedFor, _startWatch, permission-denied, sign-out, same account, LessonCatalog, live course sync, listener restart, ensureWatching]
  provenance: agent-unverified
  slug: hypothesis-a-firestore-listener-refused-at-sign-out-stays-closed-for-the-same-account-until-a-source-read-restarts-it
  phase: 1
  tags: [hypothesis, sync, sign-out, listener]
  created: 2026-12-10
---

This is a hypothesis note. It rests on audit reasoning, not on a run.
The manifest watch opens only inside `AccountCourseSource._sync` in `lib/quiet_room/course_source.dart`. Three audit seats reasoned that Firestore ends an open listener at sign-out with a permission error, because `jpOwner(uid)` in `firestore.rules` fails for a signed-out user. That Firestore behavior was never run. It is the code's own assumption.
Two paths then keep the watch closed after the same account signs in again:
- An error ended the watch and set `_watchFailedFor = uid`. Only a new load clears that flag, and the cached sync means no new load runs. The audit fix marks the watch failed only while `_uid() == uid`.
- No error is flagged, but `LessonCatalog` reuses its cached parsed future for the same owner. No source read happens, so nothing calls `_startWatch`. The watch reopens at the next picture read or load.
Round 1 fixed the first path. The second was ruled a follow-up with `barrier:underspecified`, and the log shows a late-fix task (p1-latefix-1) landed after that. Its diff was not read here, so the current state is unknown.
The same watch-failure rule may also apply to `lib/quiet_room/goals/goal_source.dart` and `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`. The fixer left both for the tasks that own them.

Rules:
- A live listener needs a restart trigger that does not depend on a cache miss.
- Any "sign out, then sign in as the same account" case needs its own test. Phase 1 tests covered the signed-out manifest but not that sequence at first.
- The operator asked that phone and web stay in sync for one account. Treat this edge as part of that promise.

Related: [[web-sign-out-and-phone-account-switch-edges-await-an-operator-decision]], [[a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account]].

Grounding: landed-tip reads failed. Rung 1: working directory HEAD was `exp/extraction-lab` at d7d4e3b, not the landed tip 284fedb. Rung 2: the `_refinery20` entry's path was reaped. Source is the pinned `auditSha` verdicts. Verify before acting: Grep `_watchFailedFor` in `lib/quiet_room/course_source.dart`.

> archived 2026-12-14: resolved — moved to archive
