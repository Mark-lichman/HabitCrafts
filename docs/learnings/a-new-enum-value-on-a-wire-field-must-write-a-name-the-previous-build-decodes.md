---
name: a-new-enum-value-on-a-wire-field-must-write-a-name-the-previous-build-decodes
description: A plan written with a new skip reason fails to decode on the Phase 0 build that syncs it
metadata:
  type: project
  keywords: [NewSkip, capReached, legacyName, PlanSection, values.byName, DayPlan.fromJson, Phase 0 build, wire compatibility, enum rename, sync decode, older build]
  provenance: code-verified
  slug: a-new-enum-value-on-a-wire-field-must-write-a-name-the-previous-build-decodes
  phase: 1
  tags: [sync, wire, enum, compat]
  created: 2026-12-02
---

Phase 1 task seed-16 made the new plan builder write a day plan the Phase 0 build can still decode, because sync hands the plan to both builds.
The slice named the section names and five placeholder fields. It did not name `newSkip`.
Phase 0 reads `newSkip` with `NewSkip.values.byName`, which throws on a name it does not know. `NewSkip.capReached` is new, so a cap-reached plan would have failed to decode.
The worker added `NewSkip.legacyName`: `capReached` writes as `targetSpent`, the other reason New paused for the day. The auditors accepted it as inside the operator ruling "write a plan the Phase 0 build can read".

Rule: for each enum value written to a synced field, check how the previous build decodes it. If it uses `byName`, write a name that build holds, and keep the new name in a separate field (here `newSkipReason`).
A test must decode every value the new build writes with a copy of the old decoder. The test `test/day_plan_phase0_wire_test.dart` does this. It did not assert the `capReached` to `targetSpent` mapping directly at audit, and the finding was absorb.
Related: [[repair-and-count-readers-skip-the-unknown-value-guard-that-the-two-folds-hold]] covers the reader side of unknown values.

Grounding: read in the p1-seed-16 task worktree (`legacyName` in `lib/components/pages/quiet_room_mastery/plan_builder.dart`), not the integration tip, because seed-16 was unmerged. Verify still present before acting.
