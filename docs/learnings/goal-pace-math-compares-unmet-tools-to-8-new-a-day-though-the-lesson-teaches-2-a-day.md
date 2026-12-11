---
name: goal-pace-math-compares-unmet-tools-to-8-new-a-day-though-the-lesson-teaches-2-a-day
description: The goal setup pace check can pass a goal that the daily lesson cannot finish by its end date
metadata:
  type: project
  keywords: [C4, pace math, paceMath, kNewPerDay, kTeachPerDay, overLimitWarning, goal setup, fits, 8 a day, 2 a day, goal_checks.dart, new per day, BigPaceMath, checkBigStretch, capacity]
  provenance: code-verified
  slug: goal-pace-math-compares-unmet-tools-to-8-new-a-day-though-the-lesson-teaches-2-a-day
  phase: 4
  tags: [goals, plan-mismatch, open-decision, correctness]
  created: 2026-12-05
---

Open operator decision, not a fixed defect. The audit raised it twice and the Phase 4 land did not record a ruling.

In `lib/quiet_room/goals/goal_checks.dart`, `PaceMath.fresh` is the tools not yet met. Its own comment says each needs a teach card. `fits` is `fresh <= days * dailyNew`, and `paceMath`, `overLimitWarning` and the other checks default `dailyNew` to `kNewPerDay` (8).
In `lib/components/pages/quiet_room_mastery/plan_builder.dart`, the daily lesson teaches at most `kTeachPerDay` (2) such items a day.
Example from the audit: 40 unmet tools over 14 days read "fit ... at 8 a day" and C4 passes, but the lesson can bring in only 28 by the end date.
The spec's "Good goals" table uses "8 a day" as its example, while another spec line says at most 2 of the 8 are new to the learner. The slice literal and the cap disagree.

Two ways to settle it:
- Keep 8 and count every untouched tool as new, met tools included.
- Use `kTeachPerDay` for tools not on a studied lesson, and update the pinned strings in `test/goal_setup_test.dart`.

Recurred in phase 3: the starter tree module `lib/quiet_room/goals/starter_tree.dart` set each skill's span with `dailyNew` at `kNewPerDay` (8), so most skills ran the 14-day floor and could end before the lesson teaches their tools.
Phase 4 (Task 10, ruling #370) settled the tree side. `starterTree` now defaults `dailyNew` to `kTeachPerDay` (2), so a near due day drops more skills.
The setup side is still open. `BigPaceMath.capacity` is `weeks * lessonsPerWeek * dailyNew`, and `checkBigStretch` defaults `dailyNew` to `kNewPerDay` (both in `lib/quiet_room/goals/goal_checks.dart`).
At 10 weeks and 5 lessons a week the setup check holds 400 new items and the tree holds 100. A 300-item estimate passes setup, then the tree drops its later skills at the due day.
The Task 10 audit parked this as an `ask`, and the input holds no operator answer. Treat it as open.
- Align: capacity uses `kTeachPerDay`, and the pinned strings in `test/goal_setup_test.dart` and `test/big_goal_test.dart` change.
- Keep 8: the setup check stays at the daily new limit, and the tree may drop skills the setup said fit.

Related: the over-limit warning once counted a tool shared by two goals twice. The fix walks the goals nearest end first and counts a shared tool once, in the first goal that holds it. `newPerDayNeeded` does this.

Verify still present before acting: Grep `dailyNew = kNewPerDay` in `lib/quiet_room/goals/goal_checks.dart` and `kTeachPerDay = 2` in `plan_builder.dart` @ phase 4. Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2).
