---
name: a-done-when-that-chains-a-test-run-then-a-grep-zero-marker-with-and-and-prints-its-marker-when-the-test-run-exits-1
description: "Task 6 Done when runs flutter test, then git grep, then test $? -eq 1, so a failed test run prints the marker."
metadata:
  type: project
  keywords: [Done when, grep zero, NUMBERED-GONE, test $? -eq 1, shell precedence, and-and, short circuit, false green marker, end state check, exit_code 1, git grep no match, flutter test exit 1]
  provenance: code-verified
  slug: a-done-when-that-chains-a-test-run-then-a-grep-zero-marker-with-and-and-prints-its-marker-when-the-test-run-exits-1
  phase: 6
  tags: [done-when, shell, plan-mismatch, navigation-and-journeys]
  created: 2026-12-24
---

The Task 6 Done when in `docs/plans/2026-12-19-navigation-and-journeys.md` has this shape: `flutter test ... && git grep -nE "..." -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo NUMBERED-GONE`.

The `;` splits it in two. If `flutter test` fails, it usually exits 1. The `&&` then skips `git grep`, and `$?` is still 1. The `test $? -eq 1` passes and the marker prints. A red test run reads as green.

`git grep` exits 1 for no match, which is the wanted result. So the marker cannot tell "test failed" from "grep found nothing".

No harm landed here. The land gate ran the tests on their own, and the done-when floor log showed the marker with the gate green. The risk is for a run that trusts the marker alone.

Rules:
- Write the check as two statements: run the tests, then `! git grep -nE "..." -- paths && echo MARKER`.
- Or group it: `(A) && { git grep ...; test $? -eq 1; } && echo MARKER`.
- A green grep-zero artifact logs `exit_code: 1` as its last line, because the log keeps the larger statement status. Read the marker line and the per-statement exit lines, not the final exit_code.

The same shape is used by end states 2 and 8 of this plan, and by the grep-zero checks of earlier plans.

Related: [[a-guard-test-for-a-removed-path-names-the-path-so-a-grep-zero-done-when-over-the-same-tree-reads-one]].

Grounding: Grep `NUMBERED-GONE` in `docs/plans/2026-12-19-navigation-and-journeys.md` at the `_refinery` worktree of this run (HEAD equals landed tip 3657279, rung 2) finds line 243 with the chained form. The log reading comes from the phase 6 gate-audit attestations. Verify still present before acting: repeat that Grep.
