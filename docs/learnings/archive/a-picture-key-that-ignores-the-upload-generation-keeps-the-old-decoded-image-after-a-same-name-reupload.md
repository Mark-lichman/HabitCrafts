---
name: a-picture-key-that-ignores-the-upload-generation-keeps-the-old-decoded-image-after-a-same-name-reupload
description: Flutter ImageCache keys on provider equality, so a re-uploaded file of the same name shows the old image
metadata:
  type: project
  keywords: [CoursePicture, ImageCache, obtainKey, image provider equality, generation, same file name, live course reload, stale image, AccountCourseSource]
  provenance: agent-unverified
  slug: a-picture-key-that-ignores-the-upload-generation-keeps-the-old-decoded-image-after-a-same-name-reupload
  phase: 1
  tags: [cache, course-material, live-sync, pattern]
  created: 2026-12-10
---

Before phase 1 the course changed only between runs, so `CoursePicture` could be equal by source, file and owner. Live reload made a changed picture possible inside one run.
Flutter's `ImageCache` keys on the provider through `obtainKey`. A picture decoded before an upload stays cached under the same key. A screen that reloads its bytes still builds a provider that equals the cached one, so the old image keeps showing until eviction or restart.
The audit found no eviction on a course change. The fix it asked for adds an integer generation to `AccountCourseSource`, bumps it where the sync is dropped, and passes it into `CoursePicture` so it takes part in `==` and `hashCode`. The later audit text describes the key as "same owner and generation", so the fix very likely landed. This note records the pattern, not a live instance.

Rules:
- When content at a stable path can change while the app runs, put a version in the provider's equality.
- Test it: two pictures of one file must differ across an upload.
- Screens that do not listen to `LessonCatalog.changes` build a new provider on the next open. That provider must carry the new generation to miss the cache.

Related: [[a-shown-picture-and-the-background-prefetch-share-one-part-file-for-the-same-path]].

Grounding: audit finding resolved in a fix round before land, recorded as pattern, not live instance. Landed-tip reads failed. Rung 1: working directory HEAD was `exp/extraction-lab` at d7d4e3b, not the landed tip 284fedb. Rung 2: the `_refinery20` worktree path was reaped. Source is the pinned `auditSha` verdicts. Verify before acting: Grep `class CoursePicture` in `lib/quiet_room/course_source.dart`.

> archived 2026-12-23: resolved — moved to archive
