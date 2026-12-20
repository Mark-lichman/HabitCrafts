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

Task 4 of sheet-upload-and-extraction phase 2 joined a learner's ready sheets into `courseLessonSheets`. Home, Your tree, the lesson session page and the daily launch all read that one seam.
Before the task, the seam read only the cached course. After it, every call waited on a `jp_materials` Firestore read and a Storage read per ready sheet. This ran for every signed-in account, even while `kSheetUploadReady` was false.

Audit found four gaps over three rounds. All four were absorbed before land, so read them as patterns:
1. The new reads had no timeout. The course source already bounds its own reads with `manifestTimeout` (10 s). A stalled read held every lesson load and broke the launch comment that a failed course load never stops the day's plan. A hang does not fail, so a catch does not help.
2. The per-sheet reads ran in a `for` loop with `await`. Each had its own bound, so N stalled sheets cost 10 s plus 10 s times N. The fix reads them with `Future.wait`, which keeps id order, so the sheets stay oldest first.
3. The fix commit said its sibling sweep found the other `jp_materials` reads run only on a user tap. That was false. Your tree calls `SheetReviewer.waiting()` on every load, with no bound. A later round bounded it with `waitingTimeout`.
4. The tests injected a fake into `withReadySheets`, so no test failed if `courseLessonSheets` stopped joining ready sheets. The fix added `debugReadySheetLeanOverride`, as `report_caught.dart` does for its crash recorder.

Rule: when a task adds a network read to a shared load, bound every read, read the independent ones together, and sweep the sibling reads by grepping their callers. Do not trust a sweep note that says "runs only on a tap". Add one test that goes through the real seam, not the helper under it.
A bound frees the screen but a late write can still land. For a confirm step that bound is an open operator question, see the unresolved item below.

Left open at land (an operator ask, not ruled): `SheetReviewer.confirm` and the Looks right tap have no timeout, and `PopScope(canPop: !_busy)` holds Back while it waits. An offline learner may wait out the SDK retry window. Both forks have a cost, so an operator must choose. The retry window length is not verified.

Phase 3 update (audit-sourced): the confirm is now bounded by `kSheetSaveTimeout` (30 s), and the late first write became an ask, see [[a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry]]. Phase 4 built the ruled hold on that ask, and two narrower asks stay open there. Phase 3 also added a ready-sheet read to every sync, see [[a-replay-lookup-that-reads-the-network-holds-the-whole-sync-when-the-read-fails]].

Related: [[a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller]].

Grounding: rung 2 (the `_refinery` worktree of this run, whose gate-audit pins name the tip d746cff). Verify still present before acting: Grep `debugReadySheetLeanOverride` and `Future.wait` in `lib/quiet_room/course_source_firebase.dart` (lines 247-311), and `waitingTimeout` in `lib/quiet_room/tree/your_tree_widget.dart` (line 519).
