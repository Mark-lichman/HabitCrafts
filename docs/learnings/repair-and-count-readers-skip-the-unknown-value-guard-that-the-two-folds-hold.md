---
name: repair-and-count-readers-skip-the-unknown-value-guard-that-the-two-folds-hold
description: A guard in the two folds must reach every reader of grade, source and template
metadata:
  type: project
  keywords: [hasUnknownValue, unknown grade, unknown source, unknown template, repairIds, masteryAfter, srsAfter, never throw, forward compatibility, every reader, sync-safe release]
  provenance: code-verified
  slug: repair-and-count-readers-skip-the-unknown-value-guard-that-the-two-folds-hold
  phase: 0
  tags: [mastery, sync-safe, replay]
  created: 2026-11-30
---

Plan learning-mastery-build phase 0 task 1 added `Attempt.hasUnknownValue`.
Two folds check it and return the state unchanged: `masteryAfter` in `lib/components/pages/quiet_room_mastery/mastery_rule.dart` and the SRS fold in `lib/components/pages/quiet_room_mastery/jp_store.dart`.

The first cut left other readers of `grade`, `source` or `template` without the guard.
A later build's wrong answer with an unknown template would then put the item in tomorrow's repair on an older phone.
The audit found them and a fix round added the skip, each with a test.

Readers that now skip an attempt with an unknown value:
- the `repairIds` set in `lib/components/pages/quiet_room_mastery/plan_builder.dart`
- the `tries` and `clear` counters in `itemDetailOf` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`
- `lessonAddedDays` in `lib/quiet_room/lessons/daily_choosing.dart`, a later reader

The Say-it loop in `lesson_page_widget.dart` also had the skip, but that screen was deleted (#602).

Rule: when a guard makes the folds ignore an attempt, grep every other reader of `Attempt.grade`, `Attempt.source` and `Attempt.template`.
Add the same `hasUnknownValue` skip to each one. A guard in the fold alone is not a guard on the attempt.
Each new reader needs the same skip.

Verify still present before acting: Grep `hasUnknownValue` in `lib/`.

Related: [[event-time-compares-must-use-event-milliseconds-in-every-reader]] is the same "every reader" shape for event time.
