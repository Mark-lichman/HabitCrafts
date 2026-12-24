---
name: a-tree-redrawn-from-stage-growth-shows-a-mastered-item-after-a-miss-as-three-passed-checks-beside-a-band-that-reads-zero-of-three
description: "A redrawn item tree read stage growth, so a Mastered item after a miss drew every check passed."
metadata:
  type: project
  keywords: [item_tree_widget, itemGrowthOf, petals, kChecksToMaster, waitsForCheck, checksPassedOf, Mastered after miss, Check 1 to 3, status band, known for good, one stage one count, LTItem, End state 9]
  provenance: code-verified
  slug: a-tree-redrawn-from-stage-growth-shows-a-mastered-item-after-a-miss-as-three-passed-checks-beside-a-band-that-reads-zero-of-three
  phase: 5
  tags: [item-page, regression, plan-faithfulness, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 5 task 11 redrew the item page from board LTItem. The tree drew each Check row as passed when `i < growth.petals`.
`itemGrowthOf` sets petals to `kChecksToMaster` for every Mastered item. A miss after Mastered keeps the status and resets `state.checks` to 0 (`MasteryState.waitsForCheck`).
So the band read "Mastered, 0 of 3 checks", the rule line read the next-check line, and Still to do read "3 more checks". The tree beside them drew all three checks passed.
The retired page drew `CheckCircles(checks: s.checks)` and was right. The redraw lost that, and the task also removed the test case that asserted it. Three audit seats rated it Major, and it chained to End state 9 ("the counts agree").

The fix, round 1: `checksPassedOf(growth, state:)` returns `state.checks` when the stage is blossom and the state waits for a check. The check rows, the Fruit line and the Check 1 window all read it. Round 2 added two follow-ons from the same split: Check 1 reads "after the miss" for that state, and the Full tree row says "known for good" only when every check is held.

Pattern: when a redraw derives marks from a stage model, list every state where the stage and the stored count disagree. A reset after Mastered is one. Keep one function that both the band and the marks read. Then keep, in the rewritten test, the count assertion of every case the redraw touches.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Not settled by any audit seat: End state 11, the screenshot match with board LTItem. No board image is in the repo, and each read-only seat judged structure only.

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Grep `checksPassedOf` in `lib/quiet_room/tree/item_tree_widget.dart` (found at lines 63 and 257).

> archived 2026-12-23: resolved — moved to archive
