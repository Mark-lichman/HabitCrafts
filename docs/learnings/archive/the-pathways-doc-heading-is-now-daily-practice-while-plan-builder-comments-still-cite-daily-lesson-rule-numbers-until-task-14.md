---
name: the-pathways-doc-heading-is-now-daily-practice-while-plan-builder-comments-still-cite-daily-lesson-rule-numbers-until-task-14
description: Resolved in phase 4, Task 14 cleared every daily lesson name after Task 2 renamed the spec heading
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-0
  type: project
  keywords: [Daily lesson, Daily practice, plan_builder.dart, heading rename, dangling citation, NO-DAILY-LESSON, End state 10, Task 14, japanese-lessons.md]
  provenance: code-verified
  slug: the-pathways-doc-heading-is-now-daily-practice-while-plan-builder-comments-still-cite-daily-lesson-rule-numbers-until-task-14
  phase: 0
  tags: [docs, rename, sibling-task, cross-phase]
  created: 2026-12-16
---

Phase 0 Task 2 renamed the spec section in `docs/learning-and-mastery-pathways.md` from "Daily lesson" to "Daily practice". The heading at the landed tip is `## Daily practice`.
`lib/components/pages/quiet_room_mastery/plan_builder.dart` still cites "Daily lesson" at its header and in three constant comments, each with a rule number. `docs/japanese-lessons.md` still has `### The daily lesson`.
Plan Task 14 owns both files and the rename. Until it lands, a reader who follows "Daily lesson rule 5" finds no such section.

End state 10 (`NO-DAILY-LESSON`) is the guard. It greps `lib test docs` for "daily lesson" in any spelling, so Task 14 must clear every hit, including the rule numbers in comments.
When Task 14 renames, keep the rule numbers in step with the new section. The rules renumber if the lesson rules sit between them.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it]].

Grounding: read on the `_refinery` worktree for this run, HEAD equal to the landed tip 46c3fb5 (rung 2). Verify still present before acting: Grep `Daily lesson` in `lib/components/pages/quiet_room_mastery/plan_builder.dart`. If Task 14 has landed, this lesson is resolved.

Resolved in phase 4 (Task 14, landed tip e2ca5a0, read at its source tree 045e9b0, rung 2): a case-insensitive Grep for `daily lesson` in `lib/components/pages/quiet_room_mastery/plan_builder.dart` finds nothing. The End state 10 check printed `NO-DAILY-LESSON` in three gate audits. The task took five audit rounds, because each round found another wording (a doc line wrapped across two lines hid "lessons a week" from a one-line grep).
- The grep floor names only "daily lesson". Bare "today's lesson" learner strings survived. See [[learner-strings-that-say-todays-lesson-for-the-daily-practice-survive-the-daily-lesson-rename-until-an-operator-ruling]].

> archived 2026-12-23: resolved — moved to archive
