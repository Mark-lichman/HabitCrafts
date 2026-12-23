---
name: a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup
description: "A store replay with a lookup that lacks an item keeps no mastery for it, so a fix at the call sites alone is undone by the next sync."
metadata:
  type: project
  keywords: [replayLookup, replayLog, rebuild, mastery erased, own-sheet items, catalogLookup, JpSyncHost, upgradeMasteryRule, mergeImport, importLog, lookupWithOwnSheets, sync replay]
  provenance: agent-unverified
  slug: a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup
  phase: 3
  tags: [pattern, flutter, jp-sync, sheet-upload-and-extraction, resolved]
  created: 2026-12-20
---

Phase 3 task seed-2 made an answer on an uploaded lesson fold into mastery and fill the lesson pill. It merged the own-sheet items into the lookup of the session page, Your tree and the four launch sites.
Three seats found the same Major gap in round 1. The store replay still read the course catalog alone.

The chain:
1. A signed-in learner syncs about 3 seconds after each answer. An uploader must be signed in.
2. `JpSync._run` sets `kSyncReplayPendingMetaKey` when it pushes an attempt, then calls `store.rebuild(lookup, scheduler)`.
3. The host default lookup was `catalogLookup`, which is the course catalog's `byId`.
4. `replayLog` keeps no mastery for an id its lookup does not know. `replaceDerived` then rewrites the whole mastery table.
5. So the item's mastery row and pill vanished on the first sync after the answer.

The new tests used `JpStoreMemory` with no rebuild, so no test could see it.

Fix, absorbed before land: one `replayLookup()` helper in `lib/quiet_room/lessons/lesson_builder.dart`. It returns the course lookup plus the own ready-sheet items. A `CourseNoMaterial` course counts as an empty lookup. Any other read failure throws, so a failed read skips the replay and never wipes mastery.
It became the default of `JpSyncHost`, of `upgradeMasteryRule` and of the study record page rebuild and import.

Rule: when a task adds a new item source to a lookup, grep every caller of `replayLog` (`rebuild`, `rebuildForMasteryRule`, `importLog`, `mergeImport`) and give each the same lookup. A test must run a real `store.rebuild` with the helper's lookup and assert the mastery row survives. Add the contrast case: the course-only lookup drops it.
Keep `catalogLookup` for `AttemptRecorder`, so a drill write does not read the ready sheets.

Phase 4 update (task seed-1): the narrow catch in `courseItemLookup` got two guards. One test throws a `StateError` from the course source and expects it to propagate. One throws `CourseUnavailable('offline')`, which is not `CourseNoMaterial`, and expects it to propagate too. The first test alone passes if the catch widens to `on CourseUnavailable`, because `CourseNoMaterial` extends `CourseUnavailable`. Pattern: when a catch names one subclass, test a sibling and a parent that must not match. Seen in `test/own_sheet_items_test.dart` (`_BrokenSource`, `_UnavailableSource`) at the phase 4 tip.

Follow-up docs, absorbed in the phase 3 sweep: the `JpSync` lookup field comment, the `ItemLookup` typedef doc and the `rebuildForMasteryRule` doc each named the course catalog alone.
The throw has a cost, see [[a-replay-lookup-that-reads-the-network-holds-the-whole-sync-when-the-read-fails]].

Grounding: audit finding resolved in a fix round before land, recorded as pattern, not live instance. No rung reached the landed tip: the cwd HEAD was branch exp/extraction-lab, the run worktrees were already reaped, and the landed branch had a ref with no worktree. The claims rest on pinned audit rationale. Verify still present before acting: Grep `replayLookup` in `lib/quiet_room/lessons/lesson_builder.dart` and `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`.

> archived 2026-12-23: resolved — moved to archive
