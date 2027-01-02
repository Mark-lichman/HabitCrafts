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
The sheets have three groups (plan `docs/plans/2027-01-01-sheet-upload-flow.md`, PIN-16):
- **Practice:** eight of the twelve sheets, and the two bad pages in `practice-unread/`.
  `run --tune` reads this group only.
- **Old hidden:** `tutor-02-class-handout`, `jlpt-02-counters`, `talk-03-jikoshoukai` and
  `gram-03-adjectives-blog`. They stay in the report and decide nothing.
- **Deciding:** the four in `hidden-2/`. They alone set the bar.

Nobody tunes the prompt on an old hidden or a deciding sheet. `true_boxes.json` holds entry text
of the old hidden sheets, so whoever tunes the prompt does not open it.

`true_boxes.json` holds the true box of each key entry of the twelve sheets, and
`hidden-2/true_boxes.json` those of the deciding sheets. A box is in fractions of the page that
the extractor gets: `sheet.png` when the folder has one, else `sheet.pdf`. Each box was measured
in Chrome around the printed text of the entry. When the Japanese and the English stand in two
places, the box is around the Japanese. Placement is the share of matched entries whose box
center lies in the box of the part they name.

`run --final --confirm-paid-run` reads the twelve sheets and the deciding four once each, and
writes `eval_report.json`, `eval_run.json` (the run id, the hashes and the calls) and
`eval_outputs/` (each reply, its extraction and the judge's verdicts). Its journal sits beside
the spend ledger, outside the repo (`~/.cache/sheet_eval/`). If a run stops, run the same
command again: it makes only the missing calls. `rescore` scores the saved replies again with no
model call.

`check eval_report.json` scores the saved outputs again. It also checks the report's hashes of
the prompt, the contract text, the keys, the true boxes and the extractor, so a change to one of
them breaks the report. One report is different: the first one (2026-12-20), which the code pins
by its sha256. It scored the old hidden sheets, holds only while upload is off, and accepts a
changed prompt.

No test can make a paid call: under pytest the provider key and the network are blocked.
