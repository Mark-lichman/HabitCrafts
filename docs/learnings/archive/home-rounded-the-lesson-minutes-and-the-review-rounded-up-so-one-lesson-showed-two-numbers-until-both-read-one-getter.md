---
name: home-rounded-the-lesson-minutes-and-the-review-rounded-up-so-one-lesson-showed-two-numbers-until-both-read-one-getter
description: Home and the sheet review printed different minutes for one lesson until both read Lesson.shownMinutes
metadata:
  type: project
  keywords: [Lesson.shownMinutes, homeLessonMinutesLine, lessonCutLine, minutes rounding, round vs ceil, lesson estimate, 12 min 13 min, shared getter, two screens one number, board LTHome]
  provenance: code-verified
  slug: home-rounded-the-lesson-minutes-and-the-review-rounded-up-so-one-lesson-showed-two-numbers-until-both-read-one-getter
  phase: 6
  tags: [flutter, copy, consistency, pattern]
  created: 2026-12-22
---

Task 14r added minutes to the Home lesson card. It first used `lesson.minutes.round()`, so 12.4 read "12 min". The sheet review (`lessonCutLine`) already used `ceil()`, so the same lesson read "about 13 min".

A cascading-impact seat found it. A learner sees both screens for one lesson.

Fix (round 4 of Task 14r): a getter `Lesson.shownMinutes` in `lib/quiet_room/lessons/lesson_model.dart` (ceil, never under 1). `homeLessonMinutesLine` in `lib/components/pages/quiet_room_mastery/tonight_card.dart` and `lessonCutLine` in `lib/quiet_room/sheets/sheet_review_widget.dart` both read it. The review text is unchanged for every estimate.

Open: board LTHome may show a rounded number, and no seat could read the board. End state 11 (screenshot likeness) is a HARD check that no committed test decides. So the ceil choice matches the review, not the board.

Rule: when a new screen prints a number another screen already prints, add one shared getter and make both read it. Do not copy the rounding. Grep for the raw field (`Lesson.minutes`) to find every printer. Related: [[a-count-shown-on-a-recommendation-and-on-the-saved-skill-must-share-one-cutoff-or-an-item-mastered-today-reads-two-ways]].

Grounded on the `_refinery` worktree of this run, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `shownMinutes` under `lib`.

> archived 2026-12-23: resolved — moved to archive
