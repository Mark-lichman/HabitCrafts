---
name: repair-and-count-readers-skip-the-unknown-value-guard-that-the-two-folds-hold
description: A guard added to the two folds must also reach every other reader of grade, source and template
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

The first cut left three other readers of `grade`, `source` or `template` without the guard.
A later build's wrong answer with an unknown template would then put the item in tomorrow's repair on an older phone.
The audit found them, the worker fixed them in a fix round, and the phase landed with the fix.

At the landed tip each reader now skips an attempt with an unknown value:
- the `repairIds` set in `lib/components/pages/quiet_room_mastery/plan_builder.dart`
- the `tries` and `clear` counters in `itemDetailOf` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`
- the Say-it `tries` and `clear` loop in `lib/components/pages/quiet_room_mastery/lesson_page_widget.dart`

Each fix has a test.
Superseded: an earlier version of this lesson said the held phase did not land the fix. That was true only before the fix round.

Rule: when a guard makes the folds ignore an attempt, grep every other reader of `Attempt.grade`, `Attempt.source` and `Attempt.template`.
Add the same `hasUnknownValue` skip to each one. A guard in the fold alone is not a guard on the attempt.
Phase 1 adds new readers (daily lesson, check scheduler, goal tree). Each new reader needs the same skip.

Grounding: read at the refinery worktree rung, HEAD equal to the landed tip `65daea5f367da1682ecd3d5c874b821967413eb6`.
Verify still present before acting: Grep `hasUnknownValue` in `lib/components/pages/quiet_room_mastery/`.

Related: [[event-time-compares-must-use-event-milliseconds-in-every-reader]] is the same "every reader" shape for event time.
