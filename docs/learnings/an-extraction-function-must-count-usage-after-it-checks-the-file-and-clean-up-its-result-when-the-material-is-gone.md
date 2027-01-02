---
name: an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone
description: "Pattern, an upload-triggered extractor can bill a capped count for a file it cannot read, orphan a result, or run out of memory."
metadata:
  promoted: dev/2026-12-18-sheet-upload-and-extraction@phase-1
  type: project
  keywords: [sheet_functions, extract.js, usage cap, extractions count, pageType, image/heic, readPages, file.download, MAX_PAGE_BYTES, sureReads, oversized file after PDF, pre-claim size check, orphan lean.json, deleted material, delete account race, memory 512MiB, stuck extracting, Task 2]
  provenance: agent-unverified
  slug: an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone
  phase: 1
  tags: [pattern, firebase, functions, sheet-upload-and-extraction]
  created: 2026-12-19
---

Pattern for a capped, upload-triggered extractor (`firebase/sheet_functions/`, sheet-upload-and-extraction phase 1, Task 2). The audit found these failure shapes, and each was fixed before land:
1. The usage count was added before the model call, but the page-type check accepted any `image/*` type. A HEIC photo passed, the model refused it, and the learner lost a monthly extraction. Accept a declared type only if the model reads it, else use the extension map, and fail with `no-pages` before the count.
2. The page reader downloaded a file of any size, and `storage.rules` sets no size limit. Check the listed size before the download, and check `bytes.length` again after the download, because the owner can swap the file between the two (`MAX_PAGE_BYTES` in `config.js`, `openFile` in `extract.js`). Both checks now run after the count (see point 4).
3. If the material or account is deleted while the model runs, the final update fails with NOT_FOUND and the result file stays in Storage. On failure, re-read the material and delete the result if the material is gone (`dropOrphanResult` in `extract.js`).
4. Retired by plan 2027-01-01-sheet-upload-flow, Task 1.4: an oversized or damaged file now goes on the unread list after the count, and sureReads is gone. The old rule, kept as history only: the pre-claim size check must size only the files the page cap surely reads (`sureReads`: in name order, up to `PAGE_CAP` files or through the first PDF, because a PDF's page count is known only after its download). A larger file after that PDF is sized in `readPages` after the count. Do not write `files.slice(0, PAGE_CAP)`; checking every file fails an upload whose unread sixth photo is large.

Rule: order a capped function as validate the file, then count, then call the model. Pair every write that follows a long call with cleanup for a missing parent document.

Ruled later (PIN-35, PIN-41): a sheet with an oversized or damaged page goes to review and counts as one read.

App contract in the header of `extract.js`: the app uploads every page first, then adds the material, because the trigger is a `jp_materials` create, not a Storage finalize. Pages are read in file-name order. The rules forbid `failed` back to `extracting`, so a retry is delete and add.

Resolved later: a sheet stuck at `extracting` past the timeout shows as failed (`lib/quiet_room/sheets/sheet_job_widget.dart`), and `index.js` sets `memory: '1GiB'`, pinned in `extract.test.js`.

Related: [[audit-tamper-escalates-pinned-audits-when-cwd-has-no-git-dir]].

Verify still present before acting: Grep `openFile` and `dropOrphanResult` in `firebase/sheet_functions/extract.js`.
