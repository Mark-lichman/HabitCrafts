---
name: a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments
description: Removing Today's habit card and day dots left claims in three docs and a token comment no task owned
metadata:
  type: project
  keywords: [LibraryPageWidget plus button, QuietRoomLibraryWidget, habit card retired, 14-day dots, Today day row, journeys.md, japanese-lessons.md, radiusMd comment, stale doc, phaseClose absorb, nav.dart comment, streak.dart orphan, removed element straggler]
  provenance: code-verified
  slug: a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments
  phase: 1
  tags: [docs, comments, plan-mismatch, cascading-impact, design-update]
  created: 2026-12-08
---

Task 1 retired Today's habit card, "Add a habit" and the 14-day dot row. Task 5 dropped the review date from result cards. Neither slice listed the docs and comments that named those things. Audits found the claims after each diff and routed them as `phaseClose` absorb.

What the phase fixed: the `docs/japanese-lessons.md` Clear-card line now reads "Clear shows no review date (#324)". The `nav.dart` homePage route comment no longer blames a habits query.
Still live at the landed tip `77b94af`:
- Resolved by the phase 2 landed tip `ae7431d`: `docs/japanese-lessons.md` no longer says the listening bars match "the Today day row". Grep `Today day row` finds nothing in `docs` outside the learnings files.
- Resolved in phase 2 (Task 18): `docs/testing/journeys.md` J3 no longer starts a habit from `/homePage`, and step 6 now reads "appears in the profile 'Your habits' panel". Grep `Create Habit` finds nothing at the phase 2 tip `934fa09`.
- Phase 2 audit pattern, fixed before land: the first J3 edit said the plus button on the bottom nav of `/libraryPage` opens `/createHabitPage`. `lib/flutter_flow/nav/nav.dart` builds `QuietRoomLibraryWidget` for `libraryPage`, and that widget has no plus button. Only `/progressPage` has one. Check each control a doc names against the widget the route builds, not against a legacy widget of a similar name.
- Resolved in the phase 2 polish task: `lib/flutter_flow/quiet_room.dart` line 541 now reads `// all cards`. The polish task's first sibling sweep grepped "day row" alone and missed it. An auditor found "habit card" with a second grep. Sweep each distinctive phrase of the removed element, not one.
- `lib/flutter_flow/quiet_room.dart` line 202 says "A finished habit gives up its fill". It quotes the design spec on inversion, names no retired widget, and the terminal pass left it. Habit as a concept still exists (the You page lists habits).
- `lib/components/pages/quiet_room_today/streak.dart` has no importer in `lib` after Today dropped it. Only `test/streak_test.dart` and a comment in `local_day.dart` name it. Its line 1 still says "Extracted from the widget". Removing it is the operator's call, and it is still open at `ae7431d`.
- The legacy `lib/components/pages/home_page/home_page_widget.dart` still queries habits. It is not Today.

Rule: when a task removes a screen element, grep its distinctive words ("habit card", "Add a habit", "day row", "dots") across `lib`, `test` and `docs`, with `docs/testing` included. The journeys doc is a test script in prose and rots the same way.
A polish task that edits one comment is not a sweep. Compare its diff to the audit's file list.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]], [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]].

Grounding: Grep on the `_refinery` worktree, HEAD equal to the landed tip (rung 2). Phase 2 grounding: rung 2 again, the `_refinery` worktree of the design-update run, branch ref equal to `8d3ec59`, the second parent of the landed merge `ae7431d`. Verify still present before acting: Grep `streak.dart` under `lib` and `test` (expect `local_day.dart`, `streak_test.dart` and the file itself).

> archived 2026-12-23: resolved — moved to archive
