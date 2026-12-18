---
name: a-five-phrase-sweep-for-lesson-meaning-missed-previous-lesson-next-lesson-finished-lessons-and-a-journeys-heading
description: "Task 28 and the polish task swept lesson wording by fixed phrases, and the end state grep could not see the sites they missed."
metadata:
  type: project
  keywords: [daily practice rename, lesson meaning, sweep, fixed phrases, previous lesson, next lesson, finished lessons, journeys.md J13, Daily Japanese lesson, NO-DAILY-LESSON, phase close polish, comment lag, test title]
  provenance: agent-unverified
  slug: a-five-phrase-sweep-for-lesson-meaning-missed-previous-lesson-next-lesson-finished-lessons-and-a-journeys-heading
  phase: 6
  tags: [docs, rename, sweep, cascading-impact, lessons-and-learning-tree]
  created: 2026-12-18
---

Recurrence of [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]] and [[a-sweep-that-qualifies-a-claim-by-grepping-fixed-phrases-misses-spelling-twins-and-a-false-exclusion-reason]]. The change this time: "lesson" now means a 10 to 15 minute cut of a sheet, and the day's session is the daily practice.

End state 10 greps `daily[ _-]?lesson`. It passed every round while the daily practice was still called a lesson in other words. Task 28 took three fix rounds. The polish task then grepped five phrases: "lesson card", "lesson moved", "day's lesson", "first lesson" and "lesson holds". The terminal audit of the polish task (pin 895c3fa) still raised absorb findings for phrases outside that list:
- "previous lesson", "next lesson" and the heading "Daily Japanese lesson" in `docs/testing/journeys.md` (J13 to J15). A tester who reads "previous lesson was finished" checks the wrong trigger for `kNewPerDayFinished`. The End state 10 regex misses the heading because "Japanese" sits between the words.
- "Start the lesson" in `docs/testing/learning-mastery-test-plan.md` step 2. Home now has a lesson card, so the tester can tap the wrong card.
- "the lesson draws" in `test/relaunch_test.dart` and "no lesson predates both" in `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`.
- Four doc comments in `lib/components/pages/quiet_room_mastery/plan_builder.dart` ("one lesson", "One row of the lesson", "the lesson was built") and the `relaunch.dart` header paragraph.

Their `phaseClose` flags did not stop the phase landing, so treat these as likely live. Not re-read at the landed tip.

Why it repeats: each sweep greps phrases it already knows. A word with a new meaning needs a grep of the bare word across `lib`, `test`, `docs/testing` and comments, then a triage of each hit. Keep these as code names: `kLessonSize`, `kNewPerLesson`, `lessonMovedOf`, the `lessonCard` finder and course-lesson phrases such as "studied lesson".

Grounding: the landed tip 130eb83 was not readable. Rung 1 failed, because the cwd HEAD was `exp/extraction-lab`. Rung 2 failed, because the `_refinery22` entry matched the tip but its worktree was reaped. This comes from audit rationale at pins a979b66, f769fda and 895c3fa. Verify still present before acting: Grep `previous lesson` and `Daily Japanese lesson` in `docs/testing/journeys.md`.
