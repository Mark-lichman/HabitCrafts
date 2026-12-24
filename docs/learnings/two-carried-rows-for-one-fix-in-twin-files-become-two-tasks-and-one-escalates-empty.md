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

Phase 2 carried two rows for one defect: "lean.warnings ignores pattern keys" on `pipeline/jp/lean.py` and "lean.js warnings()" on `firebase/sheet_functions/lean.js`.
The engine folds a carried row only into the task that owns its file. The two rows became two tasks with the same change.
Seed-1 landed the keys loop in both twins. Seed-3 found the work done, made no commit, and escalated empty. Phase 2 returned `held:escalation`.

Rule: before the Lead threads carried rows, merge rows that describe one fix in twin files into one row. Name both files in it. Otherwise expect one task to escalate empty.
Recovery that worked: check the sibling's commit, confirm it covers the twin, then complete the land by the escalation-completion recipe. No fix was needed.
The check before completion is the sibling commit (436476d, merged as 57e4b3a), not the worker's claim.

Evidence: the fold mechanism and the resolution come from the Lead's verified resolution note, not a re-read of engine code. Tip grounding: the keys loop is present in `firebase/sheet_functions/lean.js` `warnings()`. Verify still present before acting: Grep `pattern.keys` in that file.
Related: [[a-seeded-task-that-assumes-a-late-fix-is-in-the-base-escalates-when-a-forward-revert-removed-it-and-a-sibling-seed-owns-it]].

Recurred in navigation-and-journeys phase 2, with a conflict in place of an empty escalation.
Seed-1 and seed-2 both fixed `SessionWidget._start` in `lib/components/pages/quiet_room_mastery/session_widget.dart` for a sheets-only account. Both also edited `test/home_sheets_only_test.dart`.
Seed-1 merged first. Seed-2 had its own commits (fix(jp): Start opens a session for a sheets-only account), so its pin-transfer rebase conflicted on those two files and the phase held with `held:escalation`.
Task 18 landed clean beside them.
That both tasks made the same fix is inferred from the engine record (conflict files, commit title) and from two audit Nits that name the same session doc comments. I did not read the seed-2 diff.
Left at the landed tip: the doc comments on `probeBuilder` and `teachBuilder` in `session_widget.dart` still say the session reads the shipped grammar. Seed-2 carried the fix for them. Verify still present before acting: Grep `shipped grammar` in that file.
Rule addition: when two carried rows name the same function, even in one file, merge them into one task before threading. A twin file is not needed for the duplicate.
Resolution (Lead-verified, supersedes the earlier "redo the doc-comment edit" advice): seed-1 commit 10ce825 already fixed the session start (`await JpGrammarData.loadOrNoCourse() ?? const <String, dynamic>{}`) and added the test "the daily session starts with no course grammar". Seed-2 had no work left.
The Lead ruled seed-2 redundant and dropped it. No relaunch was needed.
The Lead landed the phase by the escalation-completion recipe: merge commit 4c521df, gate green, land-advance then sync-follower exit 0. Issues #590, #589 and epic #576 closed.
Rule: on a conflict escalation, first check whether a merged sibling already carries the fix. If it does, rule the escalated task redundant and complete the land. Do not relaunch or redo it.
