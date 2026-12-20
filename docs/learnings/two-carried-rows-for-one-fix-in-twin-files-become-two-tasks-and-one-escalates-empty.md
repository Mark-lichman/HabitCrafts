---
name: two-carried-rows-for-one-fix-in-twin-files-become-two-tasks-and-one-escalates-empty
description: "The engine folds a carried row into the task that owns its file, so twin-file rows for one fix make two tasks."
metadata:
  type: project
  keywords: [carried rows, seeded rows, twin files, lean.py, lean.js, duplicate task, escalate empty, held:escalation, escalation-completion, merge rows before threading, pattern keys]
  provenance: agent-unverified
  slug: two-carried-rows-for-one-fix-in-twin-files-become-two-tasks-and-one-escalates-empty
  phase: 2
  tags: [war, lead-process, escalation, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 2 carried two rows for one defect: "lean.warnings ignores pattern keys" on `pipeline/jp/lean.py` and "lean.js warnings()" on `firebase/sheet_functions/lean.js`.
The engine folds a carried row only into the task that owns its file. The two rows became two tasks with the same change.
Seed-1 landed the keys loop in both twins. Seed-3 found the work done, made no commit, and escalated empty. Phase 2 returned `held:escalation`.

Rule: before the Lead threads carried rows, merge rows that describe one fix in twin files into one row. Name both files in it. Otherwise expect one task to escalate empty.
Recovery that worked: check the sibling's commit, confirm it covers the twin, then complete the land by the escalation-completion recipe. No fix was needed.
The check before completion is the sibling commit (436476d, merged as 57e4b3a), not the worker's claim.

Evidence: the fold mechanism and the resolution come from the Lead's verified resolution note, not a re-read of engine code. Tip grounding: the keys loop is present in `firebase/sheet_functions/lean.js` `warnings()`. Verify still present before acting: Grep `pattern.keys` in that file.
Related: [[a-seeded-task-that-assumes-a-late-fix-is-in-the-base-escalates-when-a-forward-revert-removed-it-and-a-sibling-seed-owns-it]].
