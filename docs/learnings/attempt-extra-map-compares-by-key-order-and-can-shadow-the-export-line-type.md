---
name: attempt-extra-map-compares-by-key-order-and-can-shadow-the-export-line-type
description: Attempt.extra still compares by key order, and its export type clash was fixed in Phase 1
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-0
  type: project
  keywords: [Attempt.extra, Attempt equality, jsonEncode key order, sameContent, _canonical, encodeStudyExport, type field, export line type, hashCode, fixed length equality list]
  provenance: code-verified
  slug: attempt-extra-map-compares-by-key-order-and-can-shadow-the-export-line-type
  phase: 0
  tags: [sync, export, equality, residual]
  created: 2026-12-01
---

Both hazards are Nit level. Phase 0 landed with them. No production code compares `Attempt` objects today.
Status: the key order hazard is still open. Phase 1 (seed-1) fixed the export line type hazard.

1. Key order. `Attempt._fields` in `lib/components/pages/quiet_room_mastery/attempt.dart` compares `extra` as `jsonEncode(extra)`.
`jsonEncode` follows map key order. The same body fields in another order compare unequal and hash apart.
`JpEvent.sameContent` in `lib/components/pages/quiet_room_mastery/jp_event.dart` avoids this with a sorted-key `_canonical`.
If a Phase 1 reader compares attempts that came from two remotes, sort the keys at every level first.

2. Export line type. Fixed in Phase 1 (seed-1), recorded as pattern, not live instance.
At the Phase 0 land, `encodeStudyExport` in `lib/components/pages/quiet_room_mastery/study_export.dart` wrote the line type first and then spread `a.toJson()`.
`toJson` spreads `extra`, so a later body field named `type` overwrote the line type.
Import then read an unknown line type with no body and skipped it. Nothing threw, and the attempt was lost from the export.
The fix: `encodeStudyExport` sets the line type last, with `..['type'] = 'attempt'` on the attempt line and `..['type'] = 'seed'` on the seed line.
The key keeps its first place in the line, so old exports keep their bytes.
The export does not write a body field named `type`. The store and sync still keep it.
Rule: when a map spreads a body it does not own, set the keys the format owns after the spread.

Pattern from the same task, now fixed: a list built with `if (extra.isNotEmpty) ...` gives lists of 24 or 25 items.
An index loop in `operator ==` then throws `RangeError` or answers asymmetrically. The fix is a fixed-length slot, `extra.isEmpty ? null : ...`.
The first regression test passed for the wrong reason. Its helper `att` minted a fresh `sessionId` per call, so the two attempts already differed before `extra` was read.
Audit finding resolved in a fix round before land, recorded as pattern, not live instance.
Rule: an equality test must build both sides from one base and change only the field under test, and assert both `a != b` and `b != a`.

Grounding: read at the refinery worktree rung, HEAD equal to the landed tip `65daea5f367da1682ecd3d5c874b821967413eb6`.
Item 2 was read again at the Phase 1 integrated tip `d6c15bb2b68d0c675096d830d493d2bfc3a0c456` (refinery worktree rung, HEAD equal to that tip).
Verify before acting: Grep `jsonEncode(extra)` in `lib/components/pages/quiet_room_mastery/attempt.dart` and `..['type'] = 'attempt'` in `lib/components/pages/quiet_room_mastery/study_export.dart`.
A hit on the first grep means the key order hazard is still open. A hit on the second grep means the export line type fix is still in place.
Correction at Phase 1 seed-14: `test/study_export_test.dart` runs only the second grep, on `study_export.dart`. A moved export literal fails the suite.
The first grep is not pinned, because a later fix may remove the key order hazard. A moved `jsonEncode(extra)` literal in `attempt.dart` does not fail any test.
An earlier version of this line said the test runs both greps. That was wrong after seed-14.

Related: [[attempt-round-trip-drops-unknown-body-fields-of-a-known-kind]].
