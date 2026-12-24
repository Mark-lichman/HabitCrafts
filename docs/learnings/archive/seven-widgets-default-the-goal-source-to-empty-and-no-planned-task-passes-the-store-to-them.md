---
name: seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them
description: Goal readers defaulted to an empty source until Phase 4 added one shared default, and a screen that skips it needs its own late migration
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-4
  type: project
  keywords: [EmptyGoalSource, SharedGoalSource, sharedGoalSource, GoalSource, goal_source.dart, goal store, wiring gap, default seam, accountGoalSource, consumer list, Task 26, StudiedLessonToggle, LaunchSettings]
  provenance: code-verified
  slug: seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them
  phase: 4
  tags: [goals, plan-mismatch, wiring, cascading-impact]
  created: 2026-12-04
---

`GoalSource` feeds the daily lesson and the Studied toggle notice ("3 goal words move from new to practice"). A consumer needs a default seam, and the plan must name the task that fills it.

Phase 3 state: seven default sites read `const EmptyGoalSource()`, so goal words never showed in the live app. No planned task listed the home, lesson page, grammar page, Sheets list or `nav.dart`. Task 14 built the store but listed none of them.

Phase 4 resolution (landed tip `759715d`): Task 26 added `SharedGoalSource` and `sharedGoalSource()` in `lib/quiet_room/goals/goal_source.dart`. It reads the goal store of the signed-in, non-anonymous user, else `EmptyGoalSource`. Every former default now uses it, ten sites in all. `EmptyGoalSource` survives only as the class and the signed-out fallback.

What went wrong on the way, so the next phase avoids it:
- Task 25 added three new defaults (`TonightPanel`, `DailyLessonCard`, `QuietRoomTodayWidget`) with `EmptyGoalSource` while Task 26 was still pending. Task 26 had to find and migrate them.
- Task 15 built the goal tree, skill detail and All goals screens with their own `accountGoalSource()` in `lib/quiet_room/goals/account_goals.dart`, because the shared default did not exist yet. Task 26 did not list those files. A late-fix task migrated them, and `account_goals.dart` is gone at the tip.
- The header consumer list in `goal_source.dart` lagged each time. Three review rounds asked for it to be completed. The phase-close polish task finished it.

Rule: when a task adds a consumer with a default seam, list every default site in the task that owns the real implementation. If a screen lands before that task, give it a stub seam that the owning task is told to replace. Add the new screen to the owner's Files list at launch.
Also: `GoalTreeWidget` and `AllGoalsWidget` cache the resolved source for the life of the screen (`_source ??=`). After an account switch on a mounted screen, a reload still reads the old user's store. The old default behaved the same way, so no regression.

Recurrence, phase 3 of plan lessons-and-learning-tree: Task 12 added `SheetStudiedSwitch` in `studied_toggle.dart` with a `SharedGoalSource` default and named it in the `goal_source.dart` header. The seam test 'every reader defaults to the shared source' in `test/goal_source_seam_test.dart` did not list it. Two audit seats flagged it, and it is listed at the phase 3 tip (landed tip 2d789d3). The app path was safe, because `YourTree._studiedSwitch` passes the source explicitly. A default change would have failed no test. A late-fix pass also found that `YourTree` falls back with `widget.goals ?? const SharedGoalSource()` in `lib/quiet_room/tree/your_tree_widget.dart`, which a constructor read cannot show. A late-fix pass said `SessionWidget` does the same, but a Grep at the tip did not find that form. The seam test does not pin these nullable defaults. Rule: a new goal reader needs its seam-test entry in the same task.

Verify still present before acting: Grep `SharedGoalSource()` under `lib` @ phase 4 (ten default sites) and `account_goals.dart` absent. Read on the `_refinery` worktree of this run, whose HEAD `fad19b2` has the same tree as the landed tip (rung 2).
Related: [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]].

> archived 2026-12-23: resolved — moved to archive
