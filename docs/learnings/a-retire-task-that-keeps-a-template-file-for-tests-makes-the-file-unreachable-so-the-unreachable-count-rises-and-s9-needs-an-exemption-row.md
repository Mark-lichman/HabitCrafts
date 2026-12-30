---
name: a-retire-task-that-keeps-a-template-file-for-tests-makes-the-file-unreachable-so-the-unreachable-count-rises-and-s9-needs-an-exemption-row
description: "Retiring the StarterTree page left starter_tree.dart with no app caller, so the unreachable count went from 1 to 2 and CI failed."
metadata:
  type: project
  keywords: [unreachable, STANDARDS_COUNTS_DRIFT, S9 exemption, starter_tree.dart, unreachable.dart, standards_counts.txt, retire page, PIN-11, template data, standards-checks, dead file, leitner.dart]
  provenance: code-verified
  slug: a-retire-task-that-keeps-a-template-file-for-tests-makes-the-file-unreachable-so-the-unreachable-count-rises-and-s9-needs-an-exemption-row
  phase: 6
  tags: [pattern, ci, standards, retire, two-trees-and-design-gaps]
  created: 2026-12-30
---

Phase 3 retired the StarterTree page. PIN-11 of the plan kept `lib/quiet_room/goals/starter_tree.dart` as template data, so the goals OPM sync test could still check it against `docs/opm-goals.md`. After the retire no app file imported it.

`tool/standards/unreachable.dart` counts hand-written files that no app file imports, minus the exemption list in S9 of `docs/standards.md`. The count rose from 1 to 2. CI `standards-checks` failed with "STANDARDS_COUNTS_DRIFT unreachable recorded=1 actual=2" on PR 669. Every worker gate and every land gate in phases 3 to 5 stayed green, because none ran the real count (see [[a-task-that-adds-a-screen-folder-import-must-change-standards-counts-in-its-own-commit-because-no-vm-test-compares-the-count]]).

The escalated task 6.1 listed three non-equivalent fixes: add an S9 exemption with a retire condition, raise the recorded count, or delete or move the file. Raising the count would hide the next dead file. Seed-3 chose the exemption.

The fix at the landed tip:
- S9 item 2 in `docs/standards.md` names `lib/quiet_room/goals/starter_tree.dart`, says why it stays, and says when to delete it (with its two tests and the existence check in `test/old_trees_retired_test.dart`).
- The item carries a "Verify the file is still unreachable" grep line.
- `test/tool/unreachable_test.dart` has a test that the real S9 list names `starter_tree.dart`.
- `tool/standards_counts.txt` records `unreachable 1` again.

Rule: a retire task that keeps a file for a test or for template data must add its S9 exemption row in the same commit, or delete the file. A retire task owns the unreachable count, even when its Files list omits `docs/standards.md`. After any retire, run `dart run tool/standards/unreachable.dart` and compare with the recorded row.

Grounding: read at tip 57867ab through the refinery worktree (rung 2): S9 item 2, `unreachable 1` in `tool/standards_counts.txt`, and the `unreachable_test.dart` test all present. The CI failure text and the cause come from the escalation of task 6.1, not from a CI log I read. Verify before acting: Grep `starter_tree` in `docs/standards.md`.
