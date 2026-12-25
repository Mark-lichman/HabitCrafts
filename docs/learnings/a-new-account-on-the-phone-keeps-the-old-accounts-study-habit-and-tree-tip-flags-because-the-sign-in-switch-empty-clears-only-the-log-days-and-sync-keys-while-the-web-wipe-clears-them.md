---
name: a-new-account-on-the-phone-keeps-the-old-accounts-study-habit-and-tree-tip-flags-because-the-sign-in-switch-empty-clears-only-the-log-days-and-sync-keys-while-the-web-wipe-clears-them
description: "Start fresh and Keep local on the phone leave today.habit, today.habitAsked and today.treeTipSeen in the study store, so a new account inherits them."
metadata:
  type: project
  keywords: [account switch, study habit, today.habit, habitAsked, treeTipSeen, first-run tip, _empty, Start fresh, Keep local, wipe, clearRecord, open ruling]
  provenance: code-verified
  slug: a-new-account-on-the-phone-keeps-the-old-accounts-study-habit-and-tree-tip-flags-because-the-sign-in-switch-empty-clears-only-the-log-days-and-sync-keys-while-the-web-wipe-clears-them
  phase: 9
  tags: [today, study-habit, account-switch, open-ruling, sync-host]
  created: 2026-12-24
---

Phase 9 Task 14 added three keys to the study store meta: `today.habit`, `today.habitAsked` and `today.treeTipSeen`. They back Today's habit ask and the first-run tree tip.

**Web.** The web wipe runs `clearRecord()`. It keeps only the device id and the migration flags, so the three keys go with the old account.

**Phone.** `JpSyncHostService._empty` (Start fresh and Keep local) clears the log, the day plans and the sync keys. It does not touch the three keys. A second account on the same phone then shows the first account's habit line, is never asked the habit, and sees no tip.

**Status.** The audit raised this as an operator ask, with two forks: keep the flags per device, or clear the three keys in `_empty` to match the web. The phase landed with no ruling and no fix round. The code at the landed tip still holds the first fork.

**Pattern.** A new per-account value in the study store meta needs a line in both reset paths: the web `clearRecord` and the native `_empty`. A web-only test cannot show the gap. Same trade as [[the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back]]. See also [[sign-out-wipe-must-clear-sync-cursor-and-replay-flag]].

Locate cue: verify still present before acting. Found at `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart` (`_empty`), `lib/components/pages/quiet_room_mastery/jp_store_web.dart` (`_reread` calls `clearRecord`), `lib/quiet_room/study_habit.dart` and `lib/quiet_room/tree/tree_term_info.dart` (the key constants) @ phase 9.

Grounding: read from the `_refinery` worktree of this run, whose HEAD equals the landed tip edec6df.
