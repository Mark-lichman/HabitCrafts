---
name: goal-pace-math-compares-unmet-tools-to-8-new-a-day-though-the-lesson-teaches-2-a-day
description: Big goal setup counts 2 a day since phase 5, but small goal setup still checks 8 a day
metadata:
  type: project
  keywords: [C4, pace math, paceMath, kNewPerDay, kTeachPerDay, overLimitWarning, goal setup, fits, 8 a day, 2 a day, goal_checks.dart, new per day, BigPaceMath, checkBigStretch, bigGoalRuleChecks, smallGoalRuleChecks, capacity, ruling 379]
  provenance: code-verified
  slug: goal-pace-math-compares-unmet-tools-to-8-new-a-day-though-the-lesson-teaches-2-a-day
  phase: 5
  tags: [goals, plan-mismatch, partly-resolved, correctness]
  created: 2026-12-05
---

Partly resolved. Phase 5 Task 16 (ruling #379) settled the big goal side. The small goal side stays open.

Resolved in phase 5: `BigPaceMath.capacity` is `weeks * lessonsPerWeek * dailyNew`. `checkBigStretch` and `bigGoalRuleChecks` in `lib/quiet_room/goals/goal_checks.dart` now default `dailyNew` to `kTeachPerDay` (2). Big goal setup and the starter tree now agree on what fits. `test/big_goal_test.dart` pins it in the case "C4 counts the teach pace".
Resolved in phase 4 (Task 10, ruling #370): `starterTree` defaults `dailyNew` to `kTeachPerDay`.

Still open: the small goal check. `PaceMath.fresh` is the tools not yet met, and its comment says each needs a teach card. `fits` is `fresh <= days * dailyNew`. `paceMath`, `overLimitWarning` and `smallGoalRuleChecks` still default `dailyNew` to `kNewPerDay` (8).
The daily lesson in `lib/components/pages/quiet_room_mastery/plan_builder.dart` teaches at most `kTeachPerDay` (2) such items a day.
Example from the audit: 40 unmet tools over 14 days read "fit ... at 8 a day" and C4 passes, but the lesson can bring in only 28 by the end date.
The input of phase 5 holds no ruling on the small goal side. Treat it as open.

Two ways to settle it:
- Keep 8 for a small goal and count every untouched tool as new, met tools included.
- Use `kTeachPerDay` for tools not on a studied lesson, and update the pinned strings in `test/goal_setup_test.dart`.
The over-limit warning is a different test. It compares the open goals to the daily new limit, so 8 may be right there.

Related: the over-limit warning once counted a tool shared by two goals twice. The fix walks the goals nearest end first and counts a shared tool once, in the first goal that holds it. `newPerDayNeeded` does this.

Verify still present before acting: Grep `dailyNew = kNewPerDay` and `dailyNew = kTeachPerDay` in `lib/quiet_room/goals/goal_checks.dart` @ phase 5. Read on the integration worktree at `d4080c7`, which has the same tree as the landed tip `c3b2f2b` (rung 2).
