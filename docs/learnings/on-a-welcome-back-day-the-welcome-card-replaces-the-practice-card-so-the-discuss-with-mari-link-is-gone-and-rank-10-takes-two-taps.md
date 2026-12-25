---
name: on-a-welcome-back-day-the-welcome-card-replaces-the-practice-card-so-the-discuss-with-mari-link-is-gone-and-rank-10-takes-two-taps
description: "On a return day Today shows the Welcome back card, which has no Discuss link, so rank 10 needs two taps through Library."
metadata:
  type: project
  keywords: [Discuss with Mari, welcome back, rank 10, discussCountLabel, TonightPanel, WelcomeBackWidget, Ranked paths, one tap, Practice tools, open ask, return day]
  provenance: code-verified
  slug: on-a-welcome-back-day-the-welcome-card-replaces-the-practice-card-so-the-discuss-with-mari-link-is-gone-and-rank-10-takes-two-taps
  phase: 7
  tags: [navigation-and-journeys, plan-gap, today, open-question]
  created: 2026-12-24
---

Plan 2026-12-19-navigation-and-journeys Task 9 puts "Discuss with Mari (N)" on Today's practice card. The Ranked paths row 10 says "1 when N > 0, else 2 through Library".

The link lives only in `TonightCard` (`lib/components/pages/quiet_room_mastery/tonight_card.dart`, `onOpenDiscuss`). `TonightPanel.build` swaps in `WelcomeBackWidget` after a break (decision D9), and that widget has no Discuss code at all.

So on a Welcome back day with marks, rank 10 takes 2 taps through Library's Practice tools. The code matches the slice, and the worker disclosed the gap. The plan makes no decision on it.

The audit raised it as an `ask`, not a defect. The fork:
- Leave it off: the practice card stays the only host of the link.
- Add the link under the Welcome back card in `TonightPanel.build`, so rank 10 holds on a return day.

No operator ruling was in the phase 7 input. Check the plan and `test/journey_taps_test.dart` before acting, because a ruling may exist by now.

Phase 10 extension (landed tip `1ca6c06`): the lesson card (Start lesson, All parts, Choose another, See your tree) is a field of `TonightCard`, so a Welcome back day hides it too. `WelcomeBackWidget` offers only Start (the return plan) and `Not now` (`kWelcomeBackNotNow`). So ranks 2 to 6, 8, 9, 11, 12 and 14 also take one more tap on a return day, and rank 2 takes 2 against a target of 1.
- The operator ruled on 2026-12-24 that rank 10 stays at 1 tap on that day. No ruling covers the other ranks, and the audit raised it as an ask (Minor).
- `test/journey_taps_test.dart` walks a fresh record whose seed flag is set, so it covers an ordinary non-returning Today only. Its header does not say so. End state 1 therefore passes without testing a return day.
- Fork: treat an ordinary Today as the baseline (add one header sentence), or add a Welcome back walk and make the lesson card reachable without `Not now`.

Grounding: `_refinery` worktree of this run at landed tip fbcb622 (rung 2). Verify still present before acting: Grep `Discuss` in `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart` finds nothing, and `onOpenDiscuss` sits in `tonight_card.dart`.

Related: [[a-card-that-replaces-the-main-card-must-keep-an-exit-in-its-error-and-loading-arms-or-one-failed-read-hides-the-daily-practice-for-the-day]] and [[the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back]].
