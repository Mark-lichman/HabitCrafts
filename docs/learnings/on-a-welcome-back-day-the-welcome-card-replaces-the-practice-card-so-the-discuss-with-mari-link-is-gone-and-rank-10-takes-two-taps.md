---
name: on-a-welcome-back-day-the-welcome-card-replaces-the-practice-card-so-the-discuss-with-mari-link-is-gone-and-rank-10-takes-two-taps
description: On a return day the Welcome back card hides the Discuss link, so rank 10 takes two taps
metadata:
  type: project
  keywords: [Discuss with Mari, welcome back, rank 10, discussCountLabel, TonightPanel, WelcomeBackWidget, Ranked paths, one tap, Practice tools, open ask, return day]
  provenance: code-verified
  slug: on-a-welcome-back-day-the-welcome-card-replaces-the-practice-card-so-the-discuss-with-mari-link-is-gone-and-rank-10-takes-two-taps
  phase: 7
  tags: [navigation-and-journeys, plan-gap, today, open-question]
  created: 2026-12-24
---

Plan 2026-12-19-navigation-and-journeys puts "Discuss with Mari (N)" on Today's practice card, and Ranked paths row 10 says 1 tap when N > 0. After a break (D9), Today swaps the practice card for `WelcomeBackWidget`, which has no Discuss link and hides the lesson card too.

Rule: a card that replaces the main Today card must carry every 1-tap path the plan promises from Today, or the plan must say that day is exempt.

Rank 10 is resolved: per operator ruling 2026-12-24, `_welcomeBackCard` in `tonight_card.dart` adds the `kTonightDiscussKey` "Discuss with Mari (N)" link under `WelcomeBackWidget` when the count is above 0.

Still open (ask, Minor, no ruling):
- On a return day the lesson card (Start lesson, All parts, Choose another, See your tree) is hidden. `WelcomeBackWidget` offers only Start and `Not now` (`kWelcomeBackNotNow`). So ranks 2 to 6, 8, 9, 11, 12 and 14 take one more tap, and rank 2 takes 2 against a target of 1.
- `test/journey_taps_test.dart` walks a fresh record whose seed flag is set, so it covers an ordinary Today only. Its header does not say an ordinary Today is the baseline, and it has no Welcome back walk.
- Fork: add one header sentence naming the ordinary Today as the baseline, or add a Welcome back walk and make the lesson card reachable without `Not now`.

**How to apply:** Before acting, check the plan and `test/journey_taps_test.dart` for a newer ruling. Grep `welcome` in that test to see if a return-day walk exists.

Related: [[a-card-that-replaces-the-main-card-must-keep-an-exit-in-its-error-and-loading-arms-or-one-failed-read-hides-the-daily-practice-for-the-day]] and [[the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back]].
