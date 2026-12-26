---
name: unknown-value-test-fixtures-must-use-neutral-names-a-later-phase-will-not-register
description: A fixture for an unknown value must not use a name a later phase will register
metadata:
  type: project
  keywords: [unknown template fixture, futureTemplate, futureKind, surpriseCheck, checkRight, checkWrong, hear card, studied kind, test fixture collision, forward compatibility test]
  provenance: code-verified
  slug: unknown-value-test-fixtures-must-use-neutral-names-a-later-phase-will-not-register
  phase: 0
  tags: [tests, fixtures, phase-1-hazard]
  created: 2026-11-30
---

The first cut of the phase 0 tests used roadmap names as "unknown" values: template `hear`, source `surpriseCheck`, grades `checkRight` and `checkWrong`, event kind `studied`, and export line type `surprise_check`.
Phase 1 registers these names (hear cards, surprise checks, and the `studied` kind in D10). Each unknown-value assert would then flip and fail in a task that does not own it.

The fix round renamed them to neutral names such as `futureKind` and `future_check`, and the phase landed with the renames.
At the landed tip a grep of `test/` finds no `'hear'`, `surpriseCheck`, `checkRight`, `checkWrong`, `'studied'`, `surprise_check` or `'teach'` literal.
Each assertion kept its shape.

Left for a ruling: `test/jp_event_test.dart` and `test/study_export_test.dart` still use `'goal'` as an unknown event kind.
Under D7 goals live in Firestore through the goal store and are not an event kind, so no planned task registers it.
If a later plan makes `goal` an event kind, rename that fixture first.

Rule: a fixture standing in for "a value this build does not know" must not be a name on the roadmap.
The failure is loud, not silent. It still costs a worker a round.
A survey of the plan's new names before the fixtures are written would have caught this in one pass.

Grounding: read at the refinery worktree rung, HEAD equal to the landed tip `65daea5f367da1682ecd3d5c874b821967413eb6`.
Verify still present before acting: Grep `futureKind` in `test/jp_event_test.dart`.

General rule (merged from [[tests-must-not-pin-state-a-later-task-flips]]): a test must not assert committed state or a flag a later task flips. Test an invariant that holds before and after the flip, pick fixtures by a predicate, not by position, and grep every caller of the same fixture after one fix.
