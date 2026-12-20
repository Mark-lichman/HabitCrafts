---
name: an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial
description: "A learner whose only material is an uploaded sheet gets CourseNoMaterial from ItemCatalog.load, so pills and the tree step dead-end."
metadata:
  type: project
  keywords: [CourseNoMaterial, ItemCatalog.load, sheets-only account, lesson_session_page, TreeStep, goal_steps, CourseMaterial.loadable, uploaded items, ready sheet, kSheetUploadReady, Your tree, no mastery]
  provenance: code-verified
  slug: an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial
  phase: 2
  tags: [gotcha, flutter, sheet-upload-and-extraction, open-ask, dormant]
  created: 2026-12-20
---

A sheet material is not loadable: `CourseMaterial.loadable` covers only the starter course and samples. An account that chose Add your study sheet and nothing else has no loadable material.
`ItemCatalog.load()` reads the course, so it throws `CourseNoMaterial` for that account. Three readers hit this. Each was raised by an audit seat in phase 2 and none was fixed before land.

1. The lesson session page. Task 4 made Your tree draw a pill for each ready sheet lesson, and gave the tree its own empty lookup for the missing catalog. `LessonSessionPage._load` still runs `widget.lookup ?? (await ItemCatalog.load()).byId`, so opening that pill shows the not-opened line. One audit round marked it absorb, the next rounds raised it as an open ask, and the line is unchanged at the tip.
2. The onboarding tree step. After a sheet-only add, `TreeStep.loaded` in `lib/quiet_room/onboarding/goal_steps.dart` calls `ItemCatalog.load()`. The step shows Your setup did not load with Try again, and never advances.
3. Mastery. Uploaded items get ids built from the sheet id, so they are absent from `ItemCatalog`. A learner can open and answer an uploaded lesson, but `recordAnswer` leaves mastery alone for a null item, and no pill fills.

Both flows are dormant today. `kSheetUploadReady` is false in `lib/quiet_room/onboarding/material_step.dart`, because the committed eval report records a miss. The path goes live the day a later run turns the flag on.

The operator had not ruled when this phase landed. The forks the audit offered:
- Session page and tree step treat `CourseNoMaterial` as an empty catalog, so attempts record with a null item and the pill does not fill.
- Onboarding also adds the starter course beside the sheet, so a catalog exists.
- Keep the session as is until a later task feeds ready-sheet items into `ItemCatalog` and the plan builder.

Before turning the flag on, run the sheet-only path end to end on a fresh account: add a sheet, reach the tree step, confirm Looks right, open a pill, answer. Unit tests passed `lookup` and `sheets` directly, so none reached this path.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Grounding: rung 2 (the `_refinery` worktree of this run, tip d746cff). The session page line was read there. The tree step claim and the mastery claim rest on audit rationale and were not re-read. Verify still present before acting: Grep `ItemCatalog.load` in `lib/quiet_room/lessons/lesson_session_page.dart` (line 182).
