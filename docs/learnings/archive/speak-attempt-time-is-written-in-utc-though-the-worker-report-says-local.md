---
name: speak-attempt-time-is-written-in-utc-though-the-worker-report-says-local
description: The say-it score time is already UTC, so the parked ask is half answered
metadata:
  type: project
  keywords: [SpeakAttempt.toJson, UTC offset, identityKey, fromEvents, worker report stale, Ignore for now, parked ask, rung conflict, speak_score, time zone order]
  provenance: code-verified
  slug: speak-attempt-time-is-written-in-utc-though-the-worker-report-says-local
  phase: 2
  tags: [jp-sync, open-ask, evidence-conflict, task-13]
  created: 2026-11-19
---

The say-it score time is written in UTC. `SpeakAttempt.toJson` in `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart` writes `'at': at.toUtc().toIso8601String()`.
The `identityKey` getter also reads the time in UTC, and `fromJson` reads both forms, so old offset-less bodies still match.
The test `toJson writes the attempt time in UTC` in `test/speak_lesson_events_test.dart` pins it.
The Task 13 worker report said local time with no offset. The pinned code outranks the report.

Old phones still hold the offset-less form. The `addOldSpeakScore` helper in `test/jp_store_test.dart` overrides `'at'` with `a.at.toIso8601String()` to keep writing it.

Revert note: if the operator rules for the old local form, revert `toJson`, that test and the mixed-form `fromEvents` test. `identityKey` can stay.

Verify still present before acting: `SpeakAttempt.toJson` and `SpeakAttempt.identityKey` in `quiet_room_speak_widget.dart`.

> archived 2026-12-26: resolved — moved to archive
