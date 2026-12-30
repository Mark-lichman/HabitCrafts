---
name: a-test-written-before-a-sibling-merges-its-archive-aware-lesson-helper-repeats-the-hot-folder-only-read-and-the-private-helper-leaves-two-more-tests-exposed
description: A task fixed lesson-file reads with a private helper, and a sibling test written before the merge still read the hot folder only
metadata:
  type: project
  keywords: [lesson file test, docs/learnings/archive, PathNotFoundException, _lessonFile, hot folder only, servitor archives lesson, shared test helper, sibling task, old_trees_retired_test, readAsStringSync]
  provenance: agent-unverified
  slug: a-test-written-before-a-sibling-merges-its-archive-aware-lesson-helper-repeats-the-hot-folder-only-read-and-the-private-helper-leaves-two-more-tests-exposed
  phase: 5
  tags: [war, tests, learnings, archive, plan-mismatch]
  created: 2026-12-29
---

Some tests read a lesson file by path, for example `File('docs/learnings/<slug>.md').readAsStringSync()`.
The memory tool can move a lesson to `docs/learnings/archive/`. The read then throws `PathNotFoundException`, and the full gate goes red for an unrelated cause.

Task seed-5 fixed this in `test/old_trees_retired_test.dart` with a private helper, `_lessonFile`. It tries the hot folder first and the archive folder second.
Task seed-6 added a new lesson-pin test to the same file. It was written before seed-5 merged, so it kept the hot-folder-only read for two lessons.
The gate was green, because both lessons were still hot. The defect stayed latent.

Two older tests carry the same read: `test/study_export_test.dart` and `test/pronunciation_service_test.dart`. Audits listed them as out of the slice, so they were left.
The helper is private to one file. Each fix therefore needs a copy, and a third copy is the likely next step.

Rule: when a task fixes a class of defect with a helper, put the helper in a shared test file.
After the merge, grep `test/` for the old pattern, `docs/learnings`, and fix every hit.
Treat a sibling task branched before the merge as likely to repeat the pattern.

Evidence and its limit: the facts come from the phase 5 audit log. The gate audit read the seed-6 test at the integration tip and found the hot-only reads at lines 449 and 461. The seed-5 audits listed the two sibling tests at lines 237 and 1301.
I did not read the tip myself. Grounding rung 2 found only the refinery worktree entry, its folder was gone, and my working directory was a different branch. Rung 4, the gate-audit fallback, applies.
Whether a later fix round changed these lines is not known. Verify before acting: grep `test/` for `docs/learnings` and for `_lessonFile`.

Related: [[a-task-that-deletes-a-shared-test-helper-breaks-a-sibling-branch-that-still-names-it-and-a-held-phase-skips-the-late-fix]], [[a-guard-test-for-a-removed-path-names-the-path-so-a-grep-zero-done-when-over-the-same-tree-reads-one]].
