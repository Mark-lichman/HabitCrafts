---
name: the-lesson-answer-sheet-reads-answerprogressof-so-a-right-answer-in-a-full-format-still-shows-plus-one-after-the-item-page-and-practice-moved-to-countedprogressof
description: "End state 9 says a full format shows no +1, but the lesson answer sheet still reads the raw fold step."
metadata:
  type: project
  keywords: [answerProgressOf, countedProgressOf, lesson_session_widget, lessonGainOf, creditProgress, kNoNewTick, ProgressGainLine, full format, +1, What grew, End state 9, #486]
  provenance: code-verified
  slug: the-lesson-answer-sheet-reads-answerprogressof-so-a-right-answer-in-a-full-format-still-shows-plus-one-after-the-item-page-and-practice-moved-to-countedprogressof
  phase: 5
  tags: [open, plan-mismatch, lessons, sheet-upload-and-extraction]
  created: 2026-12-20
---

End state 9 of the sheet-upload plan says a full format shows no +1 (#486). Phase 5 tasks 11 and 12 added `countedProgressOf` in `item_detail_widget.dart`. It returns null for a credit in a format already full.
The item page History, the Practice now card and the daily practice card read it.

The lesson answer sheet does not. `lesson_session_widget.dart` still sets `progress` from `answerProgressOf(before, after)` for a catalogued item. The fold keeps adding credits past the need inside Learning, so that call returns a tick with `have` above the need, and `lessonGainOf` shows +1.
The sibling branch for an uncatalogued item is right: `creditProgress` in `lesson_tries.dart` returns null when `before >= need`, and `kNoNewTick` is the line for it.

No phase 5 task owned the file. Task 12 listed `right_answer.dart` and `session_widget.dart`. Audit seats of tasks 11 and 12 each raised it. Task 12's seat marked it absorb at phase close. The phase landed with it open.
Proposed fix: call `countedProgressOf` at that line, update the `lesson_tries.dart` doc, and add a lesson-session test for a right try in a full format that expects `kNoNewTick`. Task 11 had asked the operator which task should own it, with a fork to seed one next phase or leave the fold's read.
The same value feeds What grew (`lesson_end_widget.dart`), `session_layout.dart` and `tree_panel_widget.dart`.

Pattern: a rule moved to a new reader needs a grep for every caller of the old reader, not only the screens the slice names. Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]], [[a-same-kana-label-fix-on-one-panel-producer-left-the-daily-practice-producer-and-the-end-card-and-five-list-pages]].
Also `countedProgressOf` lives in a mastery page file that imports the session files, so a lesson file importing it adds an import cycle. `AnswerProgress` in `mastery_rule.dart` is the neutral home, and that file sits in no task's Files.

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Grep `answerProgressOf` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at line 359).

> archived 2026-12-23: resolved — moved to archive
