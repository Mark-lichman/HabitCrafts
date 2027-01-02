---
name: lean-json-is-owner-writable-so-its-server-readers-must-bound-work-per-page
description: "The picture crop downloads every file that an owner-written page source list names."
metadata:
  type: project
  keywords: [lean.json, owner writable, storage.rules, locateSources, cropPictures, unbounded download, retakes, page sources]
  provenance: code-verified
  slug: lean-json-is-owner-writable-so-its-server-readers-must-bound-work-per-page
  phase: 1
  tags: [gotcha, security, firebase, functions, sheet-upload-flow]
  created: 2027-01-02
---

`storage.rules` lets the owner write every file under `users/{uid}/`, and that includes `lean.json`.
So a server function must treat `lean.json` as untrusted input.
`cropPictures` in `firebase/sheet_functions/pictures.js` does not run `lean.errors()` on it.

Open at the phase 1 land of sheet-upload-flow:
- `locateSources` keeps every source whose page is needed, and it does not check for a repeated page.
- Many sources for one page that name many files cause one download per file.
- Each file can be as large as `MAX_PAGE_BYTES`.
- The older `locatePages` walk stops at `PAGE_CAP`.
- The cost is function time on the owner's own sheet, with no access to other accounts.

The fix is to keep only the first source of each page.

Rule: when a new list in an owner-written file drives reads, cap the list before the first read.

Related: [[a-sheet-crop-is-a-one-page-pdf-holding-the-whole-page-image-so-the-picture-reader-needs-a-pdf-rasterizer]].

Verify still present before acting: Grep `async function locateSources` in `firebase/sheet_functions/pictures.js`.
