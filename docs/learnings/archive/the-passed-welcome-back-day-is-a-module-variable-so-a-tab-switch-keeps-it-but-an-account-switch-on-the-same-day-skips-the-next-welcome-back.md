---
name: the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back
description: "Not now on the Welcome back card is held in a module variable, so a second account on the same day skips its own card."
metadata:
  type: project
  keywords: [welcome back, not now, passed day, tab switch, account switch, sign-out, module variable, TonightPanel, goNamed]
  provenance: code-verified
  slug: the-passed-welcome-back-day-is-a-module-variable-so-a-tab-switch-keeps-it-but-an-account-switch-on-the-same-day-skips-the-next-welcome-back
  phase: 4
  tags: [today, welcome-back, state, open-ruling]
  created: 2026-12-23
---

Phase 4 moved Welcome back from the deleted Japanese home onto Today's card (`TonightPanel`).

**Tab switch.** The first draft kept the passed day in a State field. `goToQuietRoomTab` calls `goNamed`, and the app has no `StatefulShellRoute`. So a tab switch disposes Today and its panel, and Welcome back came back the same day. A same-State test could not catch this. Fixed in audit round 2: `_welcomePassedDay` is now a library-level `int?` in `lib/components/pages/quiet_room_mastery/tonight_card.dart`. Tests clear it with the `@visibleForTesting` `resetWelcomePassedDay()` in tearDown.

**Open edge.** Nothing clears `_welcomePassedDay` on sign-out. If account A passes Welcome back and account B signs in on the same local day after its own break, B skips its card. The old home kept the flag per State, so a new sign-in asked again. The auditor left this as an operator question: accept it (one live user, the next day asks again), or key the day to the account. The worker report asks the same. No ruling exists yet.

**Reusable pattern.** A choice that must survive a tab switch cannot live in a page State here. Moving it to a module variable makes it survive an account switch too, so pair it with a clear on the sign-out wipe or a uid key. See [[a-second-try-rules-out-the-first-wrong-choice-only-while-one-session-stays-open-because-the-pick-lives-in-a-module-variable]] for the same module-variable trade.

Locate cue: verify still present before acting. Found at `lib/components/pages/quiet_room_mastery/tonight_card.dart` (`_welcomePassedDay`, `resetWelcomePassedDay`) @ phase 4. A grep of `lib` finds no other reader or clear.

Grounding: read from the `_refinery` worktree of this run (branch `integration/navigation-and-journeys/phase-4`, tip f06c116). That tip is the second parent of the landed merge 148cf2d, and the gate evidence records the same content id.

> archived 2026-12-26: resolved — moved to archive
