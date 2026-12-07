---
name: a-task-that-deletes-a-shared-test-helper-breaks-a-sibling-branch-that-still-names-it-and-a-held-phase-skips-the-late-fix
description: Task 27 deleted a test helper that sibling Task 31 used, and Task 31 failed its merge gate
metadata:
  type: project
  keywords: [BundleCourseSource, FixtureCourseSource, course_fixture.dart, sibling task, merge gate compile error, late-defect, late-fix pass, typedef alias, renamed test helper, gate_failed introduced]
  provenance: code-verified
  slug: a-task-that-deletes-a-shared-test-helper-breaks-a-sibling-branch-that-still-names-it-and-a-held-phase-skips-the-late-fix
  phase: 6
  tags: [plan-mismatch, merge-order, test-helper, cascading-impact]
  created: 2026-12-05
---

Task 27 replaced `BundleCourseSource` with `FixtureCourseSource` in `test/course_fixture.dart` and kept no alias. Task 31 added `test/mastery_rebuild_retry_test.dart`, which names the old class twice.
Both tasks depend only on Task 19, so the plan gave them no order. Task 27 merged first. Task 31's merge gate then failed: `Couldn't find constructor 'BundleCourseSource'` at lines 31 and 119. The gate failure class was `introduced`, and the same test passes at the base.

Four audit seats (cascading-impact, correctness, plan-faithfulness) raised this as a Major on Task 27 across three rounds. The suggested fix was one line: `typedef BundleCourseSource = FixtureCourseSource;` with a comment. No fix commit added it.
Reason: the late-defect fix pass runs only while the phase can still land. Task 28 had already escalated, and Tasks 20, 21 and 22 had dep-failed, so each "late-defect" entry logged `the late-fix pass never ran`. The defect then fired exactly as predicted.

Rules for next time:
- A task that deletes or renames a symbol in a shared test file must grep every sibling branch (`git grep <symbol> <branch>`), not only the integration tip.
- If a sibling uses the symbol, keep a one-line alias or add an ordering edge. Do not rely on merge order.
- A Major "sibling consumer" finding on an already-merged task is a land blocker in practice. A held phase never fixes it.

Related: [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]], [[a-deprecated-shim-keeps-old-consumers-compiling-while-they-read-the-old-meaning]].

Grounding: read at the `_refinery` worktree whose branch ref equals the landed tip 4ba73de (rung 2, by branch ref). At that tip `class FixtureCourseSource` exists in `test/course_fixture.dart` and `BundleCourseSource` is absent from `lib` and `test`. Verify still present before acting: Grep `BundleCourseSource` under `test/`.
