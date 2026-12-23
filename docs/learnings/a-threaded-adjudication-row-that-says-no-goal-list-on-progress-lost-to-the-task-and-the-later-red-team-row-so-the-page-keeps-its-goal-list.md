---
name: a-threaded-adjudication-row-that-says-no-goal-list-on-progress-lost-to-the-task-and-the-later-red-team-row-so-the-page-keeps-its-goal-list
description: The Progress page keeps its goal list, though the 2026-12-18 D14 row said it had none
metadata:
  type: project
  keywords: [D14, Progress page, kQuestLogTitle, goal list, Other goals, all_goals_widget, adjudication row, cross-rung conflict, red team 2026-12-19, plan 3 Progress redesign, quest_log_test]
  provenance: code-verified
  slug: a-threaded-adjudication-row-that-says-no-goal-list-on-progress-lost-to-the-task-and-the-later-red-team-row-so-the-page-keeps-its-goal-list
  phase: 6
  tags: [war, adjudication, plan-mismatch, progress]
  created: 2026-12-22
---

Fact: the Progress page keeps the goal list. It is the only list of paused, dropped and done goals.

Conflict: the threaded adjudication row for D14 (2026-12-18) said the page shows "Core skills and Study record, titled Progress, with no goal list". Three higher sources said otherwise. Task 14r's instruction said the page is titled Progress and "nothing else on it changes". Plan D14, revised at the red team, keeps the goal list. The red-team report row of 2026-12-19 says the same.

Result: the diff only retitled the page. Every audit round of Task 14r (at least six) recorded the contradiction as a Nit under the ADR 0041 conflict rule. No code changed. The stale row text was never retired, so each seat found it again.

State at landed tip `66e120e`: `lib/quiet_room/goals/all_goals_widget.dart` sets `kQuestLogTitle = 'Progress'` and still draws the goal list ("Your goals" or "Other goals"). `test/quest_log_test.dart` asserts `goal-main`, "Other goals", Core skills and `goals-study-record` still show.

Rule: when a later ruling reverses an earlier adjudication row, edit or strike the old row at the checkpoint. Otherwise every audit seat re-reports it. Plan 3 redesigns Progress and settles the goal list. Read the 2026-12-19 red-team row before it changes the page.

Grounded on the `_refinery` worktree of this run, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `kQuestLogTitle` and `Other goals` in `lib/quiet_room/goals/all_goals_widget.dart`.
