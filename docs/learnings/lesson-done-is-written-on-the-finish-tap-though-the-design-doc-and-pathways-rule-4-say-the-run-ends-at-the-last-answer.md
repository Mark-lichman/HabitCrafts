---
name: lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer
description: "Resolved in phase 3, lesson_done is written at the last answer, but a trailing rule card still leaves it to the Finish tap."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-2
  type: project
  keywords: [lesson_done, markLessonDone, Finish tap, last answer, D4, pathways rule 4, _isLastTry, _writeDone, first run, unfinished lesson, rule card, trailing rule card, open ruling]
  provenance: code-verified
  slug: lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer
  phase: 3
  tags: [open-ruling, plan-mismatch, lessons-and-learning-tree]
  created: 2026-12-17
---

Phase 2 state: plan D4, `docs/learning-and-mastery-pathways.md` rule 4 and the design doc say a first run ends when its last try is answered. `lib/quiet_room/lessons/lesson_session_widget.dart` wrote `lesson_done` only in `_finish`, which ran on the Finish tap. A learner who left after the last answer kept the lesson unfinished.

Phase 3 resolution (Task 23, landed tip 2d789d3): `_record` now starts `_writeDone()` when `!repeat && _isLastTry`. `_isLastTry` is true on the run's last index when the misses round is added or empty. `_finish` awaits the same write through `_doneWrite`, so it runs once. The write never calls `setState` or reads context, so it ends the same way after the session is gone. The Finish label reads `_isLastTry`, so label and write time agree.

Residual edge, still open at the tip: `_isLastTry` tests the run's last index. If a rule card is the final try, which a pattern with no example or practice try can cause, the last answerable try starts no write. A learner who leaves at that card keeps the lesson unfinished. Finish still writes it, so no data is lost. The audit raised it as an ask with two forks:
- Write at the last answerable try, so `_isLastTry` tests that no answerable try follows.
- Keep the literal last try, as now.

No ruling is recorded. Task 23's audit also found two comment lines that overclaimed. They said a lesson with no try writes `lesson_done` in `_finish`, which is false, because that lesson builds a spinner with no button. No test closes the session while the write is still open. The audit rated both as Nits and absorbed them.

Verify still present before acting: Grep `_isLastTry` and `_writeDone` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at phase 3, landed tip 2d789d3).
