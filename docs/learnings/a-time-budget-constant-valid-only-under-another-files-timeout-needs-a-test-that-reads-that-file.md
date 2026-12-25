---
name: a-time-budget-constant-valid-only-under-another-files-timeout-needs-a-test-that-reads-that-file
description: "RUN_BUDGET_MS is safe only below the function timeout in index.js, and only a test that reads index.js keeps the two in step."
metadata:
  type: project
  keywords: [RUN_BUDGET_MS, timeoutSeconds, index.js, extract.js, extracting, stranded sheet, run budget, withDeadline, count call, function timeout]
  provenance: agent-unverified
  slug: a-time-budget-constant-valid-only-under-another-files-timeout-needs-a-test-that-reads-that-file
  phase: 1
  tags: [pattern, firebase, test, navigation-and-journeys]
  created: 2026-12-23
---

`RUN_BUDGET_MS` in `firebase/sheet_functions/extract.js` is 280000. It holds only while `firebase/sheet_functions/index.js` sets `timeoutSeconds: 300`. If the timeout drops below the budget, the count call can run past it and strand the sheet in `extracting`. That is the failure the budget exists to prevent.

The link first lived in two comments. The audit asked for a test. A test now sits in `firebase/sheet_functions/extract.test.js`. It reads `index.js`, matches `timeoutSeconds` once, and asserts the budget is below it.

The count call is cut by a deadline race. The provider request is not cancelled and runs to the provider's own abort. Cost is at most one stray call per late count. The sheet still reaches review.

Rule: when a constant is safe only under a value set in another file, add a test that reads that file. A comment on each side does not bind them. The file already read `index.js` for a memory guard, so the pattern had a local precedent.

Related: [[an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone]].

Grounding: rung 4. No worktree held the landed tip f639e4d. The `_refinery` worktree was read at f12c85e, the second parent of the land merge. The constant, `timeoutSeconds: 300` and the test were found there. Verify still present before acting.
