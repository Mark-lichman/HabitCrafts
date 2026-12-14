---
name: a-step-that-writes-then-calls-a-step-save-that-can-fail-must-mark-its-write-done-or-a-retry-saves-a-second-shape
description: "An onboarding step with two writes must record the first as done, or a retry after the second fails can save a second tree."
metadata:
  type: project
  keywords: [onboarding tree step, TreeStep, advance, saveSmallGoals, kTreeSavedLine, retry, Pick another shape, second tree, save failure, two writes, idempotent retry, goal_steps]
  provenance: code-verified
  slug: a-step-that-writes-then-calls-a-step-save-that-can-fail-must-mark-its-write-done-or-a-retry-saves-a-second-shape
  phase: 5
  tags: [onboarding, retry, pattern, resolved]
  created: 2026-12-14
---

An onboarding step does two writes. It saves its own data, then it saves the next step name through `advance`. The second write can fail while the first has landed.
In Task 15, `_TreeStepState._save` wrote the small goals of the starter tree, then `OnboardingWidget._save` failed. The tree step stayed mounted with its `_open` list still empty.
The learner could tap Pick another shape, pick a second template and save again. Skill ids come from `onboardingSkillId` and the shape's skill keys, so a second set of skills landed on the first goal.
A retry on the same shape is safe, because the ids are fixed. A retry on another shape is not.

The audit found it at the pin and a fix round closed it before land. In `lib/quiet_room/onboarding/goal_steps.dart`, the write closure now sets `_open = goals` after `saveSmallGoals` succeeds, inside `setState` when mounted.
The step then shows `kTreeSavedLine` with a Continue button, so a retry only moves the step. `test/onboarding_goal_steps_test.dart` expects `kTreeSavedLine` after a failed step save.

Rule: when a step makes a write that cannot be undone, record the write in the step state before the step-name save. Make the retry path show the saved result, not the picker.
The same step restarts safely too: `loaded` reads `openSkillsOfGoal`, and a tree already saved skips the picker.
Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]], [[a-retried-pick-step-re-empties-the-record-and-loses-new-answers]].

Grounding: Read on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `kTreeSavedLine` in `lib/quiet_room/onboarding/goal_steps.dart` and `test/onboarding_goal_steps_test.dart`.
