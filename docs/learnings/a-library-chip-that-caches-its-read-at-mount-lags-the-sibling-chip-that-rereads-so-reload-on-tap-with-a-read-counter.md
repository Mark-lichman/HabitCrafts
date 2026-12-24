---
name: a-library-chip-that-caches-its-read-at-mount-lags-the-sibling-chip-that-rereads-so-reload-on-tap-with-a-read-counter
description: "The Library Lessons chip kept the sheet list it read at mount, so it lagged Your tree and never retried a failed read."
metadata:
  type: project
  keywords: [Library chips, Lessons chip, stale list, cached sheets, _loadSheets, courseLessonSheets, reload on tap, read counter, LessonCatalog.changes, Your tree lag, failed read retry]
  provenance: code-verified
  slug: a-library-chip-that-caches-its-read-at-mount-lags-the-sibling-chip-that-rereads-so-reload-on-tap-with-a-read-counter
  phase: 3
  tags: [gotcha, state, library, sheets, navigation-and-journeys]
  created: 2026-12-23
---

Phase 3 task 1 turned the Library into four chips: Your tree, Lessons, Search and Resources. Your tree and Search rebuild with fresh state on each chip switch. The Lessons chip lists from a `_sheets` list that the Library widget reads once.

The Library read it in `initState` and again on `LessonCatalog.changes`. That notifier bumps only on a course manifest change. A sheet that turned ready, or a retried sheet, never bumped it.

Effects found by two audit seats (Major, correctness): a learner approves a first sheet in Your tree, taps Lessons, and sees "Nothing here yet" while Your tree draws that sheet. One failed read left `_sheetsFailed` true for the whole visit. The plan slice says Lessons lists the same lessons Your tree draws, so the lag broke the slice.

Fix at the tip: the chip tap calls `_loadSheets()` when the chip is Lessons. A `_sheetReads` counter drops a read that a newer read overtook. The old list stays on screen until the new read ends, so no spinner flashes. `test/library_hub_test.dart` has a group named "a tap on the Lessons chip reads the lessons again (#594)" with cases for a sheet that became ready, a read that failed then succeeded, and a later read that fails.

Rule: a parent that holds data for one child of a switch must refresh it when the switch selects that child, or the child must read its own data. A change notifier that covers one source does not cover the others. Test the tap order: Lessons, Your tree, Lessons.

Related: [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]] and [[a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account]].

Grounding: Read and Grep on the `_refinery` worktree whose HEAD equalled the landed tip ab34fc7 (rung 2). Verify still present before acting: Grep `_sheetReads` in `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart` and the group title in `test/library_hub_test.dart`.
