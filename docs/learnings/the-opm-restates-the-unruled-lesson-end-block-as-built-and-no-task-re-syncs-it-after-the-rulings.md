---
name: the-opm-restates-the-unruled-lesson-end-block-as-built-and-no-task-re-syncs-it-after-the-rulings
description: "OPL sentence 16 and the What Grew box restate recommendations before Mark rules, and no later task edits the OPM."
metadata:
  type: project
  keywords: [OPM, OPL sentence 16, What Grew, LEND box, SD5, rulings, Task 2.2, re-sync, lesson end, STAGE_IO]
  provenance: code-verified
  slug: the-opm-restates-the-unruled-lesson-end-block-as-built-and-no-task-re-syncs-it-after-the-rulings
  phase: 1
  tags: [opm, plan-gap, lesson-end]
  created: 2026-12-31
---

Phase 1 Task 1.1 wrote the lesson end block into the OPM before Mark ruled on it.
OPL sentence 16 in `docs/opm-lesson-extraction.md` states the stage moves, the skill's "N of M grown" and the goal.
The What Grew box (node `LEND`) in `docs/opm-lesson-extraction.gen.js` says the same.
Both restate recommendations 1 to 3 of the design doc as if built.

Task 2.2 edits only the design doc, and Task 4.1 edits only lib and test files.
If Mark rules differently on answers 1 to 3, nothing re-syncs the OPM.
The plan says the Phase 4 file list is rechecked at the Phase 1 checkpoint.
Recheck the OPM sentence and the box at that point too.
If a ruling changes the block, change the generator, run `node docs/opm-lesson-extraction.gen.js` and commit the regenerated drawio.

The OPM sentence 16 ends by pointing at the design doc for the block's words and answers.
That wording was chosen to stay true after the rulings, so keep it.

Why What Grew is an object, not a process: every process ellipse must name a `STAGE_IO` stage, and `pipeline/jp/tests/test_opm_sync.py` checks that.
`STAGE_IO` lives in `pipeline/extraction_schemas.py`, which the task did not list.
The audit accepted the object form as mechanism latitude.

Related: [[an-opm-fix-that-sweeps-only-the-named-links-leaves-the-same-link-kind-error-on-sibling-pairs-for-a-guard-that-reads-no-link-kinds]].

Locate-cue: verify still present before acting. Found at `docs/opm-lesson-extraction.md` (sentence 16) and `docs/opm-lesson-extraction.gen.js` (node `LEND`) @ phase 1 landed tip.
