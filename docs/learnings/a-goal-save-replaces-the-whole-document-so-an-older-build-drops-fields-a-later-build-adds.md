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

`lib/quiet_room/goals/goal_store.dart` saves big goals, small goals and assessments with `.set(...)` and no `SetOptions` merge, so the whole `users/{uid}/jp_goals` document is replaced. `BigGoal.fromMap`, `SmallGoal.fromMap` and `SelfAssessment.fromMap` read only named keys. Only enum-valued fields keep an unknown value: status, judge, measure kind, core skill (kept in `unknownRoots`), answers, help and English level. A key that a later build adds is erased when an older build edits and saves that goal.

Options, still open for unknown keys in general:
- Keep full replace and say so in the store header. A merge write cannot clear a removed optional field such as `ifThen` or `doneDay`.
- Carry a map of unknown keys in the model and write it back in `toMap`.

The operator ruled on 2026-12-10 that an older build dropping a goal's pace fields is accepted.

Rules:
- Check store header claims against `toMap` and `fromMap`, not against intent.
- A full-replace save makes a field rename order-sensitive in both directions. An older build drops the new key. A new build that saves before the migration script runs drops the old key, so the script finds nothing to copy. When a plan renames a stored field with no read fallback, write the operator procedure for both orders of build and script.

Landed instance: `BigGoal` in `lib/quiet_room/goals/goal_model.dart` renamed `lessonsPerWeek` to `practiceDaysPerWeek`, read with no fallback, and `tool/migrate_practice_days.mjs` copies the old key. The paragraph "The goal pace field" in `docs/japanese-lessons.md` says: take the new build, run the script, then save any goal.

Compare [[attempt-round-trip-drops-unknown-body-fields-of-a-known-kind]], the same trap in the event log.

Verify before acting: Grep `.set(` and `SetOptions` in `lib/quiet_room/goals/goal_store.dart`.
