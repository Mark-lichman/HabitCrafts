---
name: a-new-network-read-on-the-shared-lesson-seam-needs-a-timeout-on-every-read-and-a-sweep-of-its-sibling-reads-by-caller
description: "A ready-sheet read added to the lesson load needed a timeout, concurrent reads, and a caller sweep that a fix note got wrong."
metadata:
  type: project
  keywords: [courseLessonSheets, withReadySheets, ReadySheets, readySheetLean, timeout, stalled read, Future.wait, waiting(), SheetReviewer, your_tree_widget, manifestTimeout, jp_materials, shared seam, debugReadySheetLeanOverride]
  provenance: code-verified
  slug: a-new-network-read-on-the-shared-lesson-seam-needs-a-timeout-on-every-read-and-a-sweep-of-its-sibling-reads-by-caller
  phase: 2
  tags: [pattern, flutter, firebase, sheet-upload-and-extraction, resolved]
  created: 2026-12-20
---

Rule: when a task adds a network read to a shared load, bound every read, read the independent ones together, and sweep the sibling reads by grepping their callers. Do not trust a sweep note that says "runs only on a tap". Add one test that goes through the real seam, not the helper under it.

Why: sheet-upload-and-extraction phase 2 joined a learner's ready sheets into `courseLessonSheets`, the one seam that Home, Your tree, the lesson session page and the daily launch all read. Every call then waited on a `jp_materials` Firestore read and a Storage read per ready sheet, for every signed-in account. Audit found four gaps:
1. No timeout. A hang does not fail, so a catch does not help. A stalled read held every lesson load.
2. Per-sheet reads ran in a `for` loop with `await`, so N stalled sheets cost N bounds in a row.
3. The fix note said the other `jp_materials` reads run only on a tap. That was false: Your tree calls `SheetReviewer.waiting()` on every load.
4. Tests injected a fake into `withReadySheets`, so no test failed if `courseLessonSheets` stopped joining ready sheets.

Fixed before land, all on main: the reads match the course source's own `manifestTimeout`, the per-sheet reads use `Future.wait` (which keeps id order, so sheets stay oldest first), Your tree bounds its read with `YourTree.waitingTimeout`, and `debugReadySheetLeanOverride` lets a test go through the real seam. The confirm step is now bounded by `kSheetSaveTimeout` (30 s) in `lib/quiet_room/sheets/sheet_review_widget.dart`.

How to apply: a bound frees the screen, but a late write can still land. See [[a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry]]. A ready-sheet read on every sync has the same risk, see [[a-replay-lookup-that-reads-the-network-holds-the-whole-sync-when-the-read-fails]].

Related: [[a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller]].

Verify still present before acting: Grep `debugReadySheetLeanOverride` and `Future.wait` in `lib/quiet_room/course_source_firebase.dart`, and `waitingTimeout` in `lib/quiet_room/tree/your_tree_widget.dart` (the `YourTree` constructor).
