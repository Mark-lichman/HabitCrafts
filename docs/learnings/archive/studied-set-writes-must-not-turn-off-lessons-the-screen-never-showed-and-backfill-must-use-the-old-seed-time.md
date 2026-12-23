---
name: studied-set-writes-must-not-turn-off-lessons-the-screen-never-showed-and-backfill-must-use-the-old-seed-time
description: Studied events resolve by last write wins, so a seed or backfill can undo another device
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-1
  type: project
  keywords: [recordStudiedSet, seedFromLessons, backfillStudied, kStudiedFlag, kSeedFlag, studied lessons, last write wins, resolveStudied, defaultSeedLessons, off event, account switch, _empty, JpSyncHost, backfill before pull, kSyncFirstPullPendingMetaKey, write order race]
  provenance: code-verified
  slug: studied-set-writes-must-not-turn-off-lessons-the-screen-never-showed-and-backfill-must-use-the-old-seed-time
  phase: 1
  tags: [sync, studied, last-write-wins, resolved]
  created: 2026-12-01
---

Studied lessons are side events in `lib/components/pages/quiet_room_mastery/studied.dart`. `resolveStudied` keeps the latest event per lesson, so a stale write can override a real change on another device.
Phase 1 task 5 landed with gaps. Task seed-7 and its late-fix rounds closed them. All of it is merged at the Phase 1 landed tip `822e214`.

Landed state, read at the tip:
1. Off events for unseen lessons. `seed.dart` adds the held lessons the screen never showed back into the target set. Fixed.
2. Backfill stamp. `backfillStudied` writes its events at the old seed time. `nowUtc` only goes into the `kStudiedFlag` value. Fixed.
3. Account switch. `JpSyncHost._empty` in `jp_sync_host_service.dart` marks the first pull pending (`kSyncFirstPullPendingMetaKey` = `1`), then writes `''` to `kStudiedFlag`. `backfillStudied` returns false while the marker is `1`, so each launch retries. After the pull, the next launch writes the flag even with nothing to rebuild. A never-switched store has a null flag and no marker, so it backfills once on its first launch. Operator ruling, 2026-12-02.
4. Backfill reads seed rows and `allSrs()`. A lesson the learner skipped but with some known items is marked studied too. Operator ruling, Phase 1 Checkpoint, 2026-12-01.
5. Write order race in `_empty`. Fixed in a late-fix round: the pending marker is written before the flag is cleared. The doc comment on `_empty` says why.
6. Stamp after a switch. `_empty` keeps `kSeedFlag`, which holds the previous account's seed time. A cleared (empty) studied flag now flips the stamp order: earliest seed row, then the flag time, then `nowUtc`. A never-switched store keeps flag time first. A test in `test/studied_backfill_switch_test.dart` pins it.

Residual, still true at the tip:
- A web switch never reaches the backfill, because `JpStoreMemory.clearRecord` drops the seed flag and the pending marker.
- A backfill that read both keys before `_empty` began could still write `kStudiedFlag` after `_empty` clears it. The late-fix pass named it and left it, because the fix needs the store write chain or a re-check in `studied.dart`. I did not re-verify this at the tip.

Phase 3 hypothesis (agent-unverified, not traced): Task 13 added the first UI writer of studied events, the Sheets toggle (`changeStudied` then `setStudied`). `backfillStudied` rebuilds only when the store holds no studied event (`studied.dart` line 163).
If a learner toggles one sheet after an account switch but before that account's first pull lands, and the server holds no studied events, the later backfill sees one event and skips the rebuild. His seeded and SRS lessons then read as not studied.
The audit did not trace whether the Sheets screen is reachable while the pull is pending, or whether a legacy account's pull brings studied events. The operator question is open: should the backfill ignore studied events this device wrote after the switch?

Plan mismatch worth keeping: late-fix slices for seed-7 asked for an early return when seeds and SRS keys are both empty. The later operator ruling replaced that rule with the first-pull marker. Auditors rightly refused the slice literal, because it would let later SRS states trigger the backfill. When a slice literal and a dated operator ruling disagree, the later ruling rules.

Rule: a backfill that replays an old fact under last write wins must carry the old fact's time. A write that diffs against a held set may only turn off what its screen showed.
A once-only flag must be set only after the work had something to do or the data it waits for had landed. When one writer clears a flag and a second sets its guard marker, write the guard first, because an unordered reader can run between them.

Grounding: read on the `_refinery` worktree of this run, whose HEAD equals the landed tip `822e214` (rung 2). Verify still present before acting: Grep `kSyncFirstPullPendingMetaKey` in `jp_sync_host_service.dart` and `studied.dart`.

> archived 2026-12-23: resolved — moved to archive
