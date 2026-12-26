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

A sheet material is not loadable: `CourseMaterial.loadable` covers only the starter course and samples. An account whose only material is an uploaded sheet has no loadable material, so `ItemCatalog.load()` throws `CourseNoMaterial` for it.

Rule: every reader a sheets-only account can reach must handle `CourseNoMaterial`. Catch only `CourseNoMaterial`, never its parent `CourseUnavailable`, or an offline read fails open. Unit tests that pass `lookup` or `sheets` directly never reach the default path, so run the sheet-only path end to end on a fresh account before `kSheetUploadReady` goes on: add a sheet, reach the tree, open a pill, answer.

Fixed and landed:
- The lesson session page. `LessonSessionPage._load` in `lib/quiet_room/lessons/lesson_session_page.dart` runs `widget.lookup ?? await courseItemLookup()`, and `courseItemLookup` returns an empty lookup on `CourseNoMaterial`. Ready-sheet items join the lookup, see [[a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup]].
- Mastery of uploaded items, through the same own-sheet lookup.
- Start and Confirm on Home. `JpGrammarData.loadOrNoCourse` (`jp_study_kit.dart`) and `ItemCatalog.loadOrNoCourse` (`item_catalog.dart`) return null only on `CourseNoMaterial`. See [[a-seed-confirm-with-no-course-grammar-skips-the-v2-import-instead-of-running-it-over-an-empty-grammar]].
- The old onboarding tree step (`TreeStep` in `goal_steps.dart`) that called `ItemCatalog.load()` is gone; onboarding became one screen in #610.

Still open: `kSheetUploadReady` is false in `lib/quiet_room/onboarding/material_step.dart`, so the path is dormant. About 20 plain `ItemCatalog.load()` callers remain with no `CourseNoMaterial` arm, for example `drill_recorder.dart`, `quiet_room_lesson_widget.dart`, `quiet_room_practice_widget.dart` and `goal_tree_widget.dart`. Nobody has checked which of them a sheets-only account can reach. `readySheetLean` and `courseLessonSheets` still turn a failed read into no sheet, so `launchLessons` callers need its `onError` to tell the two apart.

How to apply: an error injected at an earlier call can hide the branch you meant to test, see [[a-widget-with-an-optional-dependency-needs-a-test-that-passes-null-because-the-route-builder-passes-none]].
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Verify still present before acting: Grep `courseItemLookup` in `lib/quiet_room/lessons/lesson_session_page.dart`, and Grep `ItemCatalog.load()` under `lib/` for the open callers.
