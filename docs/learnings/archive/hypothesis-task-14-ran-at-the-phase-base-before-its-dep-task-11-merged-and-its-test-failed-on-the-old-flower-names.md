---
name: hypothesis-task-14-ran-at-the-phase-base-before-its-dep-task-11-merged-and-its-test-failed-on-the-old-flower-names
description: "Hypothesis: a task with deps on task 11 was dispatched at the base, escalated, and left phase 5 held."
metadata:
  type: project
  keywords: [Task 14, deps, DEPS ALREADY MERGED, escalate, held:escalation, home_board_test, garden_counts_test, stageName, flower names, End state 9, End state 10, unverified, p5-14]
  provenance: agent-unverified
  slug: hypothesis-task-14-ran-at-the-phase-base-before-its-dep-task-11-merged-and-its-test-failed-on-the-old-flower-names
  phase: 5
  tags: [hypothesis, war, deps, held-phase, sheet-upload-and-extraction]
  created: 2026-12-20
---

RESOLVED (2026-12-20, Lead-verified): the cause was a stale DAG, not engine dispatch. See [[a-staged-done-when-that-differs-from-the-plan-bullet-means-the-plan-changed-so-re-extract-every-task-field-not-done-when-alone]]. The text below is the original hypothesis.

Hypothesis, not a confirmed cause. The evidence is the task's escalation text, not a read of the engine.

Task 14 (Home) declared `deps: [11]`. Its escalation says the integration branch and the task 11 branch both sat at the base `f2ab059` when it ran, and the dispatch carried no DEPS ALREADY MERGED clause.
At the base, `stageName()` in `lib/quiet_room/lessons/lesson_end_widget.dart` still returned the flower names. Task 14's own test, "no garden, bud, petal or blossom word appears (D21)", failed with 'Bud', 'Petals', 'Blossom'. Every other test passed, a full run gave +3386 ~18 -1.
The worker ruled out the three bad exits (edit task 11's file, weaken the assertion, skip it) and escalated. Its work is committed at 036337f on the task branch. The note says to rebase after task 11 merges, and no file conflict is expected.

Result for the phase: it held with `held:escalation`. Task 14 never landed. The two End state checks that name `test/garden_counts_test.dart` and `test/home_board_test.dart` failed to load at the tip, and every gate-audit seat attested them unverified, as out of scope. See [[end-state-check-naming-a-later-phase-test-stays-unverified]].

What was not checked: why the engine dispatched a dep-bearing task before its dep landed. Tasks 12 and 13, which also had `deps: [11]`, ran after task 11 merged. Check the dispatch order of wave one before the next phase.
Related: [[a-task-that-reads-a-same-phase-sibling-module-needs-a-deps-edge-or-it-escalates-as-a-plan-defect]] (a missing edge, the reverse case), [[a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents]].
To resume: rebase p5-14 onto the integration branch after task 11, then rerun its done-when test.

Grounding: the escalation text in the audit log, and rung 2 for the tip. Referent `stageName` in `lesson_end_widget.dart` was not re-read at the base commit, so this stays agent-unverified.

> archived 2026-12-23: resolved — moved to archive
