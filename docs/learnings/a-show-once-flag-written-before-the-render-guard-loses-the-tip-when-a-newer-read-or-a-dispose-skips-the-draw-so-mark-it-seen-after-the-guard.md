---
name: a-show-once-flag-written-before-the-render-guard-loses-the-tip-when-a-newer-read-or-a-dispose-skips-the-draw-so-mark-it-seen-after-the-guard
description: "A show-once flag saved inside an async read can mark a tip seen that a superseded read never drew."
metadata:
  type: project
  keywords: [show once, first-run tip, seen flag, putMeta, mounted, run counter, superseded read, async resolve, dispose, lost tip]
  provenance: agent-unverified
  slug: a-show-once-flag-written-before-the-render-guard-loses-the-tip-when-a-newer-read-or-a-dispose-skips-the-draw-so-mark-it-seen-after-the-guard
  phase: 9
  tags: [today, async, pattern, audit-resolved]
  created: 2026-12-24
---

Audit finding resolved in a fix round before land, recorded as pattern, not live instance.

**What went wrong.** Task 14 first wrote the "tip seen" flag inside the helper that reads Today's flags. That helper runs before the `mounted && run == _run` check that guards `setState`. A read that a newer read replaced, or a panel disposed in flight, wrote the flag and never drew the tip. The next Today saw the flag and the tip showed zero times. Two seats found it independently.

**Related defect.** The same write sat in the helper's `try`. A failed write fell into the `catch`, which returned no habit, so a saved habit line vanished for that read.

**Rule.** A read helper only reads. Write a show-once flag after the render guard, in its own `try` that calls `reportCaught`. Then a lost draw never marks the tip seen, and a failed write cannot hide other state.

**Second gap in the same code.** A comment said a failed save "hides the ask for this panel's life", but every read overwrote the in-memory answer. A `_habitAnswered` bool fixed it. When a comment promises a lifetime for a value, grep every writer of that value.

**Test gap.** No test covers a read that a newer read replaces. The panel has no hook to hold one read while another lands. The failed-write test covers the moved write only.

Locate cue: verify still present before acting. The fixed shape was found at `lib/components/pages/quiet_room_mastery/tonight_card.dart` (`_todayFlags` reads only, `_markTipSeen` runs after the guard, `_habitAnswered`) @ phase 9.

Cross-link: [[a-slow-moments-load-can-finish-after-a-second-end-card-and-overwrite-it-because-finish-guards-only-the-phase]] for the same stale-async family.
