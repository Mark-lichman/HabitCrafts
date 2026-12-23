---
name: a-doc-sync-guard-that-checks-a-number-by-bare-substring-passes-for-any-doc-so-test-it-with-a-changed-number
description: "A doc guard that finds the count as a loose substring cannot fail, even beside a can-fail test"
metadata:
  type: project
  keywords: [doc sync guard, test_opm_sync, substring check, can-fail test, mutation test, kChecksToMaster, surprise checks, OPM model, vacuous guard, regex pattern]
  provenance: agent-unverified
  slug: a-doc-sync-guard-that-checks-a-number-by-bare-substring-passes-for-any-doc-so-test-it-with-a-changed-number
  phase: 6
  tags: [tests, docs-test, guard, opm]
  created: 2026-12-06
---

Task 33 redrew the mastery part of the OPM model and added rule guards to `pipeline/jp/tests/test_opm_sync.py`. Two audit seats found that one guard could not fail.

The guard tested the check count with two separate substring tests: the count followed by a space, and the words "surprise check". The text "hear 3, say 3, write 3 (" already holds "3 ". So the guard passed for 3 whatever the surprise-check sentence said. A doc that said "5 surprise checks" would pass.

The test file already had a can-fail test, `test_opm_rule_guards_can_fail`. It never changed the count, so it did not show this gap. A can-fail test only covers the mutations it makes.

Rules:
- Match a number and its noun in one pattern, for example `\b3 (?:right )?surprise checks?`. Never test them as two separate substrings.
- For each number a guard reads, add one can-fail case that swaps the number for another and expects a hit.
- Read the number from the Dart constant (`kChecksToMaster`), not from a literal in the test.

Audit finding resolved or not: Task 33 did not land on the integration tip. This is recorded as a pattern from the audit log, not as a live instance. The audit finding was not re-checked at the landed tip, because `test_opm_sync.py` there holds none of the new guard names (grep for `surprise check` read 0). Verify before acting: Grep `surprise check` in `pipeline/jp/tests/test_opm_sync.py` on the Task 33 branch.

Related: [[opm-sync-guard-covers-stages-not-edges]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: landed tip `4d9f9f9` read at the `_refinery` worktree (rung 2). Task 33 sits on its own branch, so the source is the audit log, at `agent-unverified`.

> archived 2026-12-23: resolved — moved to archive
