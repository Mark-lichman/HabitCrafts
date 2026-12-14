---
name: the-i-did-it-celebration-lists-one-conversation-point-where-the-ffassess-board-lists-three-lines
description: "plusOneLines returns one +1 Conversation line, while the FFAssess board draws Words, Grammar and Conversation lines."
metadata:
  type: project
  keywords: [plusOneLines, celebration, I did it, FFAssess board, +1 Conversation, pointsForGoal, Words Grammar lines, colour dots, backstop row 1, open ruling, board mismatch]
  provenance: code-verified
  slug: the-i-did-it-celebration-lists-one-conversation-point-where-the-ffassess-board-lists-three-lines
  phase: 2
  tags: [plan-mismatch, design, goals, design-update]
  created: 2026-12-09
---

Ruled on 2026-12-09 (Phase 2 ruling, Mark, recorded in the Task 12 slice of `docs/plans/2026-12-06-design-update.md` on the design-plan branch): the celebration also lists the skill's Words and Grammar lines with their colour dots, counted from the skill's items and their Mastered state, with the board copy "The rest count the day each is Mastered". That work is assigned to Task 12 in phase 3. At the phase 2 landed tip `ae7431d`, `plusOneLines` still returns the one Conversation line, as the paragraphs below describe.

Original gap, from the phase 2 audit. The plan says the "I did it" celebration lists the +1 lines with skill colour dots. The board file FFAssess panel 4 shows three dotted lines: Words ("The rest count the day each is Mastered"), Grammar, and "+1 Conversation (you said)".

`plusOneLines` in `lib/quiet_room/goals/self_assessment_widget.dart` returns one constant line, Conversation with the "you said" tag. Its comment gives the reason: `pointsForGoal` counts an item on the day it reaches Mastered, so a done can-do adds one Conversation point and nothing else. The worker's reading is correct for the points rules and for the plan's literal text. A single dot makes "skill colour dots" thin.

The audit raised an ask with two forks: keep one honest line, or add the board's Words and Grammar lines counted from the skill's items and their Mastered state. The operator took the second fork.

Rule: when a screen lists "what this adds", build each line from the same rule that scores it. A line copied from the board that the rules do not support would claim points that do not exist. If the operator wants the board's lines, use its own copy ("The rest count the day each is Mastered") for items not yet counted.
Related: [[goal-pace-math-compares-unmet-tools-to-8-new-a-day-though-the-lesson-teaches-2-a-day]].

Grounding: Read on the `_refinery` worktree of the design-update run, branch ref equal to `8d3ec59`, the second parent of the landed merge `ae7431d` (rung 2). Verify still present before acting: Grep `plusOneLines` in `lib/quiet_room/goals/self_assessment_widget.dart`.

> archived 2026-12-14: resolved — moved to archive
