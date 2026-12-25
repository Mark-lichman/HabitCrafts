---
name: a-plan-row-that-opens-grammar-from-lesson-02-names-a-lesson-with-no-grammar-so-pick-the-fixture-by-asserting-the-catalog
description: "The plan row A1 named L02 for a Grammar test, but L02 holds no grammar, so the test used L26."
metadata:
  type: project
  keywords: [A1, L02, L26, sheet lesson page test, grammar fixture, plan names fixture lesson, SheetLessonPart, sheetLessonParts, catalog assertion, test fixture choice]
  provenance: code-verified
  slug: a-plan-row-that-opens-grammar-from-lesson-02-names-a-lesson-with-no-grammar-so-pick-the-fixture-by-asserting-the-catalog
  phase: 5
  tags: [plan-mismatch, tests, fixtures, navigation-and-journeys]
  created: 2026-12-23
---

Plan row A1 said Task 4's test opens Grammar from L02. In the test fixture catalog, L02 holds only words, so it shows Start lesson, Words and Review these. It has no grammar part and cannot open Grammar.

The worker opened Grammar from L26 instead. The test asserts `l26.number` is 26. It asserts the catalog holds a grammar item with `lesson == 26`. It asserts `sheetLessonParts(l26, catalog)` equals every `SheetLessonPart`. A separate case asserts the L02 grammar row is absent. This proved the A1 point: the sheet-to-number map is not needed. The plan-faithfulness seat called it a plan-literal divergence only.

Rule: when a plan row names a fixture lesson for a part test, check the fixture catalog for that lesson before writing the test. Pick the lesson by an assertion on the catalog, not by the plan's id. Keep a words-only lesson as the negative case.

Grounding: Read and Grep on the `_refinery` worktree of this run at integration tip b49b8c7, second parent of landed tip fa0071b (rung 2). Verify still present before acting: Grep `L26` and `L02` in `test/sheet_lesson_page_test.dart` (lines 170 to 290).
