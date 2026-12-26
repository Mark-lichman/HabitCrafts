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

Why: in sheet-upload-and-extraction phase 5, the operator amended the plan (698d3fb and others) after the run DAG was extracted. The Lead read the doneWhen mismatch as a soft-wrap parse cut and re-extracted doneWhen only. Task 14 got its new Done when but kept stale deps [], ran before Task 11 merged, failed its test on the old flower names, and escalated. Workers read the live plan file, so other tasks built the amended slices and hid the drift.

Landed: the Lead landed phase 5 by hand at 3d59529. Task 14 carried to phase 6 as 14r (#547), seeded from 036337f.

How to apply: treat any staged-versus-plan mismatch as a sign the plan moved, not as a parser bug, until `git log` on the plan file says otherwise.

This resolves the cause left open in [[hypothesis-task-14-ran-at-the-phase-base-before-its-dep-task-11-merged-and-its-test-failed-on-the-old-flower-names]]. The engine did not misorder tasks. The staged deps were empty.
Related: [[a-task-that-reads-a-same-phase-sibling-module-needs-a-deps-edge-or-it-escalates-as-a-plan-defect]], [[end-state-check-naming-a-later-phase-test-stays-unverified]].
