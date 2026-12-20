---
name: an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone
description: "Pattern, an upload-triggered extractor can bill a capped count for a file it cannot read, orphan a result, or run out of memory."
metadata:
  type: project
  keywords: [sheet_functions, extract.js, usage cap, extractions count, pageType, image/heic, readPages, file.download, MAX_PAGE_BYTES, orphan lean.json, deleted material, delete account race, memory 512MiB, stuck extracting, Task 2]
  provenance: agent-unverified
  slug: an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone
  phase: 1
  tags: [pattern, firebase, functions, sheet-upload-and-extraction]
  created: 2026-12-19
---

Task 2 (the sheet extraction function, `firebase/sheet_functions/`) landed in phase 1 on the second run. The first run held on AUDIT-TAMPER, see [[audit-tamper-escalates-pinned-audits-when-cwd-has-no-git-dir]].
Four fix rounds followed, and the final audit at 52e092d approved. Gate evidence at the landed tip: `extract.test.js` 45 pass, `lean.test.js` 36 pass.

The audit found these ways a capped extractor goes wrong. Each was absorbed before land, so read them as patterns, not live defects:
1. The usage count is added in a transaction before the model call, but the page-type check accepted any `image/*` type. A HEIC photo passed, the model refused it, and the learner lost one monthly extraction. Fix shape: accept a declared type only if it is one the model reads, else use the extension map, and fail with `no-pages` before the count.
2. The page reader downloaded a file of any size, and `storage.rules` sets no size limit under the user's folder. Fix shape: check the listed size before the claim, and check `bytes.length` again after the download, because the owner can swap the file between the two.
3. If the material or account is deleted while the model runs (up to 240 s), the final update fails with NOT_FOUND and the result file stays in Storage. Fix shape: on failure, re-read the material, and delete the result file if the material is gone.
4. The pre-claim size check must look only at the first `PAGE_CAP` files. Checking every file fails a 6-photo upload whose sixth photo is large, though the function never reads it.

Rule: order a capped function as validate the file, then count, then call the model. Pair every write that follows a long call with cleanup for a missing parent document.

Left open at land (both parked, off every End state chain):
- A run killed at the 300 s timeout, or by out-of-memory, leaves the material at `extracting` for good. The app task that shows status must treat a long `extracting` state as failed, and the only retry is delete and re-add.
- Hypothesis from one audit seat, not run: four pages at the 20 MiB cap become about 107 MiB of base64, and `JSON.stringify` then doubles it, so the 512 MiB instance may run out. Suggested fix is `memory: '1GiB'` or a total-bytes cap. Check before raising the page cap.

App contract that lives only in the header of `extract.js`: the app uploads every page first, then adds the material, because the trigger is a `jp_materials` create and not a Storage finalize. Pages are read in file-name order. The rules forbid `failed` back to `extracting`, so a retry is delete and add. Tasks 3, 4, 6 and 7 must read that header.

Grounding: rung 4. The `_refinery` worktree of this run was reaped, and the cwd checkout (branch exp/extraction-lab) holds no `firebase/sheet_functions/`. Claims rest on pinned `auditSha` verdicts (52e092d, 93e600a, 4c2ef75) and gate evidence. Verify still present before acting: Grep `MAX_PAGE_BYTES` and `dropOrphanResult` in `firebase/sheet_functions/`.
