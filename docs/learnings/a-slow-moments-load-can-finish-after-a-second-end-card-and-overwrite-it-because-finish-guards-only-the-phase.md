---
name: a-slow-moments-load-can-finish-after-a-second-end-card-and-overwrite-it-because-finish-guards-only-the-phase
description: "The session end card fills its moments after an await that checks only the phase, so a slow first load can replace a later end card's moments."
metadata:
  type: project
  keywords: [session end card, _finish, _loadMoments, SessionMoments, stale async result, generation token, One more, Catch up, goal read, Firestore get no timeout, session_widget, race]
  provenance: code-verified
  slug: a-slow-moments-load-can-finish-after-a-second-end-card-and-overwrite-it-because-finish-guards-only-the-phase
  phase: 3
  tags: [async, session, end-card, design-update, open-finding]
  created: 2026-12-09
---

Task 11 (design-update phase 3) made `_finish` in `lib/components/pages/quiet_room_mastery/session_widget.dart` load the end card's moments. The load reads the mastery states, then the goals through `SharedGoalSource().load()`. For a signed-in user that is a Firestore `get` with no timeout.

First audit finding, fixed: `_finish` awaited the load before it showed the card, so a slow network stalled "Done for today". It now sets the end phase and `SessionMoments.none` first, then fills the moments when the load returns.

Second audit finding, not fixed before land: the guard after the await is only `if (!mounted || _phase != _Phase.end) return;`. One more, Catch up and the stretch block leave the end phase (`_oneMore`, `_catchUp`, `_stretch` call `_tap(_Phase.end, ...)`) and later call `_finish` again. If the first load resolves after the second `_finish` set the end phase, its older mastery snapshot replaces the moments. The card then shows undercounted Words, waiting and level-up lines from before the extra block. The window is narrow.

The audit marked it `absorb`, but no fix round followed, and the integration tip has no generation token. The suggested fix: an int `_momentsGen`, bumped in `_finish`, captured before the await, and checked in the guard (`gen == _momentsGen`). It also suggests a test in `test/session_moments_test.dart` that finishes, taps One more, finishes again, then completes the first load.

A third audit note stays as a design reading: `sessionMomentsOf` compares counts before the day with counts on the day, not before and after one session. A second session on the same day shows the same level-up line again.

Rule: a state-guard on the phase is not enough when the phase can be re-entered. Any async fill that writes after an await needs a token that a re-entry bumps. See [[async-listen-result-needs-an-attempt-token]] and [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]].

Grounding: Read of `_finish` (line 1234) on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Grep `_momentsGen` in `session_widget.dart` finds nothing there, so the race is still open. Verify still present before acting: Read `_finish` and check its guard.
