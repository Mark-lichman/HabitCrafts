# Sheet test set

Twelve original study sheets in the formats other learners upload: tutor notes, a class handout, a
whiteboard photo, JLPT kanji and counter sheets, flashcards, a role-play, a phrase sheet, a
self-introduction worksheet and three grammar sheets. They test the sheet extraction on pages
unlike the Minna slides the A3 prompt was tuned on (plan `docs/plans/2026-12-16-sheet-upload-and-extraction.md`).

Each folder holds:
- `sheet.html`, the source, and `sheet.pdf`, the page the extraction reads. `sheet.png` is the page
  for the sheets that imitate a photo or a scan.
- `gold.json`, the answer key in the lean contract.
- `notes.md`, the real format it imitates, with the pages consulted, and the traps it sets.

The content is original, written in the style of the formats named in each `notes.md`.
Re-render a sheet with `bash render.sh <folder>/sheet.html [--png]` (Chrome, headless).
