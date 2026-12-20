---
name: a-replay-lookup-that-reads-the-network-holds-the-whole-sync-when-the-read-fails
description: "The host loads replayLookup before JpSync runs, so one unreadable ready sheet holds every push and pull, and the operator has not ruled."
metadata:
  type: project
  keywords: [replayLookup, readySheetLeanStrict, JpSyncHost, _loadLookup, sync hold, kSheetReadTimeout, jp_materials, lazy lookup, open ask, unreadable lean file, signOutAnyway]
  provenance: agent-unverified
  slug: a-replay-lookup-that-reads-the-network-holds-the-whole-sync-when-the-read-fails
  phase: 3
  tags: [open-ask, trade-off, flutter, jp-sync, sheet-upload-and-extraction]
  created: 2026-12-20
---

To keep a replay from wiping mastery, the replay lookup throws when a ready-sheet read fails. See [[a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup]].
`JpSyncHost._run` awaits that lookup before it builds `JpSync`, so the throw stops more than the replay.

As built at the landed phase:
- A timed-out `jp_materials` query, or one unreadable lean file, stops every push and pull of the study record, course items included.
- The same lookup feeds `_restoreKept`, `_empty` and the sign-out last sync.
- Each sync now pays one `jp_materials` query plus one lean read per ready sheet, each bounded at 10 s (`kSheetReadTimeout`). The old default read a memoized catalog and cost no network.
- `JpSync` reads the lookup only inside the replay, when the replay flag is set, so most syncs pay the read for nothing.
- On web, a failed last sync that leaves answers unpushed reaches `signOutAnyway`, and the web wipe drops those answers.
- Tests assert that a failed read leaves `rig.remote.events` empty, so the hold is pinned.

No trust boundary breaks. The risk is availability and durability of the learner's own record.

Open ask, not ruled at land. Hold the whole sync until every ready sheet reads (as built), or hold only the replay. The second fork needs a lazy lookup seam in `JpSync`: push and pull go on, the replay flag stays set, and a failed read still never wipes mastery.
Before an operator rules, do not turn the upload flag on for accounts with a flaky network without reading this.

Grounding: not read at the landed tip. No rung reached it: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. The claims come from three audit seats at pin 844fe35 and af26bb6. Referent not found in my view at phase 3 land, so verify before acting: Grep `_loadLookup` in `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`.
