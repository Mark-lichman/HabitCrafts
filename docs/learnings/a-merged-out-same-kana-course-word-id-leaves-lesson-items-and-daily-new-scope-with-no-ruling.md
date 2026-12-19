---
name: a-merged-out-same-kana-course-word-id-leaves-lesson-items-and-daily-new-scope-with-no-ruling
description: "Hypothesis, the lesson builder's same-kana merge may retire the dropped word's id from daily New, and no ruling says that is intended."
metadata:
  type: project
  keywords: [same kana merge, _sameKanaRule, lesson builder, newItemScope, LessonStanding, mayBeNew, dropped id, daily New, Words count, D18, open ask, merged word]
  provenance: agent-unverified
  slug: a-merged-out-same-kana-course-word-id-leaves-lesson-items-and-daily-new-scope-with-no-ruling
  phase: 6
  tags: [lesson-builder, daily-practice, open-ask, hypothesis, lessons-and-learning-tree]
  created: 2026-12-18
---

Hypothesis from one audit seat, not checked at the landed tip.

`_sameKanaRule` in `lib/quiet_room/lessons/lesson_builder.dart` drops the later word of a same-kana, same-surface pair. `_fromCourse` applies it to existing course words, and each has its own catalog id. `Lesson.items` then holds only the first id.

`LessonStanding.newItemScope` in `daily_choosing.dart` is built from lesson items. `mayBeNew` in `plan_builder.dart` lets a non-foundation item through only if it is in that scope. So a merged-out id the learner has not answered would never be taught as New and never ticked in a lesson. It stays in the item catalog and in the Words count. A learner who already answered it keeps it in Learning.

The plan rules the merge (D18) and says nothing about the dropped id. The audit raised an ask with two forks:
- Accept as built: the dropped id retires, and the first id carries both meanings.
- Keep it counted: record the dropped id on the kept `LessonItem`, so `newItemScope`, the lesson pill and the Learning ticks cover both ids.

No ruling is recorded. Whether the real course lists a word twice inside one lesson is not checkable here, because course material stays out of the repo. Test the real course through the operator runner before ruling.

Grounding: the landed tip 130eb83 was not readable. Rung 1 failed, because the cwd HEAD was `exp/extraction-lab`. Rung 2 failed, because the `_refinery22` entry matched the tip but its worktree was reaped. This comes from audit rationale at pin 7714b82. Verify still present before acting: Grep `_sameKanaRule` in `lib/quiet_room/lessons/lesson_builder.dart`.
