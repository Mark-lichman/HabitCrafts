---
name: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
description: "A timed-out Looks right save is now held on the page, but reopen and edit-during-hold gaps stay open."
metadata:
  type: project
  keywords: [SheetReviewer.confirm, Looks right, kSheetSaveTimeout, lean.json, stale write, retry race, _busy, _saving, PopScope, review widget, sheet_review_widget, kSheetReviewStillSavingLine, reopen, Back then reopen, edit during hold]
  provenance: code-verified
  slug: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
  phase: 4
  tags: [partly-open, race, flutter, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 3 task 5 bounded the Looks right save with `kSheetSaveTimeout` (30 s), as the operator ruled in the phase 2 left-open ask. See [[a-new-network-read-on-the-shared-lesson-seam-needs-a-timeout-on-every-read-and-a-sweep-of-its-sibling-reads-by-caller]].
The bound frees the screen. It does not cancel the first `confirm()` future.

The race, found in phase 3:
1. The first confirm times out while its Storage write of `lean.json` is still queued.
2. The learner taps Fix or Remove, then Looks right again, and a second `confirm()` starts.
3. Both read status review, and both write `lean.json`.
4. If the first write lands last, `lean.json` holds the older records while the status is ready, and a removed item returns to practice.

Phase 4 update: the phase 3 checkpoint ruled the hold, and task seed-2 built it.
`_SheetReviewPageState._saving` holds the first `confirm()` future. Looks right stays off until it settles. Back stays free.
A `whenComplete` side branch clears `_saving`, and a `kSheetReviewStillSavingLine` shows while the hold is on and `_busy` is false. A test covers a late settle.

Still open after land (operator asks, not ruled; each finding was raised by two or three audit seats):
- The hold dies with the page. Both call sites build a fresh `SheetReviewer` per open, so Back then reopen starts with `_saving` null. A second `confirm()` can overlap a first write that is still queued. The file header comment says two writes never overlap, which holds only while one page stays open. Fork: a per-uid-and-sheet holder that outlives the page, or reword the comments to name the gap.
- Fix and Remove stay live during the hold. `confirm()` encodes the doc when it calls the Storage write, so an edit made after the timeout cannot reach a first write already queued. If that write lands, the removed item joins practice. The new test removes an item during the hold and never reads the saved file. Fork: freeze Fix and Remove while `_saving` is set, or tell the learner after a late success.

Pattern for other saves: a timeout around a `Future` bounds the wait, not the work. If a retry writes the same key, hold the first future and disable the retry until it settles. Then ask where the hold lives. A hold in widget state does not outlive the widget.
Also assert the written bytes, not only the status, in a test of a late write.

Grounding: rung 2. The `_refinery` worktree of this run sits on the phase 4 integration branch at e23b1fd, whose merge into the working branch is the landed tip 129de18. The cwd checkout was branch exp/extraction-lab and was not used. Verify still present before acting: Grep `_saving` and `kSheetReviewStillSavingLine` in `lib/quiet_room/sheets/sheet_review_widget.dart` (found at lines 76, 270 and 339-358). `_fix` and `_remove` carry no `_saving` guard there.
