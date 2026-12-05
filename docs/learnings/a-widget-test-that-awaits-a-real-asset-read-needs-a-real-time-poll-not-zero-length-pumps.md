---
name: a-widget-test-that-awaits-a-real-asset-read-needs-a-real-time-poll-not-zero-length-pumps
description: A Studied toggle with no catalog loads assets before it saves, so a fixed settle can end too early
metadata:
  type: project
  keywords: [settleUntil, settle, studied_test, StudiedLessonToggle, ItemCatalog.load, asset read, real async, flaky widget test, slow CI, grammar screen toggle]
  provenance: code-verified
  slug: a-widget-test-that-awaits-a-real-asset-read-needs-a-real-time-poll-not-zero-length-pumps
  phase: 4
  tags: [tests, flaky, flutter, fixture]
  created: 2026-12-05
---

`StudiedLessonToggle` on the grammar screen gets no catalog. Its `_change` awaits `ItemCatalog.load()`, an asset read, before the store write. The test's shared store is in memory (`JpStoreMemory`), so the asset read is the only real I/O.
A `settle()` of zero-length turns can end before that read finishes on a slow runner, and the Switch still reads off.
Seed-3 added `settleUntil(tester, done, maxTurns)` in `test/studied_test.dart`. It pumps real 10 ms waits until the Switch reads on, for at most 300 turns (about 3 seconds). The original assertions stay after it, so a save that never ends still fails.
`_change` sets the switch value and the notice in one `setState`, so when the Switch reads on, the notice text is already built.

Audit note: the first doc comment blamed the shared store. The cause is the asset read. A wrong cause in a comment misleads the next person. Name the real I/O.
Rule: when a test touches a path that awaits an asset, file or timer, poll for the outcome with a bounded real-time loop and keep the original assert.
Related: [[a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict]].

Verify still present before acting: Grep `settleUntil` in `test/studied_test.dart` @ phase 4 (definition near line 202). Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2).
