---
name: lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer
description: "The lesson_done event waits for the Finish tap, so a learner who leaves after the last answer keeps the lesson unfinished."
metadata:
  type: project
  keywords: [lesson_done, markLessonDone, Finish tap, last answer, D4, pathways rule 4, onFinished, first run, unfinished lesson, open ruling, _finish, _next]
  provenance: code-verified
  slug: lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer
  phase: 2
  tags: [open-ruling, plan-mismatch, lessons-and-learning-tree]
  created: 2026-12-17
---

Plan D4, `docs/learning-and-mastery-pathways.md` rule 4, the design doc and the `markLessonDone` comment in `lib/components/pages/quiet_room_mastery/jp_store.dart` say a first run ends when its last try is answered.

In `lib/quiet_room/lessons/lesson_session_widget.dart`, `_record` on the last try only sets `_answered`. `_finish` calls `markLessonDone`, and only `_next` calls `_finish`. So the write happens on the tap after the last answer sheet.

Effect: a learner who answers the last try and leaves writes no `lesson_done`. Home and the daily New scope still read the lesson as unfinished. The next run logs `Source.lesson` again, and the fold limits it to one tick per format per day. Data stays valid.

Fix round 2 reworded the file header to say the run ends on the Finish tap. The `onFinished` comment and the docs still say "last try is answered". The worker report also said "answered", which the code does not do.

Open ruling at land, sent to the operator:
- Write at the last answer, in `_record`, as rule 4 says.
- Keep the write at Finish, and reword D4, the design doc, rule 4 and the `onFinished` comment.

Verify still present before acting: Grep `markLessonDone` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found in `_finish` at phase 2, landed tip 5933caa).
