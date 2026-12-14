---
name: the-library-lessons-tab-has-firestore-article-groups-with-no-lesson-number-so-a-plan-line-that-each-row-opens-its-lesson-page-fits-only-the-course-rows
description: "The Library Lessons tab holds Firestore article-group rows with no lesson number, so only the course rows can open a lesson page."
metadata:
  type: project
  keywords: [Library Lessons tab, LessonsRecord, article group, openLessonPageRoute, onTap null, bug 424, lesson page, course lesson rows, plan item 2, inert row]
  provenance: code-verified
  slug: the-library-lessons-tab-has-firestore-article-groups-with-no-lesson-number-so-a-plan-line-that-each-row-opens-its-lesson-page-fits-only-the-course-rows
  phase: 4
  tags: [library, plan-mismatch, navigation, onboarding]
  created: 2026-12-13
---

Bug #424 item 2 said each row in the Library Lessons tab should open that lesson's page. The plan slice named the `onTap: null` rows.
Those rows are `LessonsRecord` documents, which are article groups. `lib/backend/schema/lessons_record.dart` holds title, order, articles, description, icon and categories. It holds no course lesson number, and `LessonPageWidget` needs one.
So no tap target can be built for them. Task 22 read the bug as "uploaded course lessons do not open". It added one tappable row per course lesson (`openLessonPageRoute(context, n)`) and left the article-group rows at `onTap: null` with a comment that says why.
Three audit seats called this inside the mechanism latitude. No issue was raised.

Rule: when a slice says "each row opens X", check that the row's data type can name X before assigning the task. If it cannot, write which rows the line covers.
The article-group rows stay inert. If the operator wants them to open something, that is a new design call, such as opening the group's first article.
Related: [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]].

Test note from the same task: a widget test that reads the real course through a static cached `LessonCatalog` future must preload it inside `tester.runAsync`, as `preloadCourse` does in `test/library_lessons_open_test.dart`. A cached future made in one fake-async zone never completes in the next test's zone.

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `4b6f24b`, the second parent of the landed merge `503b475` (rung 2). Verify still present before acting: Grep `onTap: null` and `openLessonPageRoute` in `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`.
