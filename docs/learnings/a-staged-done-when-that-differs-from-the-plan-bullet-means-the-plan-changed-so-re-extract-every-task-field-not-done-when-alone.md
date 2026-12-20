---
name: a-staged-done-when-that-differs-from-the-plan-bullet-means-the-plan-changed-so-re-extract-every-task-field-not-done-when-alone
description: "A patched doneWhen with stale deps ran Task 14 before Task 11 and held phase 5."
metadata:
  type: project
  keywords: [assert-args-complete, doneWhen, re-extract, stale DAG, plan amended, deps, plan.file, soft-wrap, parse cut, held:escalation, Task 14, 14r, D21]
  provenance: code-verified
  slug: a-staged-done-when-that-differs-from-the-plan-bullet-means-the-plan-changed-so-re-extract-every-task-field-not-done-when-alone
  phase: 5
  tags: [war, dag, plan-amendment, deps, held-phase, resolution, sheet-upload-and-extraction]
  created: 2026-12-20
---

Rule: if assert-args-complete reports a staged doneWhen that differs from the plan bullet, diff the plan file history first. Run `git log` on the plan file since the DAG was built.
If the plan changed, re-extract every task field: files, slice, deps and doneWhen. Never patch doneWhen alone.

What happened (plan sheet-upload-and-extraction, phase 5, run 44acf242):
- The run DAG was extracted once, before the operator amended the plan on 2026-12-19 (commits 698d3fb, 1e1c99f, 463283c). The amendments: D21 tree not flower, Task 14 skips `quiet_room_japanese_widget.dart`, Tasks 11, 13 and 14 gain test files, Task 14 gains deps [11].
- At phase 5 launch, assert-args-complete flagged three staged doneWhen strings. The Lead read it as a soft-wrap parse cut and re-extracted doneWhen only. The real cause was the plan amendment.
- Files, slices and deps stayed stale. Task 14 got the new Done when (home_board_test asserts no flower words) but kept deps [].
- Task 14 ran in wave 1, before Task 11 merged. Its test failed on the old flower names from stageName, and the task escalated. Work is pushed at 036337f.
- Tasks 11 and 13 still built the amended D21 slices, because workers read the live plan file (plan.file), not the staged slice. The stale slice did no harm there, but it hid the drift.

Resolution: the Lead landed by hand at 3d59529 (merge --no-ff of integration 1bddfd6 onto origin working). The full gate was green and land-advance and sync-follower exited 0. Task 14 carries to phase 6 as task 14r (#547), seeded from 036337f. Rework tasks 11r and 13r were dropped, since phase 5 already built them.

This resolves the cause left open in [[hypothesis-task-14-ran-at-the-phase-base-before-its-dep-task-11-merged-and-its-test-failed-on-the-old-flower-names]]. The engine did not misorder tasks. The staged deps were empty.
Related: [[a-task-that-reads-a-same-phase-sibling-module-needs-a-deps-edge-or-it-escalates-as-a-plan-defect]], [[end-state-check-naming-a-later-phase-test-stays-unverified]].

Grounding: facts come from the Lead-verified commits named above. The `stageName` referent was not found by a Grep of the lagging cwd checkout, so the stage-name detail rests on the Lead's read at integration 1bddfd6.
