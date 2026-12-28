---
name: a-done-when-token-that-names-a-literal-test-count-goes-stale-when-audit-fix-rounds-add-tests
description: "A critical-path token like +14 All tests passed goes stale once fix rounds add tests to the file."
metadata:
  type: project
  keywords: [done-when, test count, +14, All tests passed, stale token, fix round, ios_testflight_runbook_test, gate grep, exit code]
  provenance: code-verified
  slug: a-done-when-token-that-names-a-literal-test-count-goes-stale-when-audit-fix-rounds-add-tests
  phase: 1
  tags: [plan, gate, tests]
  created: 2026-12-28
---

The Task 1.5 critical path named the token `+14: All tests passed!` for `test/ios_testflight_runbook_test.dart`.

The first commit held 14 tests. Two audit fix commits added a bundle id prefix test, an App ID capabilities test and one more row. The file now holds 17 `test(` calls.

A refiner that greps the literal `+14` token would read a green `+17` run as a miss. The plan's own Done-when is only the `flutter test` command, so the slice held.

Rule: judge a test-file gate by its exit code and the `All tests passed!` text. Do not put a count in a plan or a critical path for a file that audit rounds can grow.

Locate: `test/ios_testflight_runbook_test.dart` (17 `test(` calls at the phase 1 refinery worktree, integration tip cf227f4). Verify still present before acting.

Related: [[a-done-when-that-chains-a-test-run-then-a-grep-zero-marker-with-and-and-prints-its-marker-when-the-test-run-exits-1]], [[flutter-compact-gate-log-omits-test-files-so-zero-grep-hits-prove-nothing]].
