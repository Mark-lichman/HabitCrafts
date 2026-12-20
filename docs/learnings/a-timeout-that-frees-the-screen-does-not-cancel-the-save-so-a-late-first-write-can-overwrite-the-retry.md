---
name: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
description: "After the Looks right save times out, a retry can race the first write, and the late first write may restore removed items."
metadata:
  type: project
  keywords: [SheetReviewer.confirm, Looks right, kSheetSaveTimeout, lean.json, stale write, retry race, _busy, PopScope, review widget, sheet_review_widget, open ask]
  provenance: agent-unverified
  slug: a-timeout-that-frees-the-screen-does-not-cancel-the-save-so-a-late-first-write-can-overwrite-the-retry
  phase: 3
  tags: [open-ask, race, flutter, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 3 task 5 bounded the Looks right save with `kSheetSaveTimeout` (30 s), as the operator ruled in the phase 2 left-open ask. See [[a-new-network-read-on-the-shared-lesson-seam-needs-a-timeout-on-every-read-and-a-sweep-of-its-sibling-reads-by-caller]].
The bound frees the screen. It does not cancel the first `confirm()` future.

The race, from one audit seat:
1. The first confirm times out while its Storage write of `lean.json` is still queued.
2. The learner taps Fix or Remove, then Looks right again. `_looksRight` guards only on `_busy`, so a second `confirm()` starts.
3. Both read status review, and both write `lean.json`.
4. If the first write lands last, `lean.json` holds the older records while the status is ready, and an item the learner removed returns to practice.

This differs from the late-write consequence the carried defect named, which was the retry showing not in review.

Open ask, not ruled at land. Accept the race as part of the ruled bound and name it in the file comment, or keep Looks right disabled after a timeout until the first future settles, with Back left free. The seat suggested holding the first future in state.
No later audit in the phase names this item, and the ask has no recorded ruling. Treat it as open.

Pattern for other saves: a timeout around a `Future` bounds the wait, not the work. If a retry writes the same key, hold the first future and disable the retry until it settles.

Grounding: not read at the landed tip. No rung reached it: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. The claim rests on one audit finding at pin 43c5388. Verify still present before acting: Grep `_looksRight` in `lib/quiet_room/sheets/sheet_review_widget.dart`.
