---
name: the-goal-screens-have-no-in-app-link-so-a-learner-reaches-them-only-by-url
description: No plan task owned the link into All goals, so the goal tree opens only by direct route
metadata:
  type: project
  keywords: [All goals, quietRoomGoals, AllGoalsWidget, goal tree, entry point, navigation, quiet link, plan gap, journey step, nav.dart]
  provenance: code-verified
  slug: the-goal-screens-have-no-in-app-link-so-a-learner-reaches-them-only-by-url
  phase: 4
  tags: [goals, plan-mismatch, navigation, open-decision]
  created: 2026-12-05
---

Task 15 added the routes `/quietRoomGoals`, `/quietRoomGoalTree` and `/quietRoomSkill` in `lib/flutter_flow/nav/nav.dart`. The plan gave navigation placement to the implementer and named no task or screen for the link.
At the landed tip, a Grep of `lib` for `AllGoalsWidget.routeName` or `quietRoomGoals` finds only `nav.dart` and the widget's own file. No screen opens All goals.
Task 26 owns the Today and Japanese home files, so Task 15 could not add the link there. The test plan's phone step "Open the goal" needs a way in.
The audit marked it an open question: seed one task for a quiet link on the Japanese home and the signed-in Today screen, or leave the screens URL-only until Task 16, 24 or 17 adds an entry from the setup flow.

Rule: when a plan adds a screen, name the task that links to it, or the screen is a dead end. List the link on both the Japanese home and the signed-in Today screen, as [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]] explains.

The `/quietRoomGoals` route passes the web route smoke test, so a green route test does not prove a learner can reach it.

Verify still present before acting: Grep `AllGoalsWidget.routeName` and `quietRoomGoals` under `lib` @ phase 4. Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2). A later phase may have added the link.

> archived 2026-12-14: resolved — moved to archive
