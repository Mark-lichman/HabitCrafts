---
name: learner-strings-that-say-todays-lesson-for-the-daily-practice-survive-the-daily-lesson-rename-until-an-operator-ruling
description: "Four learner strings still call the daily practice a lesson, and the operator has not ruled on them."
metadata:
  type: project
  keywords: [today's lesson, Start today's lesson, welcome back, first day step, tonight card, daily practice, lesson meaning, rename straggler, NO-DAILY-LESSON, open ask, learner copy]
  provenance: code-verified
  slug: learner-strings-that-say-todays-lesson-for-the-daily-practice-survive-the-daily-lesson-rename-until-an-operator-ruling
  phase: 4
  tags: [copy, rename, open-ruling, lessons-and-learning-tree]
  created: 2026-12-18
---

Plan 2026-12-16 gave "lesson" a new meaning: a 10 to 15 minute cut of a sheet. The daily session became "daily practice". End state 10 and D15 name only the spelling "daily lesson", so the grep floor passed at the landed tip.
Learner strings still call the daily practice a lesson:
- `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart` line 70, "Today's lesson has N items."
- `lib/quiet_room/onboarding/first_day_step.dart` line 33 "Start today's lesson" and line 39 "Today shows your lesson each day."
- `lib/components/pages/quiet_room_mastery/tonight_card.dart` line 741, "Loading tonight's lesson."
- Tests pin them: `test/welcome_back_test.dart` and `test/onboarding_first_day_test.dart`. `docs/japanese-lessons.md` says "The lesson holds `kLessonSize` items".

Home now shows a lesson card beside daily practice, so a learner can read "lesson" two ways. The last audit raised an ask with two forks: reword to "today's practice" with the tests and doc prose, or leave them. No ruling is recorded.
Also still named lesson, outside the grep: `kLessonSize`, `LessonMoved` and the `_lesson` key in `quiet_room_today_widget.dart`. A later plan can rename them.
Rule: when a rename gives a word a new meaning, grep the bare word in learner copy as well as the old compound. Related: [[the-pathways-doc-heading-is-now-daily-practice-while-plan-builder-comments-still-cite-daily-lesson-rule-numbers-until-task-14]].

Superseded in part in phase 6 (agent-unverified, from audit pins): Task 28 reworded the four strings and the three learner strings above, so this state is history. See [[the-four-first-day-and-empty-course-strings-now-say-practice-in-code-while-the-worker-report-says-they-were-left]].

Grounding: read on the `_refinery` worktree of this run, branch ref `045e9b0`, the source tree of the landed tip `e2ca5a0` (rung 2). Verify still present before acting: Grep `today's lesson` (case-insensitive) under `lib`.

> archived 2026-12-23: resolved — moved to archive
