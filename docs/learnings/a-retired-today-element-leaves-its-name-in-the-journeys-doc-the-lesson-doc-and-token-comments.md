---
name: a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments
description: Removing Today's habit card and day dots left claims in three docs and a token comment no task owned
metadata:
  type: project
  keywords: [habit card retired, 14-day dots, Today day row, journeys.md, japanese-lessons.md, radiusMd comment, stale doc, phaseClose absorb, nav.dart comment, streak.dart orphan, removed element straggler]
  provenance: code-verified
  slug: a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments
  phase: 1
  tags: [docs, comments, plan-mismatch, cascading-impact, design-update]
  created: 2026-12-08
---

Task 1 retired Today's habit card, "Add a habit" and the 14-day dot row. Task 5 dropped the review date from result cards. Neither slice listed the docs and comments that named those things. Audits found the claims after each diff and routed them as `phaseClose` absorb.

What the phase fixed: the `docs/japanese-lessons.md` Clear-card line now reads "Clear shows no review date (#324)". The `nav.dart` homePage route comment no longer blames a habits query.
Still live at the landed tip `77b94af`:
- `docs/japanese-lessons.md` line 800 says the listening bars are "the same small mark as the dots of the Today day row". That row no longer exists.
- `docs/testing/journeys.md` line 73 sends J3 from `/homePage` to "Create Habit", and line 86 says "The new habit appears in the home list". Today has no habit surface. The p1-polish audit named lines 73, 86 and 118 and the polish diff did not touch the file.
- `lib/flutter_flow/quiet_room.dart` line 541 labels `radiusMd` "habit card, all cards". True for "all cards". Informational only.
- `lib/components/pages/quiet_room_today/streak.dart` has no importer in `lib` after Today dropped it. Only `test/streak_test.dart` reads it. Removing it is the operator's call.
- The legacy `lib/components/pages/home_page/home_page_widget.dart` still queries habits. It is not Today.

Rule: when a task removes a screen element, grep its distinctive words ("habit card", "Add a habit", "day row", "dots") across `lib`, `test` and `docs`, with `docs/testing` included. The journeys doc is a test script in prose and rots the same way.
A polish task that edits one comment is not a sweep. Compare its diff to the audit's file list.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]], [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]].

Grounding: Grep on the `_refinery` worktree, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `Create Habit` in `docs/testing/journeys.md` and `Today day row` in `docs/japanese-lessons.md`.
