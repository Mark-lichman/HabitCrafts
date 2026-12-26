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

When a new manifest arrives, `AccountCourseSource._arrived` in `lib/quiet_room/course_source.dart` drops the old `_Synced`, and the next load builds a new one over the same cache folder. Each `_Synced` owns its own `_inFlight` map, `have` map and index write chain, so two syncs can run for one account. The old sync's prefetch and in-flight downloads keep writing `img/<file>` through one `.part` path and rewrite `.index.json` from the old `have` map. Two writers can meet on one `.part` file, or an old, slower download can land last with old bytes under the new hash.

Landed: `_arrived` sets `superseded` on the dropped sync. The prefetch loop checks it at its head, and `_download` checks it again after `remote.download` and before `cache.write`.

Open window, noted and not fixed: a write that has already begun when the flag flips still finishes, and the next line saves the old `have` map. The worst result is one extra download.

Rules:
- When a live event replaces a stateful helper that shares a disk cache, give the old helper a `superseded` flag.
- Check the flag after every await that precedes a shared write, not only at the loop head.
- A per-instance in-flight map does not guard a path two instances can fetch. See [[a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path]], which describes the single-sync case.
- Test it with a gated remote: start the prefetch, upload a second manifest, load the new sync, then open the gate and assert the cache and index hold only the new bytes.

Verify before acting: Grep `superseded` in `lib/quiet_room/course_source.dart`.
