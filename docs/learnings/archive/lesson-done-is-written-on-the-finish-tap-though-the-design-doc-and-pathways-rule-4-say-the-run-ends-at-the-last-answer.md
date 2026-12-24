---
name: lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer
description: "Resolved in phase 4, lesson_done is written at the last answerable try, though GLOSSARY.md still says last try."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-3
  type: project
  keywords: [lesson_done, markLessonDone, Finish tap, last answer, D4, pathways rule 4, _isLastTry, _writeDone, first run, unfinished lesson, rule card, trailing rule card, last answerable try, GLOSSARY.md, resolved]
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

Phase 4 resolution (Task 26, landed tip e2ca5a0, read at its source tree 045e9b0, rung 2): the trailing rule card edge is closed. `_isLastTry` now tests that no answerable try follows, and the misses round is added or empty. The operator ruled for the first fork on 2026-12-18. Test title: "a learner who leaves before a closing rule card still finishes" in `test/lesson_session_test.dart`.
- The task's audit found two sibling comments still saying "last try": `markLessonDone` in `lib/components/pages/quiet_room_mastery/jp_store.dart` and the `jp_event.dart` header. The polish task fixed them, and the design doc and pathways rule 4 now say "last answerable try".
- Still live at the tip: `GLOSSARY.md` line 13 (First run row) says "It ends when the last try is answered". The polish task swept `lib`, `test` and `docs` only. Three audit seats asked for the fix with `phaseClose` and no later commit landed it. See [[a-repo-root-glossary-escapes-a-sweep-of-lib-test-and-docs-so-it-keeps-the-old-rule-wording]].
- The ruled wording is "last answerable try". Verify still present before acting: Grep `last try` in `GLOSSARY.md`.

> archived 2026-12-23: resolved — moved to archive
