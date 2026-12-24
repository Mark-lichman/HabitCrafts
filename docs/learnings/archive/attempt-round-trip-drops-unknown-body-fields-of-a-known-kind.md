---
name: attempt-round-trip-drops-unknown-body-fields-of-a-known-kind
description: Resolved in phase 0, Attempt.extra now keeps a known kind's unknown body fields through store, sync and export
metadata:
  type: project
  keywords: [Attempt.fromJson, Attempt.extra, knownFields, unknown body field, export drops field, forward compatibility, append-only log, later attempt fields, issue 261]
  provenance: code-verified
  slug: attempt-round-trip-drops-unknown-body-fields-of-a-known-kind
  phase: 0
  tags: [sync, export, resolved]
  created: 2026-11-30
---

Before the fix round, `Attempt.fromJson` in `lib/components/pages/quiet_room_mastery/attempt.dart` read only the fields it knew.
A later build's new field on a known kind was lost in the local store and in an export from an older device.
The server copy stayed intact, because the rules refuse an overwrite of an existing event.

The phase landed the fix as carried defect #261.
`fromJson` now keeps every field outside `knownFields` in `Attempt.extra`, and `toJson` spreads it back before the event id and device id.
Tests named "a known attempt keeps a body field it does not know through the store, sync and export (#261)" cover the round trip.

Superseded: an earlier version of this lesson called the loss a Phase 1 hazard to plan around. It is closed.
Residual hazards of the new `extra` map are in [[attempt-extra-map-compares-by-key-order-and-can-shadow-the-export-line-type]].

Grounding: read at the refinery worktree rung, HEAD equal to the landed tip `65daea5f367da1682ecd3d5c874b821967413eb6`.
Verify still present before acting: Grep `extra` in `lib/components/pages/quiet_room_mastery/attempt.dart`.

> archived 2026-12-23: resolved — moved to archive
