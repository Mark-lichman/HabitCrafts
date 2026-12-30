---
name: library-page-numbers-and-little-tree-pill-page-numbers-are-two-copies-of-one-rule-held-together-by-a-drift-test
description: Library page numbers and Little tree pill page numbers copy one rule, and a test holds the copies together
metadata:
  type: project
  keywords: [sheetPageNumbers, lessonPillLabelsOf, page position, page number, drift test, shown sheets, hidden page, sheetSkill id, Library Lessons, Little tree pill, stale worker report]
  provenance: code-verified
  slug: library-page-numbers-and-little-tree-pill-page-numbers-are-two-copies-of-one-rule-held-together-by-a-drift-test
  phase: 5
  tags: [war, library, tree, sheets, pattern]
  created: 2026-12-29
---

A page's position is its place among every sheet of its upload, in list order from 1. Pages of one upload share `sheetSkill.id`.
Two functions compute it. `lessonPillLabelsOf` in `lib/quiet_room/tree/lesson_pill.dart` numbers Little tree pills. `sheetPageNumbers` in `lib/quiet_room/sheets/sheet_list_widget.dart` numbers Library > Lessons headers.
Both count hidden pages too, so a page with no lesson keeps its place. A lean page can have no lesson when the builder cuts no part for a page with no tries.
Only the trigger differs. The Library shows a number only when two or more shown sheets share an upload. The pill adds one when two or more pills of a branch share a sheet name.

Task seed-3 first counted shown sheets only. Two audit seats found the Library and the tree then name one page two ways, "page 2" and "page 3". A fix round changed the count to the whole upload.
The worker report still says "I count only shown sheets". It describes the first commit. The code and tests at the tip number the whole upload. Trust the pinned code over the report after a fix round.

The test 'Library page numbers match the Little tree pill labels' in `test/library_lessons_test.dart` holds the two copies together. If you change one rule, change both, or merge them into one helper.
A shared helper was left out because the task did not own `lib/quiet_room/tree/lesson_pill.dart`. The merge belongs after the pill label work lands.

Related: [[library-lessons-shows-one-header-and-menu-per-page-so-a-multi-page-upload-repeats-the-same-header-and-own-sheets-get-no-studied-switch]].
Verify still present before acting: `sheetPageNumbers` and `lessonPillLabelsOf` at the paths above @ phase 5 (landed tip 93668fda, read from the refinery worktree whose branch ref equals the tip).
