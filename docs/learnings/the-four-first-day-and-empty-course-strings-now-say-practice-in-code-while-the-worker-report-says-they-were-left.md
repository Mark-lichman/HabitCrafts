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

This updates [[learner-strings-that-say-todays-lesson-for-the-daily-practice-survive-the-daily-lesson-rename-until-an-operator-ruling]]. That lesson was true at phase 4.

Task 28 (phase 6) reworded learner strings for the daily practice to "practice". Commit 48a67be took fork (a) of the parked ask for four strings:
- `kFirstDayTitle` is now "Your first practice" in `lib/quiet_room/onboarding/first_day_step.dart`.
- `kFirstDayAgainLabel` is now "Open the practice again" in the same file.
- `kTonightCourseEmpty` now ends "so there is no practice today" in `lib/components/pages/quiet_room_mastery/tonight_card.dart`.
- The onboarding welcome line in `lib/quiet_room/onboarding/onboarding_widget.dart` now ends "Then your first practice."

The worker report said the first two were left for an operator ruling. The pinned diff says they were reworded. Three audit seats and the gate audit all took the diff over the report. Rule: read the pinned blob, not the worker report, when the two disagree.

No test pins any of the four literals. Tests read the constants by name, so a revert to fork (b) is four string edits and moves no test.

Still unruled after phase 6:
- The first day step opens `openReviewSession`, the daily practice. The doc says a learner with no lesson answer gets no New until the home lesson card opens a first lesson. So "first practice" may open a thin session for a brand-new learner.
- Habit hints still say "do one lesson" (`lib/quiet_room/onboarding/goal_steps.dart`), "do the lesson on the train home" (`lib/quiet_room/goals/big_goal_widget.dart`) and "do the lesson at lunch" (`lib/quiet_room/goals/goal_setup_widget.dart`).
- Left on purpose: the crash reason "onboarding: first lesson open failed", the `OpenFirstLesson` typedef, and the adopted-files `nav.dart` row that `test/nav_register_onboarding_steps_test.dart` pins. Renaming the crash reason would split crash reports.

Grounding: the landed tip 130eb83 was not readable. Rung 1 failed, because the cwd HEAD was `exp/extraction-lab` and `lib/quiet_room/item_label.dart` was absent there. Rung 2 failed, because the `_refinery22` entry matched the tip but its worktree directory was already reaped. Facts come from gate-audit verdicts at pin 844097b (rung 4). Verify still present before acting: Grep `Your first practice` under `lib/quiet_room/onboarding`.
