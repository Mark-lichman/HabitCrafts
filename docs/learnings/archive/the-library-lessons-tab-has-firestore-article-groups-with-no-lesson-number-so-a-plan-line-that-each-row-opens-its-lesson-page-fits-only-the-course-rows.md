---
name: the-library-lessons-tab-has-firestore-article-groups-with-no-lesson-number-so-a-plan-line-that-each-row-opens-its-lesson-page-fits-only-the-course-rows
description: "The Library Lessons tab once held inert article-group rows with no lesson number, and phase 5 removed them."
metadata:
  type: project
  keywords: [Library Lessons tab, LessonsRecord, article group, openLessonPageRoute, onTap null, bug 424, lesson page, Week rows, empty state flash, _jpSettled, Nothing here yet, kLibraryLessonsEmpty, inert row]
  provenance: code-verified
  slug: the-library-lessons-tab-has-firestore-article-groups-with-no-lesson-number-so-a-plan-line-that-each-row-opens-its-lesson-page-fits-only-the-course-rows
  phase: 5
  tags: [library, plan-mismatch, navigation, onboarding, resolved]
  created: 2026-12-13
---

Bug #424 item 2 said each row in the Library Lessons tab should open that lesson's page. The plan slice named the `onTap: null` rows.
Those rows were `LessonsRecord` documents, which are article groups. They hold title, order, articles, description, icon and categories, and no course lesson number. `LessonPageWidget` needs one, so no tap target could be built for them.
Onboarding task 22 added one tappable row per course lesson and left the article-group rows inert with a comment that says why.

Rule: when a slice says "each row opens X", check that the row's data type can name X before assigning the task. If it cannot, write which rows the line covers.
Related: [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]].

Resolved in phase 5, task 10: the Week rows and the article-group rows are gone from the Lessons tab. A test bars `Week` and `LessonsRecord` in the widget. The old rows were the only callers that passed `onTap: null`, so the row helper's `onTap == null` branches have no caller left. They are dead and harmless.

New gotcha from the same task. Removing the stream spinner left the Lessons tab saying "Nothing here yet" on every cold open. `_jp` is null both while `_loadJp` runs and when the account has no material. An audit seat found it, and the fix added `_jpSettled`, set after the load on every outcome. The empty line shows only when `_jpSettled` is true. Rule: when a loading spinner is removed, the empty branch must wait for a settled flag, and a test must assert the empty line is absent before `settle()`.

Test note: a widget test that reads the real course through a static cached `LessonCatalog` future must preload it inside `tester.runAsync`, as `preloadCourse` does in `test/library_lessons_open_test.dart`. A cached future made in one fake-async zone never completes in the next test's zone.

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Grep `_jpSettled` and `kLibraryNothingMatches` in `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart` (found at lines 96 and 80). `LessonsRecord` and `Week` no longer appear in that file.

> archived 2026-12-23: resolved — moved to archive
