---
name: an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial
description: "A learner whose only material is an uploaded sheet gets CourseNoMaterial from ItemCatalog.load, so pills and the tree step dead-end."
metadata:
  promoted: dev/2026-12-23-navigation-and-journeys@phase-1
  type: project
  keywords: [CourseNoMaterial, ItemCatalog.load, sheets-only account, lesson_session_page, TreeStep, goal_steps, CourseMaterial.loadable, uploaded items, ready sheet, kSheetUploadReady, Your tree, no mastery]
  provenance: agent-unverified
  slug: an-account-whose-only-material-is-a-sheet-has-no-item-catalog-so-the-lesson-session-and-the-onboarding-tree-step-throw-coursenomaterial
  phase: 2
  tags: [gotcha, flutter, sheet-upload-and-extraction, open-ask, dormant]
  created: 2026-12-20
---

A sheet material is not loadable: `CourseMaterial.loadable` covers only the starter course and samples. An account that chose Add your study sheet and nothing else has no loadable material.
`ItemCatalog.load()` reads the course, so it throws `CourseNoMaterial` for that account. Three readers hit this. Each was raised by an audit seat in phase 2 and none was fixed before land.

1. The lesson session page. Task 4 made Your tree draw a pill for each ready sheet lesson, and gave the tree its own empty lookup for the missing catalog. `LessonSessionPage._load` ran `widget.lookup ?? (await ItemCatalog.load()).byId`, so opening that pill showed the not-opened line. Phase 3 fixed it, see the update below.
2. The onboarding tree step. After a sheet-only add, `TreeStep.loaded` in `lib/quiet_room/onboarding/goal_steps.dart` calls `ItemCatalog.load()`. The step shows Your setup did not load with Try again, and never advances.
3. Mastery. Uploaded items get ids built from the sheet id, so they are absent from `ItemCatalog`. A learner can open and answer an uploaded lesson, but `recordAnswer` leaves mastery alone for a null item, and no pill fills. Phase 3 fixed it, see the update below.

Both flows are dormant today. `kSheetUploadReady` is false in `lib/quiet_room/onboarding/material_step.dart`, because the committed eval report records a miss. The path goes live the day a later run turns the flag on.

The operator had not ruled when this phase landed. The forks the audit offered:
- Session page and tree step treat `CourseNoMaterial` as an empty catalog, so attempts record with a null item and the pill does not fill.
- Onboarding also adds the starter course beside the sheet, so a catalog exists.
- Keep the session as is until a later task feeds ready-sheet items into `ItemCatalog` and the plan builder.

Before turning the flag on, run the sheet-only path end to end on a fresh account: add a sheet, reach the tree step, confirm Looks right, open a pill, answer. Unit tests passed `lookup` and `sheets` directly, so none reached this path.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Update, phase 3 (audit-sourced, not re-read at the landed tip):
- Items 1 and 3 are fixed. `LessonSessionPage._load` now runs `widget.lookup ?? await courseItemLookup()`, and `courseItemLookup` in `lib/quiet_room/lessons/lesson_builder.dart` returns an empty lookup on `CourseNoMaterial`. Your tree uses the same helper. Ready-sheet items now join the catalog, and the replay reads `replayLookup`, see [[a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup]].
- The first phase 3 try had no session-page test, because every session test passed `lookup:` and never reached the default. A late-fix round added tests in `test/own_sheet_items_test.dart` with a source that throws `CourseNoMaterial`. A second audit found its third test threw from `courseLessonSheets`, which runs before `courseItemLookup`, so the narrow catch was still unguarded. A direct test of `courseItemLookup` with a broken source was added. Rule: an error injected at an earlier call can hide the branch you meant to test. See [[a-widget-with-an-optional-dependency-needs-a-test-that-passes-null-because-the-route-builder-passes-none]].
- Item 2 is not recorded as fixed. About 25 other callers of `ItemCatalog.load()` still have no `CourseNoMaterial` arm, for example the daily launch sites, `quiet_room_lesson_widget.dart`, `quiet_room_practice_widget.dart`, `drill_recorder.dart` and the goal pages. Nobody checked which a sheets-only account can reach. Run the sheet-only path end to end before turning the flag on.

Update, navigation-and-journeys phase 1 (Task 17, #564; audit-sourced, one construct re-read near the tip):
- Home now builds its Tonight plan over the ready-sheet items, so a sheets-only account sees Start and Extra practice where it saw the pick-material line. Start opens `SessionWidget`, and `SessionWidget._start` in `lib/components/pages/quiet_room_mastery/session_widget.dart` still awaits `JpGrammarData.load()` with no `CourseNoMaterial` arm. The session never starts, and `initState` does not await `_start`. `SeedConfirmWidget._confirm` calls the same load. The audit parked this as an ask: absorb a catch with an empty grammar, or file a task. No ruling was threaded at land.
- `launchLessons` in `lib/components/pages/quiet_room_mastery/relaunch.dart` returns null on any failure. A failed ready-sheet read therefore looked the same as no sheet and showed the pick-material line. Task 17 added an optional `onError` and a `noCourseError` helper so a caller can tell the two apart. The root cause sits in `readySheetLean` and `courseLessonSheets`, which turn a failed read into no sheet. A fence kept the task out of both files, so they are left for a ruling.
- Task 17 edited `relaunch.dart` though no plan Files row named it. The change is backward compatible.

Update, navigation-and-journeys phase 2 (seed-1, #589; read at the landed tip):
- The Start and Confirm gap named above is fixed. `JpGrammarData.loadOrNoCourse` in `lib/components/pages/quiet_room_grammar/jp_study_kit.dart` catches only `CourseNoMaterial` and returns null. `SessionWidget._start` builds its cards over an empty grammar map for null. `SeedConfirmWidget._confirm` passes null prefs and null grammar for null. See [[a-seed-confirm-with-no-course-grammar-skips-the-v2-import-instead-of-running-it-over-an-empty-grammar]].
- The narrow catch matters: `CourseNoMaterial` extends `CourseUnavailable`, so a catch widened to the parent would fail open on an offline read. `test/home_sheets_only_test.dart` now throws the parent `CourseUnavailable` as well, after an audit Nit asked for it.
- `ItemCatalog.loadOrNoCourse` is in `lib/components/pages/quiet_room_mastery/item_catalog.dart` and is used by `review_page.dart` and `tonight_card.dart`. The other `ItemCatalog.load()` callers listed above were not swept in this phase.

Grounding at phase 2: rung 2 (the `_refinery` worktree of this run, tip d746cff). The session page line was read there. The tree step claim and the mastery claim rest on audit rationale and were not re-read. Verify still present before acting: Grep `courseItemLookup` in `lib/quiet_room/lessons/lesson_session_page.dart` (it replaced `ItemCatalog.load` at line 187 in phase 3), and Grep `ItemCatalog.load` in `lib/quiet_room/onboarding/goal_steps.dart` for item 2.
