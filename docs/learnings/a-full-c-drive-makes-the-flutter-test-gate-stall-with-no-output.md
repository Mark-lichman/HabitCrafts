---
name: a-full-c-drive-makes-the-flutter-test-gate-stall-with-no-output
description: Hypothesis: a nearly full C drive hangs the flutter test gate silently, and the merge fails as an environment error
metadata:
  type: project
  keywords: [private TEMP TMP, idle frontend_server, gate stall, disk full, flutter test hang, FileSystemException, Free up space, flutter_tools temp, TEMP cleanup, gate_failed environment, no output, exit_code 127]
  provenance: agent-unverified
  slug: a-full-c-drive-makes-the-flutter-test-gate-stall-with-no-output
  phase: 4
  tags: [gate, environment, windows, hypothesis]
  created: 2026-12-05
---

Hypothesis note from one event, tagged agent-unverified. The refinery report for task 17 is the only source.

Task 17's merge gate stalled with no output after a test file, on four full-suite runs. An earlier segmented gate ended with exit_code 127 at the same place. The refinery reported drive C: at 100% (272 MB free of 465 GB).
Evidence for the cause: each of the 75 test files passed alone. A half-suite run printed "Flutter failed to copy file ... output.dill ... FileSystemException: Cannot copy file ... Free up space and try again."
Evidence against a task fault: the task's mapped tests passed at the tip, and a later rerun after space was freed went green with exit_code 0 and the done-when floor at 0.
Not ruled out: a second cause that only shows in the full suite. The refinery did not delete the roughly 90 stale `flutter_tools.*` directories in the temp folder, which date back to September.

Recurrence at phase 7 of the navigation plan, with no disk-full evidence in the report: the land gate and several task-merge reruns hung with an idle `frontend_server` process during `flutter test`. The refinery saw flutter_tools temp-dir deletion errors. It killed the hung run, discarded that log, and re-ran the full gate with a private `TEMP` and `TMP`. That run passed (exit_code 0), and land-advance then exited 0. This supports the temp-folder cause over a task fault, but the refinery did not test it in isolation.

What to do: if a gate hangs with no output, run `df` before retrying. If space is under about 1 GB, free the temp folder and re-dispatch. If space is fine and the hang shows temp-dir deletion errors, re-run the gate with a private `TEMP` and `TMP`. The merge reports `gate_failed` with class `environment`, and the engine let the operator proceed after the rerun.
A killed hung run stamps `exit_code: 1` in its log. That is not a verdict on the task.
Related: [[a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict]].

Grounding: no code referent. Source is the gate audit log of this phase.
