---
name: a-rule-change-task-fails-the-land-gate-on-a-test-a-parallel-sibling-task-added-that-pins-the-old-rule
description: "Task 22 changed the New rule, and the gate failed on a test that Task 20 added in the same phase."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-2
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

Phase 2 state (superseded below): `mayBeNew` in `lib/components/pages/quiet_room_mastery/plan_builder.dart` has no foundation exception, and `docs/learning-and-mastery-pathways.md` has no "foundation" text. The deferred doc and test pins for the exception (design doc line on recent-lesson New, a rule 10 pin in `test/pathways_new_scope_doc_test.dart`) wait for Task 22 to land. See [[a-prereq-gate-that-reads-an-excluded-item-as-taken-lets-a-grammar-point-skip-its-conjugation-idea]] and [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]].

Phase 2 hypothesis, confirmed in phase 3: Task 22 landed with the Task 20 test updated for the foundation ids.

Resolved in phase 3 (landed tip 2d789d3): Task 22 landed. `mayBeNew` in `plan_builder.dart` now returns true for `items[id]?.isFoundation`, and the comment cites the 2026-12-17 operator ruling. The launch test was updated in the same task, so the old pin is gone. `test/pathways_new_scope_doc_test.dart` now asserts 'Foundation items' in rule 10 and in the New row, after a phase-close fix. The doc and code comments gloss foundation as conjugation ideas, verb pairs and table rows.

That gloss is incomplete. `ItemDef.isFoundation` in `item_catalog.dart` is every level 0 item except a particle a Mari lesson teaches. So the particles no Mari lesson names (`mari.particle.1` to `6`) are foundation too, and they were the ids that turned the launch test red. The gloss follows the operator's wording, so the audits left it as a note. Do not read the three-kind gloss as the whole set.

A phase-close sweep still had to fix sibling comments that kept the old rule: `relaunch.dart` and `tonight_card.dart` said New comes only from recent lessons. The OPM node and `docs/opm-sheet-extraction.md` SD6 also state the filter with no exemption. A change there needs a regenerated drawio, so the audits left it as a model-level simplification.

Verify still present before acting: Grep `isFoundation` in `lib/components/pages/quiet_room_mastery/plan_builder.dart` (found in `mayBeNew` at phase 3, landed tip 2d789d3). It was absent at phase 2, landed tip 5933caa.

> archived 2026-12-23: resolved — moved to archive
