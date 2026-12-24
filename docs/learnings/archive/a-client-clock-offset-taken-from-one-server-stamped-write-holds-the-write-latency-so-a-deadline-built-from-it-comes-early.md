---
name: a-client-clock-offset-taken-from-one-server-stamped-write-holds-the-write-latency-so-a-deadline-built-from-it-comes-early
description: "SheetJob.serverAhead is the server stamp minus the device stamp, so a slow or queued add moves the timeout deadline earlier."
metadata:
  type: project
  keywords: [SheetJob.deadline, serverAhead, addedServerAt, addedAt, kExtractionTimeout, clock skew, server timestamp, sheet_upload, Try again, timed out]
  provenance: agent-unverified
  slug: a-client-clock-offset-taken-from-one-server-stamped-write-holds-the-write-latency-so-a-deadline-built-from-it-comes-early
  phase: 3
  tags: [gotcha, flutter, sheet-upload-and-extraction, comment-lag]
  created: 2026-12-20
---

Phase 3 task seed-1 shows a sheet that stays extracting past `kExtractionTimeout` as failed. The app has no clock the server shares, so `add()` writes the device `addedAt` and a server stamp `addedServerAt` on one write. `SheetJob.serverAhead` is the difference, and `deadline` adds it to the claim delay and the timeout.

The gotcha: the offset is not clock skew alone. It also holds the whole wait from the `now()` call in `add()` to the server commit.
- On a poor connection that wait can be many seconds. A write held offline can add minutes.
- The deadline then falls that much early. A queued add of 300 s or more makes the job view show timed out right after the claim, and Try again would count a second extraction.
- The case is narrow. The Storage upload just before needs the network, and the job view opens only after `add()` resolves.
- The retry stays safe, because the function drops an orphan result.

The code comments on `serverAhead` and on `kSheetAddedServerAtField` said the trip takes "a second or so". Three audit seats raised this, and the fix is a comment edit. The doc should say a slow or queued add moves the deadline earlier by that time.

Security note: `addedServerAt` is owner-writable, since `sheetCreateOk` reads only kind and status. Only the owner's own timeout display reads it. No server code reads it.

Pattern: when a client derives a server-time offset from one acknowledged write, name the write latency as part of the offset, or take it from a read that carries no write delay.

Grounding: not read at the landed tip. No rung reached it: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. The claims rest on audit rationale at pin 2f68a21. Whether the comment was reworded before land is unknown. Verify still present before acting: Grep `serverAhead` in `lib/quiet_room/sheets/sheet_upload.dart`.

> archived 2026-12-23: resolved — moved to archive
