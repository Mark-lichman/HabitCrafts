---
name: a-card-that-replaces-the-main-card-must-keep-an-exit-in-its-error-and-loading-arms-or-one-failed-read-hides-the-daily-practice-for-the-day
description: "A card that swaps in for the Tonight card needs a way out in its error arm, or a failed read hides practice all day."
metadata:
  type: project
  keywords: [welcome back, error arm, not now, swap in card, tonight card, stuck screen, failed load, exit control]
  provenance: code-verified
  slug: a-card-that-replaces-the-main-card-must-keep-an-exit-in-its-error-and-loading-arms-or-one-failed-read-hides-the-daily-practice-for-the-day
  phase: 4
  tags: [today, welcome-back, error-arm, pattern]
  created: 2026-12-23
---

`TonightPanel.build` swaps the whole Tonight card for `WelcomeBackWidget` while Welcome back holds. The widget loads its summary once in `initState`, and its key `welcome-<day>` keeps that State for the day.

**The defect (audit round 2, Minor).** In the first draft the `s == null` arm drew only the error line. It had no Start and no Not now. If `welcomeBackSummary` threw, Today showed only the error: no daily practice card, no lesson card, no Your tree card, until the next local day. The old home never showed this widget on Today, so this was a new way to block signed-in practice.

**The fix (round 2).** The error arm now adds the Not now button when `_error != null && onLater != null`. Two tests in `test/today_welcome_back_test.dart` cover the failed summary load: they assert the error line and Not now show, and that a tap reaches the Today card. The loading arm has no Not now, and the auditor judged that safe because the panel passes its store and catalog, so the arm lasts one read.

**Rule.** When one card replaces the main card of a screen, every arm of its build (loading, error, loaded) needs a control that leaves it. Test the error arm with a store subclass that throws. A standalone caller that passes no `onLater` still sees only the error, by design.

Related, left as is: the card ignores `_error` from a later launch refresh, as the old home did, so a later launch error can be masked by Welcome back.

Locate cue: verify still present before acting. Found at `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart` (the `notNow()` call guarded by `_error != null && widget.onLater != null`) @ phase 4. The defect itself was resolved in a fix round before land, so it is recorded as a pattern, not a live instance.

Grounding: read from the `_refinery` worktree of this run (tip f06c116, second parent of landed merge 148cf2d).
