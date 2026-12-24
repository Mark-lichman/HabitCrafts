---
name: a-nullable-catalog-parameter-doc-goes-stale-at-each-layer-that-forwards-null-so-sweep-null-loads-the-shipped-catalog-by-grep
description: "A no-course load fallback left the doc line Null loads the shipped catalog stale on each widget that forwards null."
metadata:
  type: project
  keywords: [Null loads the shipped catalog, loadOrNoCourse, courseItemLookup, no course fallback, nullable parameter doc, stale doc comment, sheets-only account, CourseNoMaterial, doc sweep by grep]
  provenance: code-verified
  slug: a-nullable-catalog-parameter-doc-goes-stale-at-each-layer-that-forwards-null-so-sweep-null-loads-the-shipped-catalog-by-grep
  phase: 3
  tags: [gotcha, docs, comments, catalog, navigation-and-journeys]
  created: 2026-12-23
---

An account whose only material is a sheet has no course catalog. The loaders now return none for it: `ItemCatalog.loadOrNoCourse` and `courseItemLookup` (see [[an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial]]). Each widget parameter doc that said "Null loads the shipped catalog" then lagged its own null path.

The phase 3 polish task fixed some. The worker's sweep named only the `JpGrammarData.load()` callers and the topics docs. The correctness seat then found three more with the same wording: `TodayWidget.catalog` and `DailyPracticeCard` in `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, the lookup doc in `lib/quiet_room/lessons/lesson_session_page.dart`, and the lookup doc in `lib/quiet_room/tree/your_tree_widget.dart`. All three were Nits in files outside the task diff. A second polish round fixed them and the terminal audit approved.

Rule: when a loader gains a fallback, grep the exact doc phrase across `lib` and check each hit against which loader its null path calls. A docs sweep by caller misses a layer that only forwards null. The right wording at the tip is "Null loads the shipped catalog, or none for an account with no course".

Unchecked at the tip: other lines with the bare phrase remain, for example in `lib/quiet_room/goals/skill_detail_widget.dart` and `lib/quiet_room/goals/starter_tree_widget.dart`. This note does not claim they are wrong. Check each against its loader before acting.

Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]] and [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: Read and Grep on the `_refinery` worktree whose HEAD equalled the landed tip ab34fc7 (rung 2). Verify still present before acting: Grep `Null loads the shipped catalog` in `lib`.
