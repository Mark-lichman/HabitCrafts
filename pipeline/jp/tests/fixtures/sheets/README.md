# Sheet test set

Twelve original study sheets in the formats other learners upload: tutor notes, a class handout, a
whiteboard photo, JLPT kanji and counter sheets, flashcards, a role-play, a phrase sheet, a
self-introduction worksheet and three grammar sheets. They test the sheet extraction on pages
unlike the Minna slides the A3 prompt was tuned on (plan `docs/plans/2026-12-16-sheet-upload-and-extraction.md`).

Each folder holds:
- `sheet.html`, the source, and `sheet.pdf`, the page the extraction reads. `sheet.png` is the page
  for the sheets that imitate a photo or a scan.
- `gold.json`, the answer key: one sheet record in lean contract v2 (`pipeline/jp/lean.py`).
  It carries `from`, `class`, `on` and `kun`, `wrong` and `why`, `labelCols`, `picture` and
  `notes` where the sheet shows them (plan Task 16, PIN-18). Validation and scoring wrap it as
  `{"sheets": [key]}`. A `picture` box was measured from the sheet's layout in Chrome.
- `notes.md`, the real format it imitates, with the pages consulted, and the traps it sets.

The content is original, written in the style of the formats named in each `notes.md`.
Re-render a sheet with `bash render.sh <folder>/sheet.html [--png]` (Chrome, headless).

## The eval

`pipeline/jp/sheet_eval.py` scores `firebase/sheet_functions/prompt.md` against the keys (D19).
Four sheets are held out, one per family: `tutor-02-class-handout`, `jlpt-02-counters`,
`talk-03-jikoshoukai` and `gram-03-adjectives-blog`. `run --tune` scores only the other eight.
`run --final` ran once and wrote `eval_report.json` and `eval_outputs/`, the extractions and
judge verdicts it scored. `sheet_eval.py check eval_report.json` re-scores those outputs and
checks the report's hashes against the prompt and the keys, so a changed prompt or key needs
a new final run.
