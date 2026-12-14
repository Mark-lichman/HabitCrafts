---
name: the-today-ready-line-appends-is-ready-to-a-can-do-sentence-because-the-model-has-no-short-skill-name
description: The plan example Food talk is ready assumes a short skill name that the goal model lacks
metadata:
  type: project
  keywords: [ready line, canDo, is ready, MAIN QUEST card, SmallGoal canDo, short skill name, PIN-5, Today card copy, operator ruling pending, plan example mismatch]
  provenance: code-verified
  slug: the-today-ready-line-appends-is-ready-to-a-can-do-sentence-because-the-model-has-no-short-skill-name
  phase: 1
  tags: [copy, plan-mismatch, goals, open-ask, design-update]
  created: 2026-12-08
---

The design-update plan, Task 1, words Today's MAIN QUEST ready line as "Food talk is ready". That example assumes a short skill name.
`SmallGoal` has no short name field. `canDo` is a full sentence, for example "I can use the words of lesson 3 in a short talk." (seeded by `SmallGoalDraft.fromSheet` in `lib/quiet_room/goals/goal_setup_widget.dart`). PIN-5 bars a model change, so the worker built the line as `'${ready.skill.canDo} is ready'`.
Real data renders "I can use the words of lesson 3 in a short talk. is ready". The test fixtures use the short `canDo` "Food talk", so no test sees it.

Status at the landed tip `77b94af`: still live and unruled. Audit rounds scored it Minor and parked it as an ask. The fork is "trim the period and keep `<can-do> is ready`" against "a label form such as `Ready: <can-do>`". The app already shows a can-do after a label in `milestone_reminder.dart`.
Rule: when a plan quotes UI copy built from a model field, read the field's doc and a real seeded value before copying the example. Give the test fixture a realistic value, here a sentence that ends in a period.

Grounding: Grep on the `_refinery` worktree, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `is ready` in `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart` (line 298 at the tip).

> archived 2026-12-14: resolved — moved to archive
