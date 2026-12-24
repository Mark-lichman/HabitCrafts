---
name: a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path
description: Two fetches of one picture path write the same part file, so a rename can fail and leave a blank picture
metadata:
  type: project
  keywords: [prefetchPictures, pictureBytes, DirectoryCourseCache.write, .part file, rename race, in-flight fetch, course picture, blank picture, _Synced.fetch, concurrent write]
  provenance: code-verified
  slug: a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path
  phase: 5
  tags: [race, course-material, open-defect, cache]
  created: 2026-12-05
---

At the Phase 5 landed content, `AccountCourseSource.pictureBytes` calls `synced.fetch(path, want)` for a picture the cache lacks. `prefetchPictures` runs four workers that call the same `fetch` for every picture the manifest names.
If a card shows a picture while a worker fetches the same `img/<file>`, both reach `DirectoryCourseCache.write` in `lib/quiet_room/course_cache_io.dart`.
That method writes `<file>.part` and then renames it. Two writers share one `.part` path. The second rename can fail because the first already moved the file, or one writer can cut the other's bytes.
`fetch` then throws. If no cached copy exists, `pictureBytes` rethrows and the picture stays blank until the card builds again. Cost: one extra download and a blank frame.

Raised as Minor by the correctness seat and kept as absorb. No fix commit landed it. The `lib/quiet_room/course_source.dart` `fetch` has no in-flight map.

Suggested fix: keep a `Map<String, Future<Uint8List>>` of fetches in flight by path inside `_Synced`. `fetch` returns the existing future and removes the entry on completion. Test with one slow remote and two parallel calls for the same path.

Rule: a write-then-rename cache is safe for a cut-short write, not for two writers on one name. Add a per-path guard when two callers can fetch the same key.

Related: [[course-manifest-keys-reach-the-device-cache-path-with-no-name-check]].

Grounding: Read at the `_refinery` worktree of this run (HEAD 3bf9852, the phase integration tip carried unchanged by landed merge 7c84b60; rung 2 by branch). Verify still present before acting: Grep `prefetchPictures` in `lib/quiet_room/course_source.dart`.

> archived 2026-12-23: resolved — moved to archive
