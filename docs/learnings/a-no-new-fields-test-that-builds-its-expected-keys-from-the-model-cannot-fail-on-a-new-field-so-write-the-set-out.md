---
name: a-no-new-fields-test-that-builds-its-expected-keys-from-the-model-cannot-fail-on-a-new-field-so-write-the-set-out
description: "A guard for no new goal fields compared saved keys with the model's own toMap keys, so a new field passed it; a literal key set now guards PIN-8."
metadata:
  type: project
  keywords: [PIN-8, no model change guard, toMap keys, SmallGoal, fromMap round trip, literal set, goal_setup_test, tautology test, wire schema guard, guardrail test]
  provenance: code-verified
  slug: a-no-new-fields-test-that-builds-its-expected-keys-from-the-model-cannot-fail-on-a-new-field-so-write-the-set-out
  phase: 3
  tags: [tests, goal-model, guardrail, design-update]
  created: 2026-12-09
---

The design-update plan bars any data model or wire schema change (PIN-5, and PIN-8 for goal setup). Task 10 tested that rule with a widget test named "a saved goal holds only the fields a small goal had (PIN-8)".

The first version compared the keys of the saved `SmallGoal.toMap()` with the keys of a `SmallGoal` built through `SmallGoal.fromMap` and `toMap`. A field added to `lib/quiet_room/goals/goal_model.dart` appears on both sides, so the test stays green. The real evidence was the task diff, which touched only the widget and its test.

The fix landed before the tip. `test/goal_setup_test.dart` now compares `saved.single.toMap().keys.toSet()` with a literal set of 14 names (`id`, `bigGoalId`, `canDo`, `itemIds`, `gate`, `roots`, `startDay`, `endDay`, `milestoneDay`, `keyPhrase`, `successQuestions`, `ifThen`, `measures`, `status`). A comment above it says a new goal field fails there.

Rule: a test that guards "no new fields" must hold the field list as a literal. A set derived from the model under guard cannot fail. A later task that adds a field must edit the literal on purpose, which is the point.

Related: [[a-goal-save-replaces-the-whole-document-so-an-older-build-drops-fields-a-later-build-adds]] (why a new goal field is costly) and [[goal-model-nested-map-reads-test-is-map-string-dynamic-and-drop-other-map-types]].

Grounding: Read of `test/goal_setup_test.dart` lines 1098 to 1124 on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Verify still present before acting: Grep `PIN-8` in `test/goal_setup_test.dart`.
