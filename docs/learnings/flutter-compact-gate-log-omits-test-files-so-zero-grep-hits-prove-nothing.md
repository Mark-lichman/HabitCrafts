---
name: flutter-compact-gate-log-omits-test-files-so-zero-grep-hits-prove-nothing
description: The flutter compact reporter does not name every test file, so a zero-hit grep of a gate log proves nothing
metadata:
  type: project
  keywords: [gate log, flutter test compact reporter, pytest -q, execution-evidence, cannot-confirm, done-when log, test file not named, endstate log, audit evidence, STALE-MISMATCH, gate-audit worktree, test_opm_sync.py]
  provenance: agent-unverified
  slug: flutter-compact-gate-log-omits-test-files-so-zero-grep-hits-prove-nothing
  phase: 7
  tags: [gate, audit, flutter, pytest, pattern]
  created: 2026-11-20
---

Source is the phase 2 gate audit of Task 5, which I did not re-run. Gate logs live outside the repo and were not read here.

The `flutter test` compact reporter prints a running count and failures, not each file.
The full-suite gate log had no line naming `test/open_jp_store_test.dart`.
Three other files also had zero hits.
So a zero-hit grep on a test file name in that log is a soft cannot-confirm, never a hard missing-test finding.

Corroborate with the done-when log, which ran the mapped test files alone.
It listed all 12 tests of the file as passed and ended with `All tests passed!`.
Also compare the tip tree with the gate-HEAD tree: an empty `git diff --stat` between them means the gate ran the tip's content.

A related stamp rule: an end-state check that names a test file a later phase owns ends in a compile failure and attests unverified, never unmet.
See [[end-state-check-naming-a-later-phase-test-stays-unverified]].

Recurred in phase 7 of plan lessons-and-learning-tree, from two gate audits (audit text only, gate logs not read here).
- The pytest half of the gate runs with `-q`. It prints dots and one total line, with no per-file path. The seed-5 audit could not confirm that `pipeline/jp/tests/test_opm_sync.py` ran, so it noted a soft cannot-confirm. It then grepped the file at the tip and found both new cases, `test_sheet_opm_planning_node_states_rule_10` and `test_sheet_drawio_is_a_fresh_run_of_its_generator`, and read exit code 0.
- The seed-1 gate audit stamped STALE-MISMATCH. The gate-audit worktree sat at the integration tip dcc751f, while the gate ran at ab6e340, because seed-4 later reworded titles in the same `test/daily_practice_test.dart`. The auditor downgraded to soft. It read the gate log (first line the tip sha, last line `exit_code: 0`) and confirmed the seed-1 test is still in the file at the tip.
- Two end-state attestations (the "daily lesson" grep and the OPM-in-sync check) stayed unverified, because no `endstate-<phase>-<n>.log` file existed under the refinery `.war` folder. The auditors used only corroborating reads. An unverified attestation here means the log is missing, not that the check failed.
Rule: when a later sibling edits the file a gate ran, trust the gate log's first and last lines and read the test body at the tip. Do not treat a pin mismatch as a failed run.
Verify still present before acting: Grep `def test_sheet_drawio_is_a_fresh_run_of_its_generator` and `def test_sheet_opm_planning_node_states_rule_10` in `pipeline/jp/tests/test_opm_sync.py`. Check that `.github/workflows/ci.yml` still runs `pytest pipeline/jp/tests -q` and a plain `flutter test`.
