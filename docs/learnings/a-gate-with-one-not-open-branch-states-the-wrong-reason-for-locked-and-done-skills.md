---
name: a-gate-with-one-not-open-branch-states-the-wrong-reason-for-locked-and-done-skills
description: One closed-gate branch gave the Learning reason for a skill that was locked or already done
metadata:
  type: project
  keywords: [I did it, self assessment, selfAssessmentOpens, notReadyLines, skillStatus, locked skill, done skill, milestone reminder, wrong reason, gate message]
  provenance: code-verified
  slug: a-gate-with-one-not-open-branch-states-the-wrong-reason-for-locked-and-done-skills
  phase: 4
  tags: [goals, ux-copy, pattern, correctness]
  created: 2026-12-05
---

"I did it" opens only when nothing in the small goal is in Learning (`selfAssessmentOpens`). The first build sent every failing skill to one branch that said the skill opens when its items leave Learning, plus "0 items are still in Learning".
That reason is wrong for two other states. A locked skill is shut by a gate skill. A done skill needs no assessment. Both are reachable: the milestone reminder did not drop locked skills, and the `/quietRoomIDidIt?skill=` route reaches a done skill on reload.
The late fix added `notReadyLines` in `lib/quiet_room/goals/self_assessment_widget.dart`, which switches on `skillStatus` and gives one reason per state. It also made `milestoneRemindersOf` read `openSmallGoals()`.

Side effect, still an open decision: that change also drops the day-before key-phrase reminder for a locked skill. The spec says the day-before reminder shows the key phrase and sets no gate condition, and the real-world milestone can happen while the gate is shut.

Pattern: when a predicate has more than two failing states, write one message per state, and test each state. Do not reuse the common state's message for the rest.
The gate-name to can-do mapping now exists in two places, `notReadyLines` and the goal tree builder. Extracting it means editing `goal_tree_widget.dart`.

Verify still present before acting: Grep `List<String> notReadyLines(` in `lib/quiet_room/goals/self_assessment_widget.dart`, and `openSmallGoals()` in `milestoneRemindersOf` in `lib/quiet_room/goals/milestone_reminder.dart`. Both were still present on main on 2026-12-26. Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2).
