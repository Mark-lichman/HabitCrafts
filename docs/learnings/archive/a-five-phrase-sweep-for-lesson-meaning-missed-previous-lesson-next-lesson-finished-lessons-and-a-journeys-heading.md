---
name: a-five-phrase-sweep-for-lesson-meaning-missed-previous-lesson-next-lesson-finished-lessons-and-a-journeys-heading
description: "Task 28 and the polish task swept lesson wording by fixed phrases, and the end state grep could not see the sites they missed."
metadata:
  type: project
  keywords: [daily practice rename, lesson meaning, sweep, fixed phrases, previous lesson, next lesson, finished lessons, journeys.md J13, Daily Japanese lesson, NO-DAILY-LESSON, phase close polish, comment lag, test title, wrapped header line, learning-mastery-test-plan row 6, OPM Planning node, daily_practice_test, resolved phase 7, lesson taught, doc pin test]
  provenance: code-verified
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

Phase 5 recurrence (landed tip e07071f): the phase 5 polish task (`p5-polish`) fixed the `relaunch_test.dart` comment and the plan builder comments, and its audits still found siblings. The "lesson draws" line is gone at the integration tip. These sites were still live there:
- `docs/testing/learning-mastery-test-plan.md` row 6 says "New pauses once the lesson passes about 15 minutes". The rule belongs to the daily practice. The first polish audit (pin 571fa75) marked it a behavior-class absorb, and the second polish audit (pin 33784b8) did not list it, so it landed unfixed. A tester can read it as a course lesson length rule.
- `test/daily_practice_test.dart` lines 1 and 2: the header says "Every case builds a" and then, on the next line, "lesson from a memory store". A one-line grep cannot see a phrase that wraps. The test titles at lines 200 ("the lesson numbers") and 1172 ("building a lesson writes nothing to the record") also name the practice a lesson. Keep the `lesson(store)` helper and `kLessonSize` as code names.
- `docs/testing/journeys.md` J13 preconditions still say "the lesson size, the new items per lesson". Two seats noted it and left it on purpose, because it names the kept constants `kLessonSize` and `kNewPerLesson`.
- The OPM Planning node in `docs/opm-sheet-extraction.gen.js` (line 120) says "the first lesson draws from any items". It is stale against the 2026-12-17 ruling that a new learner gets no New until a first lesson answer. The audit raised it as an `ask` with two forks: reword to "practice" and keep the #322 fallback claim, or restate rule 10. A word swap alone keeps a false claim. A fix must regenerate `docs/opm-sheet-extraction.drawio` (End state 12).

Why the polish sweeps still missed: a sweep of the exact phrases the last audit named cannot reach the next phrase. Triage every hit of the bare word `lesson` in the files the audit already named, then read the wrapped lines of file headers.

Phase 5 grounding: read in the `_refinery22` worktree on `integration/lessons-and-learning-tree/phase-5` (tip 33784b8, the non-base parent of landed tip e07071f), rung 2 by branch. Verify still present before acting: Grep `once the lesson passes about 15` in `docs/testing/learning-mastery-test-plan.md`.

Resolved in phase 7 (landed tip dcc751f, read in the `_refinery22` worktree on the phase 7 integration branch, rung 2): the phase 5 stragglers above are closed.
- Test plan row 6 now says "New pauses once the practice passes about 15 minutes." (seed-1). A new case in `test/daily_practice_test.dart` reads the row and pins that wording, so a later doc edit cannot bring the lesson wording back.
- `test/daily_practice_test.dart` line 200 now reads "the practice numbers: 10 items ..." and the header and line 373 comment say practice (seed-4). The first audit of seed-4 found the title typed "numbers:10", with no space after the colon, while the worker report quoted it with the space. A fix round restored the space. The blob outranks the report.
- The OPM Planning node in `docs/opm-sheet-extraction.gen.js` now says "no New until a first lesson answer", with the home lesson card as the way in (seed-5, operator ruling 2026-12-18). The drawio no longer holds "first lesson draws". The node leaves out the studied-sheet and foundation exceptions that rule 10 states, which the audit accepted as the ratified wording.
- The "lesson draws" phrase in the earlier paragraph of this note is past tense now. Do not read the present-tense line about the Planning node as live.
Still live at the tip: the title at line 443 of `test/daily_practice_test.dart` says "goal items a lesson taught", and `docs/learning-and-mastery-pathways.md` lines 208 and 225 carry the same phrase. Rename the doc and the title together. This phrase means the practice's teach card, so it reads wrong beside the new lesson meaning, though no test breaks.
A phase 7 seed task that adds a doc pin test is a cheap guard against the class: the test reads the row and asserts both the new wording and the absence of the old.

Earlier grounding (phase 6 note): the landed tip 130eb83 was not readable. Rung 1 failed, because the cwd HEAD was `exp/extraction-lab`. Rung 2 failed, because the `_refinery22` entry matched the tip but its worktree was reaped. This comes from audit rationale at pins a979b66, f769fda and 895c3fa. Verify still present before acting: Grep `previous lesson` and `Daily Japanese lesson` in `docs/testing/journeys.md`.

> archived 2026-12-26: resolved — moved to archive
