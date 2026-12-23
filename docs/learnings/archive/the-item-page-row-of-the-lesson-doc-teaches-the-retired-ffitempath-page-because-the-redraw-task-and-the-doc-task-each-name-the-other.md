---
name: the-item-page-row-of-the-lesson-doc-teaches-the-retired-ffitempath-page-because-the-redraw-task-and-the-doc-task-each-name-the-other
description: "The Item page row in docs/japanese-lessons.md still names the state chip and check circles that task 11 removed."
metadata:
  type: project
  keywords: [docs/japanese-lessons.md, Item page row, FFItemPath, check circles, state chip, tick dots, StageChip, status band, LTItem, phaseClose, doc lag, Task 8]
  provenance: code-verified
  slug: the-item-page-row-of-the-lesson-doc-teaches-the-retired-ffitempath-page-because-the-redraw-task-and-the-doc-task-each-name-the-other
  phase: 5
  tags: [open, docs, plan-mismatch, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 5 task 11 redrew the item page from board LTItem. The page now draws a stage chip, a status band, and a tree with format pills and Check 1 to 3 rows. It draws no state chip, no tick-dot row and no check circles.
The Item page row of `docs/japanese-lessons.md` still says the page is "as the FFItemPath board draws it" with a state chip, tick dots and check circles.

Every audit round of task 11 flagged it as a phase-close absorb, a Minor, from six sets of seats. It was not fixed before land. The task's Files excluded the doc. Task 8 owns the file in Phase 6, but its slice names only the runbook, deploy doc and version. The plan note at line 307 moves only the D21 stage words to plan 3.
Task 10 did edit one sentence of the same doc in this phase, so a per-task row edit is the working pattern.

Other comment lag from the same redraw, all outside the diffs: the headers of `progress_marks.dart` and `progress_dots_info.dart`, the `itemStateLabel` doc in `probe_widgets.dart`, the `skillItemLabel` comment in `skill_detail_widget.dart`, and flower words in the titles of `test/your_tree_test.dart`.

Rule: a plan that retires a page element should list the doc row that describes it in a task's Files. Grep the doc for the element names when the plan is written. This repeats [[a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments]] and [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Grep `FFItemPath` in `docs/japanese-lessons.md` (found on line 151 at phase 5).

> archived 2026-12-23: resolved — moved to archive
