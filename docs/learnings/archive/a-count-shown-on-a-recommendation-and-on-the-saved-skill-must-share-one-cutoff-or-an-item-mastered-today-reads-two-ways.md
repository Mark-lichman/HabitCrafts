---
name: a-count-shown-on-a-recommendation-and-on-the-saved-skill-must-share-one-cutoff-or-an-item-mastered-today-reads-two-ways
description: "The goal setup recommendation counted an item Mastered today as already yours, but skill detail counts only items Mastered before the start day."
metadata:
  type: project
  keywords: [alreadyYoursOf, alreadyYours, already yours, masteredOn, startDay, goal_setup_widget, skill_detail_widget, recommendation count, same label two sites, cutoff, off by one day]
  provenance: code-verified
  slug: a-count-shown-on-a-recommendation-and-on-the-saved-skill-must-share-one-cutoff-or-an-item-mastered-today-reads-two-ways
  phase: 3
  tags: [goals, labels, plan-faithfulness, design-update]
  created: 2026-12-09
---

Task 10 (design-update phase 3) added "N of its M already yours" to each recommendation in goal setup. The plan paired it with the label on skill detail.

The first version of `alreadyYoursOf` in `lib/quiet_room/goals/goal_setup_widget.dart` counted any item with `masteredOn != null`. `alreadyYours` in `lib/quiet_room/goals/skill_detail_widget.dart` counts `masteredOn < skill.startDay`. `buildSmallGoal` sets `startDay` to today. So an item Mastered today showed "1 of its 2 already yours" on the recommendation and "0 already yours" on the saved skill's page. The worker report named the divergence and said both readings fit.

The fix landed before the tip. `alreadyYoursOf(ids, mastery, today)` takes a `today` argument and counts `day < today`. Its doc says a goal saved today starts today, so it matches skill detail. The call site passes `_today`. A test keeps the `masteredOn` 3 case and adds one item Mastered today that is not counted.

Rule: when one count appears on two screens, write both from one helper or one stated cutoff. A worker that sees two readings "fit" is flagging a user-visible mismatch. Pick the one that matches the sibling label.

Related: [[a-next-line-that-subtracts-mastered-from-studied-miscounts-when-a-mastered-item-has-no-studied-lesson]].

Grounding: Read of both functions on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Verify still present before acting: Grep `alreadyYoursOf` in `lib/quiet_room/goals/goal_setup_widget.dart` (line 152).

> archived 2026-12-23: resolved — moved to archive
