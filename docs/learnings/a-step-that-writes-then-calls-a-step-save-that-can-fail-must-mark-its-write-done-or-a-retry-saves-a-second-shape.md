---
name: a-step-that-writes-then-calls-a-step-save-that-can-fail-must-mark-its-write-done-or-a-retry-saves-a-second-shape
description: "An onboarding step with two writes must record the first as done, or a retry after the second fails can save a second tree."
metadata:
  promoted: dev/2026-12-11-onboarding@phase-5
  type: project
  keywords: [onboarding tree step, TreeStep, advance, saveSmallGoals, kTreeSavedLine, retry, Pick another shape, second tree, save failure, two writes, idempotent retry, goal_steps, material_step, _addedSheetId, openSheetUpload, second sheet]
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

Recurred in sheet-upload-and-extraction phase 2 (Task 3, the Add your study sheet entry in `lib/quiet_room/onboarding/material_step.dart`).
The upload adds the sheet material (write 1), then `onAdded` saves the step (write 2), which can fail. The step stays mounted, and the next tap opened a fresh upload. Each pick mints a new id, so the account held two sheets and two counted extractions.
Two audit seats found it at the first pin. A fix round added `_addedSheetId` to the step state, so a retap re-runs only the step save. Verify still present before acting: Grep `_addedSheetId` in `lib/quiet_room/onboarding/material_step.dart` (3 hits at the phase 2 tip).
A fixed-id write (a sample or the starter course) is safe to retry. A write that mints a new id on every pick is not.
Leaving the step and coming Back builds a new state with a null id, so a second upload there is the learner's own choice.
The same window also hid the Try again button when a retry deleted the material and then failed to add it (the stream then emits null). A fix round covered it.

Grounding: Read on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `kTreeSavedLine` in `lib/quiet_room/onboarding/goal_steps.dart` and `test/onboarding_goal_steps_test.dart`.
