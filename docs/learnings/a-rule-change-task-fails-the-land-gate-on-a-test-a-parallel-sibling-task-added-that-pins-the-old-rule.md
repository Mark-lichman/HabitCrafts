---
name: a-rule-change-task-fails-the-land-gate-on-a-test-a-parallel-sibling-task-added-that-pins-the-old-rule
description: "Task 22 changed the New rule, and the gate failed on a test that Task 20 added in the same phase."
metadata:
  type: project
  keywords: [gate_failed, introduced, launch_lessons_test, mayBeNew, foundation exemption, parallel tasks, sibling test, pin-transfer, rule change, Task 22, Task 20, #462]
  provenance: agent-unverified
  slug: a-rule-change-task-fails-the-land-gate-on-a-test-a-parallel-sibling-task-added-that-pins-the-old-rule
  phase: 2
  tags: [escalation, plan-mismatch, parallel-tasks, lessons-and-learning-tree]
  created: 2026-12-17
---

Task 22 gave foundation items (conjugation ideas, verb pairs, table rows) a pass through the recent-lesson New filter. It escalated with `gate_failed` and did not land in phase 2.

Evidence from the refinery gate: `test/launch_lessons_test.dart`, case "a launch with lessons takes New only from recent unfinished lessons", failed at line 107. The extra New ids were `mari.particle.*`. The same case passed at the integration tip before Task 22. The base had no such file. A rerun at the task tip failed the same way. The gate classed it `introduced`.

Cause, from the gate: Task 20 created that test file, and it asserts the old rule. Task 22 ran on its own branch, so its worker never saw the file. Task 22's mapped test was only `test/daily_choosing_test.dart`.

Rule: when a task changes a rule that earlier tasks pin in tests, the plan should list the sibling tests that assert the old rule, or order the rule task after them. The worker should grep `test/` for the rule's phrase at the integration tip before it hands off.

State at the tip: `mayBeNew` in `lib/components/pages/quiet_room_mastery/plan_builder.dart` has no foundation exception, and `docs/learning-and-mastery-pathways.md` has no "foundation" text. The deferred doc and test pins for the exception (design doc line on recent-lesson New, a rule 10 pin in `test/pathways_new_scope_doc_test.dart`) wait for Task 22 to land. See [[a-prereq-gate-that-reads-an-excluded-item-as-taken-lets-a-grammar-point-skip-its-conjugation-idea]] and [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]].

Hypothesis, not confirmed: the plan's task 22 branch holds the fix, so a later round only needs to update the Task 20 test with the foundation ids.

Verify before acting: Grep `foundation` in `lib/components/pages/quiet_room_mastery/plan_builder.dart` `mayBeNew` (absent at phase 2, landed tip 5933caa).
