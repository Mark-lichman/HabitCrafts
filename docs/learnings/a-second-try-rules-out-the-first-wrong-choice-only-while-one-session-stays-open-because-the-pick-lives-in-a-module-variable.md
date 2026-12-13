---
name: a-second-try-rules-out-the-first-wrong-choice-only-while-one-session-stays-open-because-the-pick-lives-in-a-module-variable
description: "The choice card keeps its first wrong pick in a library variable, so a second try after a relaunch rules nothing out"
metadata:
  type: project
  keywords: [second try, first wrong pick, ruled out choice, ChooseProbe, _firstWrongPick, relaunch, resumed second try, secondTry mark, issue 391, open question]
  provenance: code-verified
  slug: a-second-try-rules-out-the-first-wrong-choice-only-while-one-session-stays-open-because-the-pick-lives-in-a-module-variable
  phase: 2
  tags: [quiet-room, session, open-ask, mastery]
  created: 2026-12-12
---

Issue #391 asks that a second try mark the first wrong choice and lock it. `ChooseProbe` does this with a library-private variable, `_firstWrongPick`. The pick is not stored with the day plan.

The flow in one session works. The first wrong stores the pick. The session builds a fresh card for the same item, probe and state. Its `initState` takes the pick, clears it and rules it out.

Two edges follow:
- A second try that resumes after leaving the session or a relaunch finds the variable empty. The stored `secondTry` mark on the entry still says second try, but the first wrong choice stays tappable.
- The guard `grade == Grade.wrong && _ruledOut == null` cannot tell a first try from a resumed second try. A resumed second try stores its own wrong pick. The next `ChooseProbe` to open clears it. It can rule out a choice on a later card only for the same item, probe and equal state.

The audit parked this as an `ask` with two options: accept the in-memory rule-out, or persist the pick on the stored second-try entry. The second option touches `session_widget.dart`, `plan_builder.dart` and the day-plan wire format, which an older build must still read. No ruling was recorded in phase 2. The comments and `docs/japanese-lessons.md` now say the pick lives in memory only.

Test gap: `test/probe_widgets_test.dart` can leak the variable between tests. A wrong-pick test on one item and probe leaves a pick that the next test's identical card consumes. That test passes only because it taps the right answer. Clear the pick or tap a different item when you add a case.

Verify still present before acting: Grep `_firstWrongPick` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` (found at line 605 @ phase 2).

Grounding: landed tip 5291fc3, read through the refinery worktree whose HEAD equals the tip (rung 2).
