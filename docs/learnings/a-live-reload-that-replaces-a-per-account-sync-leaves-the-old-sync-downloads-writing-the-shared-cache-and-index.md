---
name: a-live-reload-that-replaces-a-per-account-sync-leaves-the-old-sync-downloads-writing-the-shared-cache-and-index
description: A new course upload drops the old sync object, but its in-flight downloads still write the shared cache
metadata:
  type: project
  keywords: [superseded, _Synced, _arrived, prefetchPictures, in-flight download, .index.json, .part file, live course reload, stale write, per-instance inFlight]
  provenance: agent-unverified
  slug: a-live-reload-that-replaces-a-per-account-sync-leaves-the-old-sync-downloads-writing-the-shared-cache-and-index
  phase: 1
  tags: [race, course-material, cache, pattern]
  created: 2026-12-10
---

Phase 1 of the starter-tree plan made the course reload live. When a new manifest arrives, `AccountCourseSource._arrived` in `lib/quiet_room/course_source.dart` drops the old `_Synced` and the next load builds a new one over the same cache folder.
Each `_Synced` owns its own `_inFlight` map, `have` map and index write chain. Two syncs can therefore run for one account, which the earlier one-sync-per-account design never allowed.
The old sync's prefetch workers and up to four downloads already in flight keep going. They write `img/<file>` through one `.part` path per file and rewrite `.index.json` from the old `have` map.
Two outcomes follow. Two writers meet on one `.part` file. Or an old, slower download lands last and leaves old picture bytes under the new hash.
The first fix added a `superseded` flag that stops only the next loop turn of the prefetch. Audit round 3 asked for a second check in `_download` after `remote.download` and before `cache.write`. The task then merged.
One window stays open and was noted, not fixed. A write that has already begun when the flag flips still finishes, and the next line saves the old `have` map. The worst result is one extra download.

Rules:
- When a live event replaces a stateful helper that shares a disk cache, give the old helper a `superseded` flag.
- Check the flag after every await that precedes a shared write, not only at the loop head.
- A per-instance in-flight map does not guard a path two instances can fetch. See [[a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path]], which describes the single-sync case.
- Test it with a gated remote: start the prefetch, upload a second manifest, load the new sync, then open the gate and assert the cache and index hold only the new bytes.

Grounding: audit finding resolved in a fix round before land, recorded as pattern, not live instance. Landed-tip reads failed. Rung 1: the working directory HEAD was `exp/extraction-lab` at d7d4e3b, not the landed tip 284fedb. Rung 2: the `_refinery20` worktree entry names a path that no longer exists. Rung 3 is a dead end. Facts come from pinned `auditSha` verdicts (gate-audit fallback). Verify before acting: Grep `superseded` in `lib/quiet_room/course_source.dart`.
