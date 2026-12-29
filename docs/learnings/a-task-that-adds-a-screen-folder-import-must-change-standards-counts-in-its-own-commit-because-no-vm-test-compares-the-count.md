---
name: a-task-that-adds-a-screen-folder-import-must-change-standards-counts-in-its-own-commit-because-no-vm-test-compares-the-count
description: "Task 2.2 added four screen-folder imports, so screen-imports drifted from 175 to 179 and only CI would have failed."
metadata:
  type: project
  keywords: [tool/standards_counts.txt, screen-imports, check_standards_counts.sh, standards-checks, one_way.dart, ratchet drift, S13, count in same commit, plan line number rot, p2-latefix-2, lesson_pill.dart, goal_tree_widget.dart]
  provenance: agent-unverified
  slug: a-task-that-adds-a-screen-folder-import-must-change-standards-counts-in-its-own-commit-because-no-vm-test-compares-the-count
  phase: 2
  tags: [pattern, ci, standards, two-trees-and-design-gaps, late-fix]
  created: 2026-12-28
---

`tool/standards_counts.txt` records one count per rule, and `tool/check_standards_counts.sh` fails on any difference, up or down. Its header says a count changes in the same commit as the code it measures.

Task 2.2 added four imports from `lib/quiet_room/` into `lib/components/pages/quiet_room_*`. Two went into `goal_tree_widget.dart` (`jp_event.dart`, `local_day.dart`). Two went into the new `lesson_pill.dart` (`jp_study_kit.dart`, `jp_event.dart`). So `screen-imports` moved from 175 to 179.

Why the worker gate stayed green:
- No VM test compares the recorded count with the real counter.
- The land gate runs `tool/check_standards_counts.test.sh` on fixture counters only.
- The `standards-checks` job in `.github/workflows/ci.yml` runs the real check, so CI would have failed.

Two audit seats found it as a Major in rounds 1 and 2. Late fix `p2-latefix-2` set the row to 179 and added three comment lines above the rows. The slice had said "set line 13", and the row then sat on line 16. A line number in a plan slice rots when comments are added.

Rule: if a task adds or removes an import across the screen-folder boundary, run `dart run tool/standards/one_way.dart screen-imports` and write the result in the same commit. A task that deletes screen-importing files (Task 3.1 here) lowers the count in its own commit, even if its Files list omits the counts file.

Related: [[an-import-counter-that-resolves-only-package-and-relative-uris-misses-the-slash-rooted-flutterflow-form-so-its-baseline-reads-low]], [[an-enforced-by-line-can-name-a-shell-or-node-test-that-no-ci-job-runs-so-ci-stays-green-on-the-drift-it-promises-to-catch]].

Grounding: not read at the landed tip. Rung 1 failed (cwd HEAD was `exp/extraction-lab`). Rung 2 found the `_refinery` entry at tip 74c187e, but its worktree directory was reaped. Rung 4: facts come from pinned audit verdicts (`auditSha` 3c31dbc and 07d2208) and the merged `p2-latefix-2`. Verify before acting: Grep `screen-imports` in `tool/standards_counts.txt`.
