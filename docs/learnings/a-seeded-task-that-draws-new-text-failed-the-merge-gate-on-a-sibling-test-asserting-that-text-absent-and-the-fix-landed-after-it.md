---
name: a-seeded-task-that-draws-new-text-failed-the-merge-gate-on-a-sibling-test-asserting-that-text-absent-and-the-fix-landed-after-it
description: "Phase 3's seeded pill-name task failed its merge gate on a sibling test that asserted the sheet title absent."
metadata:
  type: project
  keywords: [seeded task, gate_failed, findsNothing, find.text, Coffee words, lessonSheetNameOf, lesson pill sheet name, merge order, test pins absence]
  provenance: agent-unverified
  slug: a-seeded-task-that-draws-new-text-failed-the-merge-gate-on-a-sibling-test-asserting-that-text-absent-and-the-fix-landed-after-it
  phase: 3
  tags: [merge-order, test-pin, escalation]
  created: 2026-12-28
---

Phase 3 carried a seeded task (seed-1) from a Phase 2 ruling: show the sheet name on each lesson pill.
Task 3.1 added a PIN-9 widget test in `test/goal_tree_test.dart` with `expect(find.text('Coffee words'), findsNothing)`.
That line proved no sheet skill branch drew.
The seeded fix draws the sheet title on the pill, so the line failed the merge gate (class: introduced).

Gate evidence, from the gate log in the audit input:
- The test did not exist at the phase base.
- The same test passed at the integration tip without the seed.
- The failure repeated on a second run with a fresh TMPDIR.

The 3.1 audit had already flagged this line as a Nit to absorb.
The polish task removed it, but after the seed was tried.
At the land, the line is gone, and the key check on `tree-sheet-skill` still carries the assertion.
The seed task was not merged: the land lists only tasks 3.1, 3.2 and 3.3, and `lessonSheetNameOf` is absent from `lib/` at the landed tip.

The pattern: when an audit flags a test that pins state a sibling task flips, land the test fix before the sibling merges, or the sibling fails the gate.
Prefer a keyed assertion over a text absence assertion for "this branch is not drawn".

Unresolved rulings that travel with the seed:
- Pills of one upload with equal or blank page titles still read alike.
- The pill name checks the 第N課 label first, but `sheetBranchTitle` in `lib/quiet_room/tree/tree_labels.dart` checks the title first. A titled numbered sheet would read differently on the pill and in Library rows.

Related: [[tests-must-not-pin-state-a-later-task-flips]] (repo lesson, archived).

Provenance note: grounded on the landed tip through the refinery worktree (rung 2, HEAD equal to the landed tip). The seed-1 branch was not readable at the tip, so the cause comes from the gate log in the audit input and not from a read of the seed code.
