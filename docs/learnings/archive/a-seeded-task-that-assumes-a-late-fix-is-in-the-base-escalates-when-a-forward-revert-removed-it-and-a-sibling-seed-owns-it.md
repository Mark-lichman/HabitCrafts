---
name: a-seeded-task-that-assumes-a-late-fix-is-in-the-base-escalates-when-a-forward-revert-removed-it-and-a-sibling-seed-owns-it
description: "Seed 3 assumed lean.py already warned on keys, but a forward-revert removed that fix and seed 1 re-added it."
metadata:
  type: project
  keywords: [seed-3, seed-1, seededTasks, forward-revert, late fix, lean.warnings, pattern keys, lean_cases.json, escalate, dependency absent, absorbed by sibling, held:escalation]
  provenance: agent-unverified
  slug: a-seeded-task-that-assumes-a-late-fix-is-in-the-base-escalates-when-a-forward-revert-removed-it-and-a-sibling-seed-owns-it
  phase: 2
  tags: [war, plan-mismatch, escalation, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 2 seeded two tasks from phase 1 leftovers. Seed 1 restored the `keys` loop in `warnings()` of `pipeline/jp/lean.py` and `firebase/sheet_functions/lean.js`, with a shared case in `lean_cases.json` (the shared case file, path not re-checked). Seed 3 had a slice that began "after this diff, `lean.py` warns on a fixed-tail alternative in `keys`" and added a case on top.

The seed 3 worker found that assumption false at the base 76ff4b6. A forward-revert (b2317cf) had reverted `lean.py` `warnings()` to read only `pattern["key"]`. The fix (edf7340) lived only on a phase 1 late-fix branch, which was not an ancestor of the base. A new shared case would have turned `test_lean_cases.py` red.
Seed 1's live worktree also edited the same three files, at the same tail of `lean_cases.json`. The worker escalated with no edit, no rebase and no commit. Seed 1 then landed, and seed 3 stayed escalated, so phase 2 held with `held:escalation`.

Evidence level: the escalation text comes from the worker's git history reads. I did not re-run `git merge-base`. The landed result is confirmed at the tip: `lean.py` now has the loop `for key in [pattern["key"], *pattern.get("keys", [])]` (line 402), so seed 1's half holds.

Rule: when a plan seeds a task from a late-fix branch, check that the fix is an ancestor of the dispatch base. A forward-revert removes it from the base while the branch still names it. If two seeds touch one defect, merge them into one task or give the second a `deps` edge on the first.
The resolution offered to the Lead was one of: mark seed 3 absorbed by seed 1, or re-dispatch it after seed 1 so it finds the work done.
Related: [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]], [[a-task-that-reads-a-same-phase-sibling-module-needs-a-deps-edge-or-it-escalates-as-a-plan-defect]], [[a-late-fix-to-a-rule-with-a-twin-in-another-language-must-name-the-twin-in-its-file-fence]].

Open at land (an operator ask, not ruled): `warnings()` loops each key separately, so a `keys` entry that repeats `key` is named twice, and an alternative the app builder never blanks can be named. The app's `_keyOf` blanks the first key that ends a phrase. The runbook `docs/runbooks/course-material-upload.md` and the OPM Item Mining bullet in `docs/opm-sheet-extraction.md` were flagged for phase-close edits, and their wording was not re-read here.

Grounding: rung 2 for the `lean.py` line (the `_refinery` worktree, tip d746cff). The revert and ancestry claims are rung 4, from the engine escalation record. Verify still present before acting: Grep `pattern.get("keys"` in `pipeline/jp/lean.py`.

> archived 2026-12-23: resolved — moved to archive
