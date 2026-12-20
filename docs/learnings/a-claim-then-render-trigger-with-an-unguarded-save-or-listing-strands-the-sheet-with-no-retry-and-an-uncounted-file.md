---
name: a-claim-then-render-trigger-with-an-unguarded-save-or-listing-strands-the-sheet-with-no-retry-and-an-uncounted-file
description: "The voice and crop runs claim a sheet first, so a throw outside a try leaves no retry and, for voices, a saved but uncounted file."
metadata:
  type: project
  keywords: [voices.js, pictures.js, voicesStartedAt, picturesStartedAt, renderVoices, cropPictures, claim transaction, jp_usage, file.save, pageFiles, retry, onDocumentUpdated, uncounted render, stranded sheet]
  provenance: code-verified
  slug: a-claim-then-render-trigger-with-an-unguarded-save-or-listing-strands-the-sheet-with-no-retry-and-an-uncounted-file
  phase: 4
  tags: [pattern, firebase, functions, sheet-upload-and-extraction, partly-open]
  created: 2026-12-20
---

Phase 4 tasks 6 and 7 added two triggers that run once after Looks right moves a sheet to ready: `renderVoices` in `firebase/sheet_functions/voices.js` and `cropPictures` in `firebase/sheet_functions/pictures.js`. Both first claim the sheet in a transaction (`voicesStartedAt`, `picturesStartedAt`), so a second event skips the run. Neither trigger sets a retry.

The consequence: a throw after the claim is final. The sheet keeps its text tries, which is a fallback, not broken practice. But the throw can also skip bookkeeping.

Found by audit, and the status at the landed tip:
- Voices, live: `file.save` and the usage `runTransaction` sit outside any try. If the save throws, the whole run rejects, no `voicesDoneAt` is written, and later lines get no voice. If the usage transaction throws after a save lands, the file stays in Storage and `jp_usage` voices never counts it. The count is taken after the save, so the End state "each render adds to the usage count" breaks on that path. A `Retry-After` wait is also used uncapped, so a few long waits can pass the 540 s timeout. The audit marked this absorb, and the landed code was not changed.
- Pictures, live: `pageFiles` is outside any try, so a transient Storage error leaves the sheet claimed with no crops and no `picturesDoneAt`.
- Pictures, fixed before land: a failed final `ref.update` once dropped every counted crop even when the material still existed. It now re-reads the material, drops the crops only when it is gone, and rethrows otherwise.
- Both, informational: a usage write can recreate `jp_usage` for an account deleted during the run (a count only, one render long). Voices render the owner-writable `lean.json`, bounded at 120 lines per sheet and 200 characters per line. Crop storage is bounded by crop count, not bytes.

Operator ask not raised in the log: whether a thrown run should retry (clear the claim, set retry) or accept the text-try fallback.

Rule for a claim-then-work trigger: wrap each per-item save and each count in its own try, count a throw as `failed`, and let the final update always run. Where a file is saved before its count, delete the file when the count fails. Pictures count a crop before saving it, which is the safer order.
Related: [[an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone]].

Grounding: rung 2. The `_refinery` worktree of this run sits on the phase 4 integration branch at e23b1fd, merged into the landed tip 129de18. Verify still present before acting: Grep `file.save` and `runTransaction` in `firebase/sheet_functions/voices.js` (lines 284 and 292, both bare), and `pageFiles(` in `firebase/sheet_functions/pictures.js` (line 227, bare).
