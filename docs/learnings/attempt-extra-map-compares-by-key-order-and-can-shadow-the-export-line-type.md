---
name: attempt-extra-map-compares-by-key-order-and-can-shadow-the-export-line-type
description: Two small hazards in Attempt.extra were left unfixed at land, key-order equality and a type field
metadata:
  type: project
  keywords: [Attempt.extra, Attempt equality, jsonEncode key order, sameContent, _canonical, encodeStudyExport, type field, export line type, hashCode, fixed length equality list]
  provenance: code-verified
  slug: attempt-extra-map-compares-by-key-order-and-can-shadow-the-export-line-type
  phase: 0
  tags: [sync, export, equality, residual]
  created: 2026-12-01
---

Both hazards are Nit level. The phase landed with them. No production code compares `Attempt` objects today.

1. Key order. `Attempt._fields` in `lib/components/pages/quiet_room_mastery/attempt.dart` compares `extra` as `jsonEncode(extra)`.
`jsonEncode` follows map key order. The same body fields in another order compare unequal and hash apart.
`JpEvent.sameContent` in `lib/components/pages/quiet_room_mastery/jp_event.dart` avoids this with a sorted-key `_canonical`.
If a Phase 1 reader compares attempts that came from two remotes, sort the keys at every level first.

2. Export line type. `encodeStudyExport` in `lib/components/pages/quiet_room_mastery/study_export.dart` writes `{'type': 'attempt', ...a.toJson()}`.
`toJson` spreads `extra`, so a later body field named `type` would overwrite the line type.
Import then reads an unknown line type with no body and skips it. Nothing throws, and the attempt is lost from the export.
Speculative: the build that adds such a field also owns the export format.

Pattern from the same task, now fixed: a list built with `if (extra.isNotEmpty) ...` gives lists of 24 or 25 items.
An index loop in `operator ==` then throws `RangeError` or answers asymmetrically. The fix is a fixed-length slot, `extra.isEmpty ? null : ...`.
The first regression test passed for the wrong reason. Its helper `att` minted a fresh `sessionId` per call, so the two attempts already differed before `extra` was read.
Audit finding resolved in a fix round before land, recorded as pattern, not live instance.
Rule: an equality test must build both sides from one base and change only the field under test, and assert both `a != b` and `b != a`.

Grounding: read at the refinery worktree rung, HEAD equal to the landed tip `65daea5f367da1682ecd3d5c874b821967413eb6`.
Verify still present before acting: Grep `jsonEncode(extra)` in `lib/components/pages/quiet_room_mastery/attempt.dart` and `'type': 'attempt'` in `lib/components/pages/quiet_room_mastery/study_export.dart`.

Related: [[attempt-round-trip-drops-unknown-body-fields-of-a-known-kind]].
