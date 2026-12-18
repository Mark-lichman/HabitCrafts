---
name: a-goal-save-replaces-the-whole-document-so-an-older-build-drops-fields-a-later-build-adds
description: Goal store saves replace the document, so only enum values round-trip and unknown keys are lost
metadata:
  promoted: dev/2026-12-09-starter-tree@phase-2
  type: project
  keywords: [goal store, GoalStore, saveBigGoal, saveSmallGoal, set merge, SetOptions merge, unknown field, forward compatibility, round trip, jp_goals, older build, field rename, practiceDaysPerWeek, lessonsPerWeek, migrate_practice_days]
  provenance: code-verified
  slug: a-goal-save-replaces-the-whole-document-so-an-older-build-drops-fields-a-later-build-adds
  phase: 4
  tags: [goals, sync, forward-compat, open-decision]
  created: 2026-12-05
---

`lib/quiet_room/goals/goal_store.dart` saves big goals, small goals and assessments with `.set({...goal.toMap(), 'kind': ...})` and no merge. The whole `users/{uid}/jp_goals` document is replaced.
`BigGoal.fromMap`, `SmallGoal.fromMap` and `SelfAssessment.fromMap` read only named keys. So the guardrail "keep unknown values unchanged" holds only for enum-valued fields: status, judge, measure kind, core skill (kept in `unknownRoots`), answers, help and English level.
A key that a later build adds to a goal is erased when an older phone edits and saves that goal. The audit raised this as an open decision. No ruling is in the Phase 4 record.

Options:
- Keep full replace and say so in the store header. A merge write cannot clear a removed optional field such as `ifThen` or `doneDay`.
- Carry an extra map of unknown keys in the model and write it back in `toMap`.

The first store header claimed "an unknown status or other value inside a goal is written back unchanged". That was wider than the code, and the fix narrowed it to the enum fields. Another round still found the header wording for core skill differed from the model header ("reads as unknown" versus "set aside"). Check header claims against `toMap` and `fromMap`, not against intent.
Compare [[attempt-round-trip-drops-unknown-body-fields-of-a-known-kind]], the same trap in the event log.

Phase 2 added two such keys to `BigGoal` in `lib/quiet_room/goals/goal_model.dart`: `lessonsPerWeek` and `sizeEstimate`. An older build that pauses or drops a paced goal writes it back without them, and a newer build then reads a goal with no pace and shows no Pace line. The Task 6 audit called this a Nit: the guardrail says only that an older build still reads the document. The decision above is still open for unknown keys in general.
Ruled by the operator (Mark, 2026-12-10): an older build that saves a paced goal and drops the pace fields is accepted as is.

Verify still present before acting: Grep `.set(` in `lib/quiet_room/goals/goal_store.dart` and confirm no `SetOptions` @ phase 4. Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2).

Lessons-and-learning-tree phase 4 recurrence (landed tip `e2ca5a0`, read at its source tree `045e9b0`, rung 2): Task 14 renamed the stored pace field `lessonsPerWeek` to `practiceDaysPerWeek`. `BigGoal.fromMap` reads no fallback from the old key. `BigGoal.toMap` never writes `lessonsPerWeek`. The operator ruled on 2026-12-18 to migrate only the operator account, with the one-off `tool/migrate_practice_days.mjs`.
- The full-replace save makes the rename order-sensitive in both directions. An older build that saves a goal drops the new key. A new build that saves a goal before the script runs drops the old key, so the script then finds nothing to copy.
- The rename audit caught the second direction on round 3, after the first round only warned about the older build. The doc paragraph "The goal pace field" in `docs/japanese-lessons.md` now says: take the new build, run the script, then save any goal.
- Lesson: when a plan renames a stored field with no read fallback, write the operator procedure for both orders of build and script. Verify still present before acting: Grep `practiceDaysPerWeek` in `lib/quiet_room/goals/goal_model.dart`.
