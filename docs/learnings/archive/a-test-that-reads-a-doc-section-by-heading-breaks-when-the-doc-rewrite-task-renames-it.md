---
name: a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it
description: A doc-pin test fails at a later rewrite gate if the rewrite changes its heading or pinned sentences
metadata:
  type: project
  keywords: [doc pin test, seed_confirm_test, japanese-lessons.md, heading rename, Task 22, doc rewrite, anti-regression test, pinned prose, test reads docs]
  provenance: code-verified
  slug: a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it
  phase: 1
  tags: [docs, tests, plan-mismatch, sibling-task]
  created: 2026-12-03
---

In phase 1, a late fix to the seed section of `docs/japanese-lessons.md` added a test in `test/seed_confirm_test.dart`. The test reads the doc from the heading `### The first-launch seed` to the next `### ` heading. It requires `**Clear all seeds nothing.**` and one exact sentence about unticked lessons. It also rejects six old phrases.

Task 22 rewrites `docs/japanese-lessons.md` and does not list a test file. If it renames the heading or rewords those sentences, this test fails at the Task 22 gate with no rule change.
The auditors rated it a Nit. The pinned text is the final rule, so the risk is low. The late fix also reworded the plan's literal text, and the test pins the reworded text.

Rule: when a task pins doc prose in a test, name the test in the later doc task's slice. The Task 22 worker should keep the heading and the pinned sentences, or update the test in the same commit.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: read on the `_refinery` worktree of this run, HEAD equal to the landed tip `822e214` (rung 2). Verify still present before acting: Grep `first-launch seed` in `test/seed_confirm_test.dart`.

> archived 2026-12-23: resolved — moved to archive
