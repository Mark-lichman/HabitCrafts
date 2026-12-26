---
name: two-carried-rows-for-one-fix-in-twin-files-become-two-tasks-and-one-escalates-empty
description: "The engine folds a carried row into the task that owns its file, so twin-file rows for one fix make two tasks."
metadata:
  promoted: dev/2026-12-18-sheet-upload-and-extraction@phase-2
  type: project
  keywords: [carried rows, seeded rows, twin files, lean.py, lean.js, duplicate task, escalate empty, held:escalation, escalation-completion, merge rows before threading, pattern keys, seed-2 conflict, same function two tasks, pin-transfer conflict, session_widget.dart]
  provenance: agent-unverified
  slug: two-carried-rows-for-one-fix-in-twin-files-become-two-tasks-and-one-escalates-empty
  phase: 2
  tags: [war, lead-process, escalation, sheet-upload-and-extraction]
  created: 2026-12-20
---

Rule: before the Lead threads carried rows, merge rows that describe one fix into one row that names every file. This holds for twin files and for two rows that name the same function in one file. Otherwise expect one task to escalate empty or to conflict at pin transfer.

Why: the engine folds a carried row only into the task that owns its file. Two rows for one fix become two tasks with the same change.
- Sheet-upload phase 2: rows for `pipeline/jp/lean.py` and `warnings()` in `firebase/sheet_functions/lean.js` became two tasks. Seed-1 landed the keys loop in both twins, and seed-3 escalated empty.
- Navigation-and-journeys phase 2: seed-1 and seed-2 both fixed `SessionWidget._start` in `lib/components/pages/quiet_room_mastery/session_widget.dart` for a sheets-only account. Seed-1 merged first, and seed-2's pin-transfer rebase conflicted.

How to apply: on an empty or conflict escalation, first check whether a merged sibling commit already carries the fix. Check the commit, not the worker's claim. If it does, rule the escalated task redundant and complete the land by the escalation-completion recipe. Do not relaunch or redo it.

Both fixes are on main: the keys loop in `warnings()` in `lean.js`, and `JpGrammarData.loadOrNoCourse()` in `SessionWidget._start`. The fold mechanism comes from the Lead's resolution notes, not a read of engine code.
