---
name: starter-lessons-numbered-minus-19-to-0-print-as-di-minus-19-ka-on-every-lesson-label-site
description: "The starter course lessons are numbered -19 to 0, so every lesson text must go through lessonLabel or goalLessonName."
metadata:
  type: project
  keywords: [starter course, lesson number, negative lesson, 第課 label, lesson label, lessonLabel, goalLessonName, reviewLessonName, kana lessons, display, Starter lesson K, can-do line, goal sheet label, #417]
  provenance: code-verified
  slug: starter-lessons-numbered-minus-19-to-0-print-as-di-minus-19-ka-on-every-lesson-label-site
  phase: 3
  tags: [onboarding, starter-course, display, resolved]
  created: 2026-12-12
---

The starter course lessons carry the numbers -19 to 0, so they sort before lesson 1.
The plan asks for this, and the lesson reader takes an int.
A label of the form `第${lesson}課` would print `第-19課` to `第0課` for a starter word.
A string of the form `lesson ${n}` would print `lesson -19`.

Resolved at the phase 3 landed content, in two steps.

1. The 第N課 sites (operator ruling A, 2026-12-13, Task 18).
   `lib/quiet_room/lesson_label.dart` holds `lessonLabel(int lesson)`.
   It returns `第N課` for a lesson of 1 or more, and `Starter lesson K` below 1, where K counts from 1 in sort order (lesson -19 is K 1, lesson 0 is K 20).
   `kStarterLessonCount` is 20, and `test/lesson_label_test.dart` checks it against `assets/jsons/starter_course/jp_lessons.json`.
   Nine lib files import it, among them `probe_widgets.dart` (`reviewLessonName`), `item_detail_widget.dart` and `quiet_room_lesson_widget.dart`.

2. The Goals text (Task 19, #417).
   `goalLessonName(int lesson, {bool capital})` in `lib/quiet_room/goals/goal_setup_widget.dart` returns "lesson 3" ("Lesson 3" with `capital`) for 1 or more, and `lessonLabel(lesson)` below 1.
   `SheetTools.label` and the can-do lines in `lib/quiet_room/goals/starter_tree.dart` and `goal_setup_widget.dart` now use it.
   `test/starter_tree_test.dart` pins the text for lessons -19, 0 and 3, including the everyday and exam lines (added after the audit found those two unpinned).

What to do:
- Before a task adds text that shows a lesson number, route it through `lessonLabel`, or `goalLessonName` for goal text.
- A grep for `第\$` misses the English "lesson ${...}" strings. Grep `lesson \$` too.
- Two raw sites remain in `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart`: `Speak lesson ${lesson['lesson']}` and `No grammar lesson ${...}`. The starter course has no grammar file, so these print a sample's grammar lesson number (the audit did not check the sign). Check this again if a starter grammar lesson is ever added.
- Do not change the numbers to dodge the label. The sort-before-lesson-1 rule depends on them.

Locate-cue: verify still present before acting. Found at `lib/quiet_room/lesson_label.dart` and `lib/quiet_room/goals/goal_setup_widget.dart` (`goalLessonName`) @ phase 3, read in the `_refinery` worktree on `integration/onboarding/phase-3` (HEAD `01c02e5`, the non-base parent of landed tip `097e744`), rung 2 by branch not exact SHA.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].
