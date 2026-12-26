---
name: a-negated-grep-done-when-passes-when-grep-aborts-so-pair-it-with-a-positive-check
description: "A done-when of the form not-grep passed because grep aborted with exit 134 on a doc."
metadata:
  type: project
  keywords: [done-when, negated grep, grep abort, exit 134, vacuous pass, docs/standards.md, ripgrep, refiner shell]
  provenance: agent-unverified
  slug: a-negated-grep-done-when-passes-when-grep-aborts-so-pair-it-with-a-positive-check
  phase: 1
  tags: [standards-enforcement, done-when, windows]
  created: 2026-12-25
---

Task 4's done-when held a clause of the form `! grep -rniF kCourseLessonsFile <files>`.
In the refiner environment, `grep -i` aborted with exit 134 on `docs/standards.md`.
The `!` turned the abort into success, so the clause passed without searching.
The refiner noted this in the merge report and ran a case-insensitive ripgrep over the same two files. It found 0 matches, so the claim held.

The failure shape is the one S4 bans: a check that succeeds when it cannot run.

What to do next time:
- Do not rely on `! grep` alone in a done-when. Pair it with a positive check on the same input, or use `git grep -c` and compare the number.
- A grep that aborts exits above 1. Test for exit 1 exactly, not for any nonzero code. See [[a-done-when-that-chains-a-test-run-then-a-grep-zero-marker-with-and-and-prints-its-marker-when-the-test-run-exits-1]] for the sibling trap.
- If a done-when passes with no output, re-run the search with another tool before trusting it.

This was seen once, in one environment. The cause of the abort was not diagnosed. Treat it as a hypothesis about grep on that file, and a fact about the vacuous pass.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. The facts come from the Task 4 merge report at the integration tip 0c696a7d.
