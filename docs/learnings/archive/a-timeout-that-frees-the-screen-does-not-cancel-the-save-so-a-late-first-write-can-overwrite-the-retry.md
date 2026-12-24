---
name: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
description: "A timed-out Looks right save is held in a static map that outlives the page, and Fix and Remove lock while it runs."
metadata:
  type: project
  keywords: [SheetReviewer.confirm, Looks right, kSheetSaveTimeout, lean.json, stale write, retry race, _inFlight, _locked, _saving, _watch, PopScope, review widget, sheet_review_widget, kSheetReviewStillSavingLine, reopen, Back then reopen, edit during hold]
  provenance: code-verified
  slug: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
  phase: 5
  tags: [resolved, race, flutter, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 3 task 5 bounded the Looks right save with `kSheetSaveTimeout` (30 s), as the operator ruled in the phase 2 left-open ask. See [[a-new-network-read-on-the-shared-lesson-seam-needs-a-timeout-on-every-read-and-a-sweep-of-its-sibling-reads-by-caller]].
The bound frees the screen. It does not cancel the first `confirm()` future.

The race, found in phase 3:
1. The first confirm times out while its Storage write of `lean.json` is still queued.
2. The learner taps Fix or Remove, then Looks right again, and a second `confirm()` starts.
3. Both read status review, and both write `lean.json`.
4. If the first write lands last, `lean.json` holds the older records while the status is ready, and a removed item returns to practice.

Phase 4 built the hold in widget state: `_SheetReviewPageState._saving` held the first future. Two gaps stayed open: the hold died with the page, and Fix and Remove stayed live.

Resolved in phase 5, task seed-2:
- `SheetReviewer._inFlight` is a static map keyed by Firestore, uid and sheet id. It outlives the page and the reviewer, so Back then reopen finds the first save through `saving(sheetId)`.
- A second `confirm()` for the same key waits for the first save to settle, then runs. Two writes of the lean file never overlap.
- `_locked` is `_busy || _saving != null`. Looks right, Fix and Remove all read it, so an edit cannot be made during the hold.
- `_watch` rebuilds the page when the held save settles, and follows a chained save.

Left as it is: a save that fails after the bound reports nothing. The page that started it reported only the timeout, and the `_watch` doc now says so.

Pattern for other saves: a timeout around a `Future` bounds the wait, not the work. If a retry writes the same key, hold the first future where the retry can find it. A hold in widget state does not outlive the widget. A static map keyed by owner and target does.
Also assert the written bytes, not only the status, in a test of a late write. Test the reopen case, because both call sites build a fresh page.

Grounding: rung 2, the `_refinery` worktree of this run on the phase 5 integration branch, whose reflog tip is the landed tip. Verify still present before acting: Grep `_inFlight`, `_locked` and `_watch` in `lib/quiet_room/sheets/sheet_review_widget.dart` (found at lines 185, 311 and 326 at phase 5).

> archived 2026-12-23: resolved — moved to archive
