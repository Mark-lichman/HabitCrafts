---
name: a-new-account-on-the-phone-keeps-the-old-accounts-study-habit-and-tree-tip-flags-because-the-sign-in-switch-empty-clears-only-the-log-days-and-sync-keys-while-the-web-wipe-clears-them
description: "Resolved in phase 10, the phone account switch now clears today.habit, today.habitAsked and today.treeTipSeen like the web wipe."
metadata:
  type: project
  keywords: [account switch, study habit, today.habit, habitAsked, treeTipSeen, first-run tip, _empty, Start fresh, Keep local, wipe, clearRecord, removeMeta, resolved]
  provenance: code-verified
  slug: a-new-account-on-the-phone-keeps-the-old-accounts-study-habit-and-tree-tip-flags-because-the-sign-in-switch-empty-clears-only-the-log-days-and-sync-keys-while-the-web-wipe-clears-them
  phase: 10
  tags: [today, study-habit, account-switch, sync-host, resolved]
  created: 2026-12-24
---

Phase 9 Task 14 added three keys to the study store meta: `today.habit`, `today.habitAsked` and `today.treeTipSeen`. They back Today's habit ask and the first-run tree tip.

**Gap (phase 9).** The web wipe runs `clearRecord()`, which drops the three keys. The phone's `JpSyncHostService._empty` (Start fresh and Keep local) did not. A second account on one phone then showed the first account's habit line, was never asked the habit, and saw no tip. The phase 9 audit raised it as an operator ask and landed with no ruling.

**Resolved in phase 10.** The operator ruled on 2026-12-25 that each account is asked the habit once and sees the tip once. Seed task 1 added `removeMeta` to the `JpStore` contract (memory, web and sqlite stores, with a contract test over all three). `_empty` now removes the three keys. `test/jp_sync_host_test.dart` covers both Keep local and Start fresh. Upload keeps the flags, as the ruling intends.

**Residual.** The store is clean after the switch, but an already-open Today panel keeps its cached copy until it rebuilds. See [[an-open-today-panel-keeps-the-old-accounts-habit-line-after-the-phone-account-switch-because-its-habit-state-is-cached-and-nothing-signals-it]].

**Pattern.** A new per-account value in the study store meta needs a line in both reset paths: the web `clearRecord` and the native `_empty`. A web-only test cannot show the gap. Same trade as [[the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back]]. See also [[sign-out-wipe-must-clear-sync-cursor-and-replay-flag]].

Locate cue: verify still present before acting. Found at `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart` (`_empty` calls `store.removeMeta` for `kStudyHabitMetaKey`, `kStudyHabitAskedMetaKey` and `kTreeTipSeenMetaKey`) @ phase 10. The key constants sit in `lib/quiet_room/study_habit.dart` and `lib/quiet_room/tree/tree_term_info.dart`.

Grounding: read from the `_refinery` worktree of this run, whose HEAD equals the landed tip 1ca6c06 (rung 2).

> archived 2026-12-26: resolved — moved to archive
