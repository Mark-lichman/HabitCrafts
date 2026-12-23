---
name: a-sheet-crop-is-a-one-page-pdf-holding-the-whole-page-image-so-the-picture-reader-needs-a-pdf-rasterizer
description: "Each cached sheet crop is a one-page PDF with the whole page image inside, so a picture reader must rasterize and download the full page."
metadata:
  type: project
  keywords: [pdfLibCropper, pictures.js, crop, MediaBox, CropBox, one-page PDF, rasterizer, sharp, image widget, picture reader, sheet picture, pictures cache]
  provenance: code-verified
  slug: a-sheet-crop-is-a-one-page-pdf-holding-the-whole-page-image-so-the-picture-reader-needs-a-pdf-rasterizer
  phase: 4
  tags: [trade-off, open-ask, firebase, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 4 task 7 crops each kept sheet picture and caches it per item under the sheet. `pdfLibCropper` in `firebase/sheet_functions/pictures.js` sets the MediaBox and CropBox of a copy of the page, and saves it as a one-page PDF with `ext: 'pdf'`.

Two costs follow:
1. For a JPEG or PNG page, the page embeds the whole image, so a crop is about as large as its page, up to `MAX_PAGE_BYTES` (20 MiB). `MAX_CROPS_PER_SHEET` (100) bounds crop count, not bytes, so one sheet can write about 2 GB.
2. The app shows pictures through image widgets, which cannot draw a PDF. The later reader needs a PDF rasterizer, and it downloads the full page per item.

The plan's Mechanism latitude leaves the crop method to the implementer, and End state 7 holds, so this is not a deviation. The audit raised it as a trade-off for the operator, not ruled at land.
Fork: add a raster dependency such as sharp to `firebase/sheet_functions/package.json` (a file Task 2 owns) and crop to PNG or WebP bytes of the box only, or keep the PDF crop and give the future reader a rasterizer.
Decide this before the task that reads pictures in the app.

Grounding: rung 2. The `_refinery` worktree of this run sits on the phase 4 integration branch at e23b1fd, merged into the landed tip 129de18. Verify still present before acting: Grep `pdfLibCropper` in `firebase/sheet_functions/pictures.js` (line 343, `ext: 'pdf'` at line 352).
