---
name: a-doc-that-says-it-never-restates-a-rule-value-needs-a-sweep-of-every-code-constant-not-a-grep-of-day-and-tick-patterns
description: The pathways doc banner claimed no restated rule number, and audits found sibling numbers one round at a time
metadata:
  type: project
  keywords: [de-mirror, restated rule number, constants table, NO-RULE-NUMBERS, banner overclaim, learning-and-mastery-pathways, kSuccessQuestionCount, kSmallGoalMinDays, fsrsDesiredRetention, doc drift]
  provenance: code-verified
  slug: a-doc-that-says-it-never-restates-a-rule-value-needs-a-sweep-of-every-code-constant-not-a-grep-of-day-and-tick-patterns
  phase: 0
  tags: [docs, plan-mismatch, audit-rounds, end-state-check]
  created: 2026-12-16
---

Phase 0 Task 2 replaced rule numbers in `docs/learning-and-mastery-pathways.md` with constant names and a constants table. The doc banner then said it "never restates the value".
The End state 16 check is `git grep -nE "[0-9]+ to [0-9]+ days|[0-9]+ right answers"`. It matches day ranges and tick counts only.
It passed while other code-owned numbers stayed in the prose. Auditors found them one round at a time:
- Round 2: "2 to 6 weeks" (a small goal span) and "2 to 4 recommended goals". The owners are `kSmallGoalMinDays`, `kSmallGoalMaxDays` and `kMaxRecommendations`.
- Round 3: "3 success questions" in four places and "about 90% predicted recall". The owners are `kSuccessQuestionCount` and `fsrsDesiredRetention`.
- Round 1: "After the third right check" and "about three weeks". These are numbers in words, which a digit grep cannot see.

The ace commit body had said the success-question count was "not a code constant". That sibling claim was false.
All of these were fixed before land. The constants table at the landed tip now lists each owner.

Rule: before a doc claims it never restates a rule value, list every `const` in the rule-owning directories first. Search the doc for each value, in digits and in words. Do not rely on the End state grep alone.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-doc-sync-guard-that-checks-a-number-by-bare-substring-passes-for-any-doc-so-test-it-with-a-changed-number]].

Grounding: read on the `_refinery` worktree for this run, HEAD equal to the landed tip 46c3fb5 (rung 2). Verify still present before acting: Grep `kSuccessQuestionCount` and `fsrsDesiredRetention` in `docs/learning-and-mastery-pathways.md`.

> archived 2026-12-23: resolved — moved to archive
