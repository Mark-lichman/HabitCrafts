---
name: a-queued-listener-start-that-reads-the-generation-counter-when-it-runs-restarts-listeners-after-a-sign-out
description: A queued start step must capture the generation when queued, not when it runs
metadata:
  type: project
  keywords: [_startLive, _liveGen, _stopLive, generation counter, queued step, signOut, resume, userChanged, jp_sync_host_service, live listener]
  provenance: agent-unverified
  slug: a-queued-listener-start-that-reads-the-generation-counter-when-it-runs-restarts-listeners-after-a-sign-out
  phase: 1
  tags: [race, sync, listener, pattern]
  created: 2026-12-10
---

Phase 1 Task 3 added two live listeners to the web and phone sync host. `userChanged` and `resume` queue `_startLive` as a step after the sync step.
The first version read `final gen = _liveGen` when the step ran. If `signOut()` ran while the sign-in sync was still in flight, `signOut` raised `_liveGen` first. `_startLive` then read the raised value, saw `_uid` still equal to the id, and started both listeners during the wipe.
No data was written, because the sync timer guard blocked it. The listeners still outlived sign-out until the next sign-in or a permission error. The auth stream's null user hit the `next == _uid` early return, so nothing stopped them.
The fix: read `_liveGen` right after `_stopLive()` where the step is queued, pass it as a parameter, and return when `gen != _liveGen`. The re-audit of the pin approved it with nits only, so this is a resolved instance.

Rules:
- A generation counter guards a step only if the step captures it when queued.
- Test a stop that arrives between the queue and the run: call `userChanged`, then `signOut`, then settle, and assert zero listeners at the wipe.
- The same task also had a double report when a store would not open: the sync step and `_startLive` both reported it. See [[a-batch-action-that-reports-then-rethrows-is-reported-twice-by-its-caller]].

Related: [[a-retried-pick-step-re-empties-the-record-and-loses-new-answers]].

Grounding: audit finding resolved in a fix round before land, recorded as pattern, not live instance. Landed-tip reads failed. Rung 1: working directory HEAD was `exp/extraction-lab` at d7d4e3b. Rung 2: the `_refinery20` worktree path was reaped. Source is the pinned `auditSha` verdicts. Verify before acting: Grep `_liveGen` in `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`.

> archived 2026-12-23: resolved — moved to archive
