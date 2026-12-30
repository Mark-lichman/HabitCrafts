---
name: deleting-the-your-tree-page-left-the-skill-pill-and-gap-members-of-learning-tree-with-no-lib-reader-beside-a-second-gap-rule-in-the-little-tree
description: "After Your tree was deleted, SkillPill and GoalGap in learning_tree.dart have no lib reader, and the Little tree has its own gap rule."
metadata:
  type: project
  keywords: [learning_tree.dart, SkillPill, GoalGap, LearningTree.gaps, learningTreeOf, dead code, two gap rules, _isGap, retired page]
  provenance: code-verified
  slug: deleting-the-your-tree-page-left-the-skill-pill-and-gap-members-of-learning-tree-with-no-lib-reader-beside-a-second-gap-rule-in-the-little-tree
  phase: 3
  tags: [dead-code, drift, open-ask]
  created: 2026-12-28
---

The plan said `learning_tree.dart` stays when Task 3.1 deletes the Your tree page.
The page was the only caller that passed `smallGoals` and `sheetGoals` to `learningTreeOf` and read `tree.gaps`.
At the phase 3 land, both lib callers (`goal_tree_widget.dart` and `tonight_card.dart`) pass neither.
So `SkillPill`, `GoalGap`, `LearningTree.skills`, `LearningTree.gaps` and the two parameters are never filled in lib.
Only tests read them.
That is about 60 lines of model code.

The Little tree widget now holds its own gap rule (`_isGap` in `lib/quiet_room/goals/goal_tree_widget.dart`).
Two gap rules can drift apart.

The audit parked this as an operator ask.
The forks: remove the members and their test assertions now, or keep the file whole as the plan pins and clean up later.
A grep-zero check over lib would not catch this, because the members are still referenced by tests.

When a task deletes the only reader of a shared model, grep each model member for readers in lib, not just the file name.

Related: [[deleting-the-japanese-home-left-core-skills-panel-with-only-a-test-caller-because-the-plan-named-a-today-file-that-never-loaded-them]].

Locate cues, verify still present before acting: `class SkillPill`, `class GoalGap` and `learningTreeOf` in `lib/quiet_room/tree/learning_tree.dart` @ phase 3 land.
