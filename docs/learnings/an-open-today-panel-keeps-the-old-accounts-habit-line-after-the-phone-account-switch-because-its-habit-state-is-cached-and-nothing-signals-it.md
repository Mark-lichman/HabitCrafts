---
name: an-open-today-panel-keeps-the-old-accounts-habit-line-after-the-phone-account-switch-because-its-habit-state-is-cached-and-nothing-signals-it
description: "A Today panel mounted while the owner dialog is open keeps the old account's habit line until its next build, and no ruling covers it."
metadata:
  type: project
  keywords: [TonightPanel, _habit, _askHabit, _showTip, account switch, owner dialog, userChanged, stale display, open ask, Today]
  provenance: code-verified
  slug: an-open-today-panel-keeps-the-old-accounts-habit-line-after-the-phone-account-switch-because-its-habit-state-is-cached-and-nothing-signals-it
  phase: 10
  tags: [today, account-switch, open-question, sync-host]
  created: 2026-12-25
---

On the phone, `main.dart` updates the router and calls `JpSyncHost.userChanged` together. Today can mount and run `_resolve` while the owner dialog is still open.

`TonightPanelState` caches `_habit`, `_askHabit` and `_showTip` from that read. Then `_empty` clears the store flags, and nothing tells the open panel. The panel keeps the old account's habit line and shows no habit ask or tip until the learner switches tab or returns from a pushed screen.

A re-read in the same panel does not help for the habit line. The setState line reads `_habit = flags.habit ?? _habit`, so a null store value keeps the old text. Skip never clears it.

The log and day-plan reset has the same display lag, so this is the existing design, not a regression from seed task 1. The store fix is correct. The operator's wording (asked once, tip once per account) holds from the next Today build, not from the first screen after the dialog.

**Open ask (not ruled).** Accept the lag, or add a signal so JpSyncHost notifies the open panel after the pick and the panel re-reads and drops `_habit`. The phase 10 audit left it as an ask, and the code at the landed tip has no signal. Check the plan and `tonight_card.dart` before acting, because a ruling may exist by now.

Related: [[a-new-account-on-the-phone-keeps-the-old-accounts-study-habit-and-tree-tip-flags-because-the-sign-in-switch-empty-clears-only-the-log-days-and-sync-keys-while-the-web-wipe-clears-them]].

Locate cue: verify still present before acting. Found at `lib/components/pages/quiet_room_mastery/tonight_card.dart` (the setState in `_resolve` sets `_habit = flags.habit ?? _habit`). A Grep of that file for `userChanged` finds nothing @ phase 10.

Grounding: read from the `_refinery` worktree of this run, whose HEAD equals the landed tip 1ca6c06 (rung 2). The dialog and Today overlap rests on the auditor's read of `main.dart`, not on a run of the app.
