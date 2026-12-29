---
name: the-home-no-sheet-line-says-add-a-sheet-on-your-tree-but-a-no-goal-account-lands-on-the-goals-tab-which-has-no-add-a-sheet
description: "Home's no-sheet line promises Add a sheet, but an account with no goal lands on the Goals tab, which has none."
metadata:
  type: project
  keywords: [kHomeLessonNoSheet, openTreeFromHome, Add a sheet, no goal, Goals tab, retired Your tree link, home lesson card, dead-end tap]
  provenance: code-verified
  slug: the-home-no-sheet-line-says-add-a-sheet-on-your-tree-but-a-no-goal-account-lands-on-the-goals-tab-which-has-no-add-a-sheet
  phase: 3
  tags: [navigation, copy, plan-code-mismatch, open-ask]
  created: 2026-12-28
---

Phase 3 (plan 2026-12-26, Task 3.1) retired the Your tree page.
Links that opened it now open the main goal's Little tree.
A learner with no active goal lands on the Goals tab.

Home's no-sheet line still reads "No lessons yet. Add a sheet on Your tree to grow your first lesson."
A tap runs `openTreeFromHome`.
The Little tree offers Add a sheet.
The Goals tab (`NorthStarTreeWidget`) does not.
Onboarding saves no goal, so a new account with no sheet taps this line and reaches a page that cannot add one.
Library > Lessons still has Add a sheet.

The destination is ruled. The wording is not ruled.
Task 5.1 only renames "Your tree", so it will not fix the promise.
The audit parked this as an operator ask at the phase 3 land.
The two forks: reword the line, or open Library > Lessons when the account has no active goal.

When you retire a page, check each redirected link's fallback destination for the control the link text names.

Locate cues, verify still present before acting:
- `kHomeLessonNoSheet` and `openTreeFromHome` in `lib/components/pages/quiet_room_mastery/tonight_card.dart` @ phase 3 land.
- `lib/quiet_room/goals/north_star_tree_widget.dart` holds no "Add a sheet" text @ phase 3 land. Only `goal_tree_widget.dart` and `goal_setup_widget.dart` under `lib/quiet_room/goals/` do.
