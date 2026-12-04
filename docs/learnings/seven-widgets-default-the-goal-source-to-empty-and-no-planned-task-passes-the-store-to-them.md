---
name: seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them
description: Goal words never show in the app until a task wires the goal store into seven defaults
metadata:
  type: project
  keywords: [EmptyGoalSource, GoalSource, goal_source.dart, Task 14, goal store, goal words move, StudiedLessonToggle, LaunchSettings, QuietRoomJapaneseWidget, QuietRoomLibraryWidget, wiring gap, default seam]
  provenance: code-verified
  slug: seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them
  phase: 3
  tags: [goals, plan-mismatch, wiring, cascading-impact]
  created: 2026-12-04
---

`GoalSource` feeds the daily lesson and the Studied toggle notice ("3 goal words move from new to practice"). Until a goal store implements it, every consumer defaults to `const EmptyGoalSource()`.
At the landed tip there are seven default sites in `lib`: `quiet_room_grammar_widget.dart`, `quiet_room_japanese_widget.dart` (the home), `lesson_page_widget.dart`, `relaunch.dart` (`LaunchSettings`), and three in `studied_toggle.dart`.
The notice is built and tested with a fake source, so Phase 3 meets its slice. In the live app it reads a plain count and never names goal words.

Plan gap: Task 14's Files list names only the goal store, its test, the rules and the delete script. Its slice says the store implements `GoalSource` "for the daily lesson". No planned task lists the home, lesson page, grammar page, Sheets list or `nav.dart`.
`QuietRoomLibraryWidget` builds `StudiedSheetsList(query: _query)` and has no `goals` field, so passing the store "to StudiedSheetsList" cannot reach it from there.
The header comment in `lib/quiet_room/goals/goal_source.dart` (lines 8 to 11) lists six of the seven sites and omits the home, which is the path that feeds the daily lesson. The polish task rewrote it and the audit asked for the home to be added. It was not.

Rule: when a task adds a consumer with a default seam, list every default site in the task that owns the real implementation. Name the owner in the plan, or widen that task's Files at launch.
Operator question left open: which task passes the stored `GoalSource` to the toggles and the home. Task 14 or a Phase 4 seeded task are the options.

Verify still present before acting: Grep `const EmptyGoalSource()` under `lib` @ phase 3 (seven hits plus the class). Read on the `_refinery` worktree of this run, whose HEAD was `508225b` (rung 2).
Related: [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]].
