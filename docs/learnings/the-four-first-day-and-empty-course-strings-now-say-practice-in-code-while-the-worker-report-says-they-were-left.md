---
name: the-four-first-day-and-empty-course-strings-now-say-practice-in-code-while-the-worker-report-says-they-were-left
description: "Task 28 reworded four learner strings to practice, but its worker report says two were left, and the Checkpoint ruling is unrecorded."
metadata:
  type: project
  keywords: [first day step, kFirstDayTitle, kFirstDayAgainLabel, kTonightCourseEmpty, Your first practice, daily practice, lesson meaning, worker report stale, parked ask, checkpoint ruling, learner copy, habit hint]
  provenance: agent-unverified
  slug: the-four-first-day-and-empty-course-strings-now-say-practice-in-code-while-the-worker-report-says-they-were-left
  phase: 6
  tags: [copy, rename, open-ruling, lessons-and-learning-tree]
  created: 2026-12-18
---

This updates an earlier, now archived lesson about learner strings that said "today's lesson" for the daily practice. That lesson was true at phase 4.

Task 28 (phase 6) reworded learner strings for the daily practice to "practice". Commit 48a67be took fork (a) of the parked ask for four strings. Two of them still ship on main:
- `kFirstDayTitle` is "Your first practice" in `lib/quiet_room/onboarding/first_day_step.dart`.
- `kTonightCourseEmpty` ends "so there is no practice today" in `lib/components/pages/quiet_room_mastery/tonight_card.dart`.

The other two are gone. The navigation-and-journeys onboarding rewrite removed `kFirstDayAgainLabel` ("Open the practice again") and the welcome line that ended "Then your first practice." The header comment of `lib/quiet_room/onboarding/onboarding_widget.dart` now says the screen asks one question and has no welcome step.

The worker report said the first two were left for an operator ruling. The pinned diff said they were reworded. Three audit seats and the gate audit took the diff over the report. Rule: read the pinned blob, not the worker report, when the two disagree.

No test pins the literals. Tests read the constants by name, so a revert to fork (b) is a string edit and moves no test.

Still unruled:
- `runFirstPractice` in `first_day_step.dart` opens `openReviewSession`, the daily practice. A learner with no lesson answer gets no New until a first lesson opens, so "first practice" may open a thin session for a brand-new learner.
- Habit hints still say "do the lesson on the train home" (`lib/quiet_room/goals/big_goal_widget.dart`) and "do the lesson at lunch" (`lib/quiet_room/goals/goal_setup_widget.dart`). The "do one lesson" hint went away with `goal_steps.dart`.
- Left on purpose: the adopted-files `nav.dart` row that `test/nav_register_onboarding_steps_test.dart` pins. The crash reason is now "onboarding: first practice open failed" and the `OpenFirstLesson` typedef is gone, so those older carve-outs no longer apply.

Verify still present before acting: Grep `Your first practice` under `lib/quiet_room/onboarding`, `kTonightCourseEmpty` in `tonight_card.dart`, and `do the lesson` under `lib/quiet_room/goals`.
