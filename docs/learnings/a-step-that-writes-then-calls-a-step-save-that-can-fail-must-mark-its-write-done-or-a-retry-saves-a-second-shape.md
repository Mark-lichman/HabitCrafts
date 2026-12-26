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

A step that does two writes can fail between them. It saves its own data, then it saves the next step name through `advance`. The second write can fail while the first has landed.
If the step stays mounted and its state does not know the first write landed, a retry repeats that write. A write with a fixed id is safe to repeat. A write that mints a new id on every pick is not.

Rule: when a step makes a write that cannot be undone, record the write in the step state before the step-name save. Make the retry path reuse or show the saved result, not the picker.

Live instance: the Add your study sheet entry in `lib/quiet_room/onboarding/material_step.dart` (sheet-upload-and-extraction phase 2, Task 3).
The upload adds the sheet material (write 1), then `onAdded` saves the step (write 2), which can fail. Before the fix, the next tap opened a fresh upload, so the account held two sheets and two counted extractions.
A fix round added `_addedSheetId` to the step state. A retap now runs `_addedSheetId ?? await openSheetUpload(...)`, so it re-runs only the step save.
Leaving the step and coming Back builds a new state with a null id, so a second upload there is the learner's own choice.
The same window also hid the Try again button when a retry deleted the material and then failed to add it (the stream then emits null). A fix round covered it.

History: the rule was first found in onboarding phase 5 (Task 15) on the old tree step. `_TreeStepState._save` saved the starter tree's small goals, the step save failed, and Pick another shape could save a second tree. The fix set `_open` after `saveSmallGoals` and showed `kTreeSavedLine`. That step, `goal_steps.dart` and `kTreeSavedLine` were deleted when onboarding became one screen (#610). The starter tree save now lives in `lib/quiet_room/goals/starter_tree_widget.dart`.

Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]], [[a-retried-pick-step-re-empties-the-record-and-loses-new-answers]].

Verify still present before acting: Grep `_addedSheetId` in `lib/quiet_room/onboarding/material_step.dart` (3 hits on main, 2026-12-26).
