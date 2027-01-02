# Add a sheet: crop it, check it beside its page, and retake one bad page

Part 1 is the decision record from the plan interview that ended on 2027-01-01. Part 2 is the build, for `/war`.
Scope: GitHub milestone 1 issues #562, #569, #570 and #571. #560 (delete a sheet) has its own plan.

Short paths in this plan: `SF/` is `firebase/sheet_functions/`, `FX/` is `pipeline/jp/tests/fixtures/sheets/`. Every `Files:` list uses full paths.

**Evidence consumed** (one row per linked artifact):
- issues #562, #569, #570, #571 (2026-12-27) · read
- `docs/design/lessons-and-learning-tree.md` section "Adding a sheet: the wait (#562)" at `ad9ac19` · read
- Design boards 26 and 28 to 33 and the upload flow prototype, in the private design canvas · read. Their texts are in **Accepted screens** below, because build workers cannot open the canvas
- `firebase/sheet_functions/extract.js`, `pictures.js`, `index.js`, `config.js`, `lean.js`, `prompt.md` at `ad9ac19` · read
- `pipeline/jp/sheet_eval.py`, `pipeline/jp/tests/test_sheet_eval.py`, `FX/eval_report.json` at `ad9ac19` · read
- `lib/quiet_room/sheets/` (4 files), `lib/quiet_room/onboarding/material_step.dart`, `test/sheet_upload_test.dart` at `ad9ac19` · read
- `firebase/firestore.rules` and `firebase/storage.rules`, the sheet and `jp_usage` blocks, at `ad9ac19` · read
- `docs/learnings/the-first-held-out-sheet-eval-missed-at-68-percent-marked-cells-and-the-gap-looks-like-the-extractor-reading-label-columns.md` at `ad9ac19` · read
- The first and second strategy-verifier reports on the phase skeleton (2027-01-01) · read in full. Their accepted fixes are PIN-21 to PIN-34

**Trials run** — one row per trial:
bounds: wall 600 s · cmd 120 s · excerpt 3 · config: .claude/war/config.json (section present) · overrides: none · trial tier: opus/default (config)
tokens: n/a · wall: 6 min (source: n/a)
escape-guard: clean
budget-check: not asked (no usage surface)
- TRIAL-1 · pair · brief: how an item points at its place on the page · candidates: A (3 to 8 parts per page, one box per part, each item names its part), B (one box per item) · scores: A 20, B 13 · chosen: A (user) Q4 · rejected: B · grafts: the model marks a pair to check, and app code checks each pair's English order
- TRIAL-2 · fact · does a Flutter PDF page package resolve at base with no other direct pin changed? · settles: D11 · bound: wall 600 s · cmd 120 s · base: ad9ac193 · cap: enforced · result: infra-failed (guard path form, long file names), retried as TRIAL-3
- TRIAL-3 · fact · the TRIAL-2 question · settles: D11 · bound: wall 600 s · cmd 120 s · base: ad9ac193 · guard: snapshot 0 / baseline 0 · cap: enforced · result: settled — `pdfrx: ^2.4.5` resolves and the lock file adds 7 packages. No app build ran · removed: trial-3 · wall: 2 min
    ```
    command: /c/src/flutter/bin/flutter pub add pdfrx
    observed: exit 0
    ```
- TRIAL-4 · sweep · are the End state checks red at base? · bound: wall 590 s · cmd 110 s · base: ad9ac193 · guard: snapshot 0 / baseline 0 · cap: enforced · result: End states 1, 4, 5, 6, 7, 8, 9, 10 and 11 red. End states 2 and 3 hit a transport failure (no pytest), retried as TRIAL-5. Controls `lean.test.js` and `sheet_upload_test.dart` green · removed: trial-4 · wall: 77 s
- TRIAL-5 · sweep · End states 2 and 3 at base, with pytest installed · bound: wall 590 s · cmd 110 s · base: ad9ac193 · guard: snapshot 0 / baseline 0 · cap: enforced · result: both red (exit 4, no such file). Control `test_sheet_eval.py` 48 passed · removed: trial-5 · wall: 27 s

## Context — the gap / problem

- The review shows a flat list of items, with no page photo beside it (verified: issue #570 (2026-12-27), `lib/quiet_room/sheets/sheet_review_widget.dart` at `ad9ac19`).
- The upload has no step strip and no Crop step (verified: issue #569 (2026-12-27)).
- One page that the server cannot read fails the whole sheet with `no-pages` (verified: `readPages` in `firebase/sheet_functions/extract.js` at `ad9ac19`, issue #571 (2026-12-27)).
- The waiting page has no animation, and the server writes no progress (verified: issue #562 (2026-12-27), `extract.js` at `ad9ac19`).
- The learner's fixes live only in page memory until Looks right. A reload replaces them (verified: `_load` in `sheet_review_widget.dart` at `ad9ac19`).
- Upload is off because the first final test missed one bar: marked cells scored 0.68 against 0.90 (verified: `FX/eval_report.json` at `ad9ac19`).
- An existing test calls the real final run, and only the presence of the report file stops it (verified: `test_run_final_refuses_when_the_report_exists` in `test_sheet_eval.py` at `ad9ac19`).

## Pivotal constraints

- A PDF page has no file of its own. `pageFiles` counts every top-level PDF or picture in the sheet folder as pages, in name order (verified: `extract.js` at `ad9ac19`).
- The client changes a sheet's status only from `review` to `ready`. Only the server sets any other status (verified: `sheetUpdateOk` in `firebase/firestore.rules` at `ad9ac19`).
- `check` in `sheet_eval.py` binds the prompt hash, every key hash, the hidden sheet list and the recorded numbers (verified: `sheet_eval.py` at `ad9ac19`). Editing any of the 12 `gold.json` files breaks the committed report.
- `OPENROUTER_API_KEY` or the operator's key file pays for each model run. No log, report or commit holds the key.
- The app is not live, so no migration work (user). A sheet already saved with no parts still opens.

**Accepted screens** (boards 26 and 28 to 33, accepted by the operator). Task 1.5 copies these texts into the design doc.
- **Step strip** on every screen: Pages, Crop, Read, Check, Save. A PDF skips Crop, and the strip then shows Crop as not done.
- **Pages.** Title "Your pages". Text "Take a clear photo of each page, or pick files from your phone. A sheet can have up to 4 pages." Each page shows its picture, its name ("Page 1") and Remove. Buttons: "Take a photo", "Pick a PDF or pictures", "Next: crop". Line: "We read PDF, JPG, PNG and WebP files. A PDF skips the crop step."
- **Format error**, on Pages. "We cannot read Lesson notes.docx." then "We read PDF, JPG, PNG and WebP files." then the fix. Word: "Save the Word file as a PDF, then pick the PDF." HEIC: "Save the picture as a JPG, then pick the JPG." Any other file shows the first two sentences only. Next stays off while no page exists.
- **Crop.** Title "Crop page 1 of 2". Text "Drag the corners so only the sheet is inside." Buttons: "Turn", "Whole page", "Next page".
- **Read (the wait).** Title "Reading your sheet". Text "Reading your sheet. This takes a minute or two, and you can leave this page." A seed grows into a sapling, on a loop. Three lines: Reading the pages, Finding words, Building lessons. The current line has a mark and a done line has a tick. With Reduce Motion on, the sapling stands still. The cap line and Try again stay as they are. Button: "Back to your tree".
- **Check.** Title "Check your sheet". One tab per page, and a page not read has the tab "Page 2: not read". The page picture shows a box for each part, tagged Tap, Open or Check. The chosen part's items sit under the picture, each with Fix and Remove. Text: "Tap a part of the page to see what we found there."
- **Check this pair**, only on a flagged part. "Two words sit side by side here, so their English may be swapped." Buttons: "Swap English", "It is right".
- **Failed page.** "We could not read page 2." then the real reason. For a photo: "The photo is too blurry, so we did not guess. Take it again in brighter light." For a file: "The text in this picture is too small to read, so we did not guess. Pick a larger copy." Buttons: "Take a photo of page 2", "Pick another file", "Leave page 2 out". Text when another page is good: "Page 1 is safe. Your fixes there stay while we read the new page."
- **Save.** Foot line "Your lessons: 1 lesson, 7 items. Page 2 is not in it yet." Button: "Looks right". It works while a failed page remains.

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Scope and order | #562, #569, #570, #571. Design, then prototype, then build. #560 stays out. Design and prototype are done | (user) | PIN-1→context |
| D2 | Wait screen | The seed to sapling loop, three lines, Reduce Motion still, cap line and Try again stay | (user) | PIN-2→slice (T3.4) |
| D3 | Screens | The boards and their six choices, as in Accepted screens. Looks right saves the good pages | (user) | PIN-3→slice (T1.5, T3.2, T3.3) |
| D4 | Upload switch | Turns on in the last task, only if the final test passes | (user) | PIN-4→guardrail ‡ |
| D5 | Parts | 3 to 8 parts per page, one box per part, each item names its part. The model flags a pair, and app code checks each pair's English order | (user) Q4, after TRIAL-1 | PIN-5→slice (T1.1, T1.4, T2.1, T3.3) |
| D6 | Retakes | 2 free retakes per sheet, outside the 20 reads per month. A new photo and another file share the 2 | (user) | PIN-6→guardrail ‡ |
| D7 | Box placement | Measured first. The bar is 90% of items inside the box of their part. Below it the learner sees the page picture with a plain list under it | (user) | PIN-7→slice (T1.3, T3.3) |
| D8 | Marked cells | Repair the prompt with the 8 practice sheets only. 4 new hidden sheets decide. The final test runs one time. A miss keeps upload off | (user) | PIN-8→guardrail ‡ |
| D9 | After Looks right | The sheet closes. A page left out needs a new sheet upload | (user) | PIN-9→slice (T3.3) |
| D10 | Wait lines | They follow progress that the server writes | (user) | PIN-10→slice (T1.4, T3.4) |
| D11 | PDF pages in the app | `pdfrx` draws them | (verified: TRIAL-3 at `ad9ac193`) | PIN-11→slice (T3.1) |
| D12 | Intent | Purpose and Method as in Commander's Intent | (user) | PIN-12→context |
| D13 | Failed page | Three choices: new photo, another file, leave out. The text gives the real reason and says "photo" only for a photo. A picked picture goes through Crop, a PDF does not | (user) | PIN-13→slice (T3.3) |
| D14 | Other formats | Never upload. The error names the accepted formats | (user) | PIN-14→guardrail |
| D15 | Fixed rules | The seven binding guardrails below | (user) | PIN-15→guardrail ‡ |
| D16 | Old hidden sheets | They stay in the report and decide nothing. Nobody tunes on them | default, accepted (user) | PIN-16→slice (T1.3) |
| D17 | Lost retake | A retake that fails because of our server does not count | default, accepted (user) | PIN-17→slice (T1.4) |
| D18 | Retake count | Stored where no client writes | default, accepted (user) | PIN-18→slice (T1.4) |
| D19 | iPhone texts | The camera and photo library messages name study sheets | default, accepted (user) | PIN-19→slice (T3.1) |
| D20 | Test spend | The total cap stays 10 USD. Earlier runs used 2.82 USD | default, accepted (user) | PIN-20→guardrail |
| D21 | Phases | 4 phases, 12 tasks. Phase 3 is one chain. The operator sees the scores before Phase 3 | (user) | PIN-21→context |
| D22 | No test pays | No automatic test can start a paid run | (user) | PIN-22→slice (T1.3) ‡ |
| D23 | One read per sheet | The final test continues after a stop. It never reads a sheet again after a good read | (user) | PIN-23→slice (T1.3, T2.2) ‡ |
| D24 | Hidden sheets closed | The repair task and its auditors never open hidden sheets or recorded outputs | (user) | PIN-24→slice (T2.1) ‡ |
| D25 | Draft | The learner's fixes save to their private folder. They survive a new photo and an app close | (user) | PIN-25→slice (T3.1) |
| D26 | Page result | The server saves a reread page in its own file. The app replaces only that page | (user) | PIN-26→slice (T1.4, T3.1) |
| D27 | Saved outputs | A saved output counts only when its run, prompt, contract, key and extractor hashes match | (user), verifier fix 2 | PIN-27→slice (T1.3) |
| D28 | Prompt exception | `check` accepts a changed prompt only for today's committed report, pinned by its sha256 | (user), verifier fix 3 | PIN-28→slice (T1.3) |
| D29 | Report states | The report tests pass on an old miss, a new miss and a new pass | (user), verifier fix 4 | PIN-29→slice (T1.3) |
| D30 | Merge rule | A reread returns one record numbered for its real page. Part ids hold the page number | (user), verifier fix 5 | PIN-30→slice (T1.4, T3.1) |
| D31 | Crop source | The saved result names the file each reread page came from. Crops use a retake only when it is named | (user), verifier fix 6 | PIN-31→slice (T1.1, T1.4) |
| D32 | Stuck reread | A reread has a deadline, and its reservation expires | (user), verifier fix 6 | PIN-32→slice (T1.4) |
| D33 | File lists | Later screen tasks own the tests and counts they change | (user), verifier fix 7 | PIN-33→context |
| D34 | Placement switch | One constant picks tap on a part or the plain list. A missing score means the plain list | (user), verifier fix 8 | PIN-34→slice (T3.3) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | The model places part boxes well enough for 90% | none measured | the plain list ships, and tap on a part waits for a later plan | the placement block of Task 2.2's report |
| A2 | The marked cell miss comes from the label column rule in the prompt | a hypothesis in the eval lesson | the final test misses, and upload stays off | Task 2.1's practice scores |
| A3 | `pdfrx` builds on Android, iPhone and web | TRIAL-3 resolved it and built nothing | the PDF page needs a server picture | backstop row 3 |
| A4 | A 16-sheet final run costs about 1 to 2 USD | about 0.06 USD per sheet in earlier runs, plus parts | the run stops at the budget check before it starts | the budget check of Task 1.3 |
| A5 | After 2 retakes, the failed page shows "You used the 2 new tries for this sheet." and only Leave page N out | no board shows this state | one text and two hidden buttons change | the Phase 3 checkpoint |
| A6 | A sheet whose read failed with no answer saved can be read again in the final test | no score exists for it, so nobody saw a result | the operator rules on that sheet | the attempt count in `FX/eval_run.json` |

## Non-goals / deferred

- Delete a sheet (#560).
- Tap on a part, if placement misses 90%.
- New photos after Looks right.
- HEIC, Word and GIF as accepted formats.

## New domain terms · Recommended ADRs

- **Part:** a block of a page, such as a word list or a table, with one box.
- **Retake:** a new photo or file for one page that the app did not read.
- **Practice, old hidden and deciding sheets:** the 8 sheets for tuning, the 4 from the first final test, and the 4 new ones that decide the switch.
- **Draft:** the learner's unsaved fixes, in `users/{uid}/sheets/{id}/draft.json`.

No ADR.

## Commander's Intent

- **Purpose:** a learner adds a sheet from a phone, as a photo or as a file they already have, such as a PDF in Downloads. They trust what the app read because they check it beside the page itself. A bad page costs one new photo or file, not the whole sheet.
- **Method:** (1) repair the reading and measure it first: page parts, unread pages, marked cells. (2) Build the accepted screens on that result: Pages, Crop, Read, Check, Save. (3) Turn upload on last, only after the final test passes.
- **Mechanism latitude:** the packages, the file layout, the widget structure and how code stores progress are the implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:**
  - The app never guesses at a page it did not read (PIN-15).
  - Nothing joins the lessons before Looks right (PIN-15).
  - The learner's fixes stay when a page is read again (PIN-15).
  - A file in another format never uploads, and the learner sees the accepted formats (PIN-14, PIN-15).
  - A sheet gets 2 free retakes, and the limit of 20 reads per month stays (PIN-6, PIN-15).
  - Upload stays off until the final test passes, and nobody tunes the prompt on a hidden sheet (PIN-4, PIN-8, PIN-15).
  - A learner's pages stay private to that learner (PIN-15).
  - The test spend stays under the 10 USD total cap (PIN-20).
- **End state:**
  1. Each item names its part, each part has one box, and the result lists each unread page · check: `node --test firebase/sheet_functions/parts.test.js` · red at base: TRIAL-4
  2. The test tool scores box placement as the share of items inside the box of their part · check: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_sheet_parts.py -q` · red at base: TRIAL-5
  3. The final report covers the 4 deciding sheets, records placement, and upload is on only if that report passes · check: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_upload_switch.py -q` · red at base: TRIAL-5
  4. One unread page does not stop the good pages · check: `node --test firebase/sheet_functions/pages.test.js` · red at base: TRIAL-4
  5. The server allows 2 free retakes, refuses a third, keeps them out of the 20 reads, and leaves the other pages as they are · check: `node --test firebase/sheet_functions/reread.test.js` · red at base: TRIAL-4
  6. The Pages screen takes photos and files, and names the accepted formats for any other file · check: `/c/src/flutter/bin/flutter test test/sheet_pages_test.dart` · red at base: TRIAL-4
  7. The Crop screen works for pictures, and a PDF skips it · check: `/c/src/flutter/bin/flutter test test/sheet_crop_test.dart` · red at base: TRIAL-4
  8. The wait shows the animation, the five steps and the real progress · check: `/c/src/flutter/bin/flutter test test/sheet_wait_test.dart` · red at base: TRIAL-4
  9. The review shows one page at a time, with fixes, pair checks and the plain list for a sheet with no parts · check: `/c/src/flutter/bin/flutter test test/sheet_page_review_test.dart` · red at base: TRIAL-4
  10. A failed page shows its reason and three choices, and a retake keeps the fixes on the other pages · check: `/c/src/flutter/bin/flutter test test/sheet_failed_page_test.dart` · red at base: TRIAL-4
  11. The design doc and the process diagram describe this flow · check: `grep -q "Pages, Crop, Read, Check, Save" docs/design/lessons-and-learning-tree.md && grep -q "retake" docs/opm-sheet-extraction.md && echo FLOW_DOC_OK` prints `FLOW_DOC_OK` · red at base: TRIAL-4
  12. The whole suite passes · gate: the declared gate in `.claude/war/config.json`

**Critical path**
- End state 1 ← T1.1 (bottleneck: T1.1, because the server, the scorer and the app all read the contract)
- End state 2 ← T1.3 ← T1.2 ← T1.1
- End state 3 ← T4.1 ← T2.2 ← T2.1 ← T1.3 (bottleneck: T2.2, because it runs one time)
- End states 4 and 5 ← T1.4 ← T1.1
- End states 6 and 7 ← T3.2 ← T3.1
- End state 8 ← T3.4 ← T3.3 ← T3.2 ← T3.1, and T1.4 for the progress
- End states 9 and 10 ← T3.3 ← T3.2 ← T3.1, and T1.4 for the retake
- End state 11 ← T1.5
- End state 12 and the binding guardrails have no owning task. The gate and the auditors hold them

## Build order (for /war)

Phase 1 (contract, hidden sheets, scorer, server, docs) → Phase 2 (prompt repair, then the one final run) → the operator sees the scores → Phase 3 (screens, one chain) → Phase 4 (switch).

## Phase 1 — The reading, its test and the server

### Task 1.1: The contract gets parts, unread pages and page sources
- Files: `pipeline/jp/lean.py`, `firebase/sheet_functions/lean.js`, `firebase/sheet_functions/lean.test.js`, `firebase/sheet_functions/parts.test.js`, `pipeline/jp/tests/fixtures/lean_cases.json`, `pipeline/jp/tests/test_lean.py`, `pipeline/jp/tests/test_lean_cases.py`
- Plan slice: add to the lean result, in both languages: a list of parts per page (id, page, box as fractions of the page, a name, a pair flag), a part id on each item, a sheet-level list of unread pages with a reason, and an optional source file name per reread page (PIN-5, PIN-31). Every new field is optional, because the 12 committed keys and saved sheets hold none. Refuse an item that names a missing part, a part with no box, a box outside the page, and more than 8 parts on a page. Fewer than 3 parts is valid. Put the parts text in the contract message before its last sentences, because `test_sheet_eval.py` pins how the message ends. Add shared cases, one of them a sheet with no parts. `parts.test.js` covers End state 1.
- Done when: `node --test firebase/sheet_functions/parts.test.js`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.2: Four new hidden sheets
- Files: `pipeline/jp/tests/fixtures/sheets/hidden-2/`, `pipeline/jp/tests/fixtures/sheets/hidden-2/true_boxes.json`, `pipeline/jp/tests/test_hidden_sheets.py`
- Plan slice: write 4 made-up study sheets in `hidden-2/`, in the style of the 12 that exist (PIN-8). Each has its own folder with `gold.json`, `notes.md`, `sheet.html` and `sheet.pdf`, and `sheet.png` where it imitates a photo. At least 3 of them hold a table with marked cells and more than one label column. Use no text from a real book or a real learner. Write each part's true box in `true_boxes.json`. Keep the folder nested for good, so the loaders for the 12 sheets never see it. The new test validates each key against the contract, checks each box, and checks the marked table rule. Put no advice on the prompt in `notes.md`.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_hidden_sheets.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: [1.1]
- target repo: superproject

### Task 1.3: The test tool scores boxes and protects the final run
- Files: `pipeline/jp/sheet_eval.py`, `pipeline/jp/tests/test_sheet_eval.py`, `pipeline/jp/tests/test_sheet_parts.py`, `pipeline/jp/tests/conftest.py`, `pipeline/jp/tests/fixtures/sheets/true_boxes.json`, `pipeline/jp/tests/fixtures/sheets/README.md`, `test/sheet_upload_test.dart`
- Plan slice: make these changes in this order.
  (a) No test can pay (PIN-22). Rewrite `test_run_final_refuses_when_the_report_exists` to use a temp folder and a `run` that fails if called. Under pytest, block the provider key and the network. `run --final` needs an explicit confirm flag.
  (b) Three groups: 8 practice, 4 old hidden, 4 deciding (PIN-16). `run --tune` reads the practice group only. Only the deciding group sets the bar. The bars stay 0.85, 0.90, 0.05 and 0.90.
  (c) Placement is a separate function and a separate report block (PIN-7). Write the true boxes of the 12 sheets in `true_boxes.json` and edit no `gold.json`. Change no existing score, and add no key to the pooled numbers.
  (d) The final run saves each extraction before its judge call, and each sheet when it ends. Each saved output holds the run id and the prompt, contract, key and extractor hashes. Only a full match counts as saved (PIN-27). A restart reads only the sheets with no good read (PIN-23). Add an offline `rescore`. Before the first call, stop if the remaining budget does not cover the run.
  (e) `FX/eval_run.json` records the run: start time, hashes, and attempts and output hash per sheet. `check` fails when a sheet has a second good read, or when any hash differs.
  (f) `check` accepts a changed prompt only for today's committed report, pinned by the sha256 of its bytes, while the switch is off (PIN-28). That report can only be a miss.
  (g) Run the committed-report tests on three made-up folders with the switch off: old miss, new miss and new pass (PIN-29). No test asserts which state is committed.
  (h) In `test/sheet_upload_test.dart`, change only the switch test: a switch that is on means a pass. Task 4.1 adds the strict rule.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_sheet_parts.py pipeline/jp/tests/test_sheet_eval.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: [1.1, 1.2]
- target repo: superproject

### Task 1.4: The server keeps good pages and reads one page again
- Files: `firebase/sheet_functions/extract.js`, `firebase/sheet_functions/index.js`, `firebase/sheet_functions/config.js`, `firebase/sheet_functions/reread.js`, `firebase/sheet_functions/pictures.js`, `firebase/sheet_functions/extract.test.js`, `firebase/sheet_functions/pages.test.js`, `firebase/sheet_functions/reread.test.js`, `firebase/sheet_functions/pictures.test.js`, `firebase/sheet_functions/fixtures/reread_page.json`, `docs/deploy.md`
- Plan slice: first, one file or page that the server cannot read goes in the unread list with its reason, and the other pages continue (PIN-5). A sheet with no readable page still fails. Write progress to the material document when each of the three wait stages starts (PIN-10). A failed progress write never fails the sheet.
  Then add the callable `rereadSheetPage` in `reread.js`, with its own timeout and memory as `skills.js` has:
  - The client uploads the new file under `retakes/` in the sheet folder, with a unique name per attempt. `pageFiles` ignores subfolders, so page numbers do not move.
  - The callable checks the owner, status `review`, an unread page number, a base name inside `retakes/`, the file type and size, and the count. It accepts a PDF with one page only.
  - The count is one document per sheet under `users/{uid}/jp_usage/`, where the rules refuse client writes (PIN-18). Reserve a retake in a transaction. Give it back on a server fault (PIN-17). The reread has a deadline inside its timeout, and a reservation expires (PIN-32). It never touches the monthly count (PIN-6).
  - The result is one file per reread page (PIN-26). It holds one record. Every page number in it is the real page, and each part id holds the page number (PIN-30). Validate it before the save.
  - The server never rewrites `lean.json` and never changes the status.
  `pictures.js` uses a retake file only when the saved result names it for that page (PIN-31). Commit `reread_page.json` as the shared example that Task 3.1's test also reads. Add any new usage field to `docs/deploy.md`.
- Done when: `node --test firebase/sheet_functions/pages.test.js firebase/sheet_functions/reread.test.js`
- requiresTest: true
- requiresPackaging: false
- deps: [1.1]
- target repo: superproject

### Task 1.5: The flow in the design doc and the process diagram
- Files: `docs/design/lessons-and-learning-tree.md`, `docs/opm-sheet-extraction.md`, `docs/opm-sheet-extraction.gen.js`, `docs/opm-sheet-extraction.drawio`
- Plan slice: in the design doc, add a section for the upload flow beside "Adding a sheet: the wait (#562)". Copy every text and rule of **Accepted screens** in this plan, word for word (PIN-3). Include the line "Pages, Crop, Read, Check, Save". Add the retake, the draft and the unread page to the process document and its generator, then run `node docs/opm-sheet-extraction.gen.js`. Name `firebase/sheet_functions/config.js` as the source of the page cap and the monthly limit. Say that upload is still off.
- Done when: `grep -q "Pages, Crop, Read, Check, Save" docs/design/lessons-and-learning-tree.md && grep -q "retake" docs/opm-sheet-extraction.md && echo FLOW_DOC_OK`
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Repair the reading, then test it one time

### Task 2.1: Repair the prompt on the practice sheets
- Files: `firebase/sheet_functions/prompt.md`
- Plan slice: repair the label column rule for marked cells, and make the prompt ask for good parts and boxes (PIN-5, PIN-8, A2). Measure with `run --tune` only, and report the scores of each practice run. The worker and its auditors never open `hidden-2/`, the 4 old hidden folders or `eval_outputs/`, and no finding cites them (PIN-24). Keep the sentence that `extract.test.js` pins in both `prompt.md` and `count_prompt.md`. Leave enough budget for the final run.
- Done when: `pipeline/.venv/Scripts/python pipeline/jp/sheet_eval.py check pipeline/jp/tests/fixtures/sheets/eval_report.json`
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2.2: The one final run
- Files: `pipeline/jp/tests/fixtures/sheets/eval_report.json`, `pipeline/jp/tests/fixtures/sheets/eval_run.json`, `pipeline/jp/tests/fixtures/sheets/eval_outputs/`
- Plan slice: run the final test one time over the 16 sheets, and commit the report, the run record and the outputs, pass or miss (PIN-8). If the run stops partway, continue it. A fix round can rescore saved outputs offline. It never reads a sheet again after a good read, and it never edits the prompt or a key (PIN-23). Report the four bar scores and the placement score. The Lead shows them to the operator before Phase 3.
- Done when: `pipeline/.venv/Scripts/python pipeline/jp/sheet_eval.py check pipeline/jp/tests/fixtures/sheets/eval_report.json`
- requiresTest: false
- requiresPackaging: false
- deps: [2.1]
- target repo: superproject

## Phase 3 — The screens

### Task 3.1: Upload data, the draft and the step strip
- Files: `lib/quiet_room/sheets/sheet_upload.dart`, `lib/quiet_room/sheets/sheet_draft.dart`, `lib/quiet_room/sheets/sheet_steps.dart`, `lib/quiet_room/lessons/lesson_model.dart`, `pubspec.yaml`, `pubspec.lock`, `ios/Runner/Info.plist`, `test/sheet_draft_test.dart`, `test/sheet_upload_test.dart`
- Plan slice: parse parts, unread pages and page sources. Save the learner's fixes to `users/{uid}/sheets/{id}/draft.json`, and load them when the review opens (PIN-25). Add the client side of a retake: upload to `retakes/`, call `rereadSheetPage` with a timeout, and read the page result. The merge replaces only that page's items and parts in the existing record. It takes the page off the unread list, writes the page source, and keeps every fix on other pages (PIN-26, PIN-30). Test the merge with `firebase/sheet_functions/fixtures/reread_page.json`, and test fix, then retake, then reopen. Add the step strip widget, the accepted format check with its messages (PIN-14), and `pdfrx` (PIN-11). Name study sheets in the two iPhone permission texts, and keep the uses they name today (PIN-19).
- Done when: `/c/src/flutter/bin/flutter test test/sheet_draft_test.dart test/sheet_upload_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.2: The Pages and Crop screens (#569)
- Files: `lib/quiet_room/sheets/sheet_pages_page.dart`, `lib/quiet_room/sheets/sheet_crop_page.dart`, `test/sheet_pages_test.dart`, `test/sheet_crop_test.dart`, `tool/standards_counts.txt`
- Plan slice: build both screens as the design doc section from Task 1.5 says (PIN-3). Pages takes a photo, pictures and a PDF, and shows the format error. Nothing uploads until the learner finishes Crop. Crop works on pictures only, with Turn and Whole page. The same Crop screen takes one page for a retake (PIN-13). Change a standards count only if this task changes the code it counts.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_pages_test.dart test/sheet_crop_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3.1]
- target repo: superproject

### Task 3.3: Review by page, and the failed page (#570, #571)
- Files: `lib/quiet_room/sheets/sheet_review_widget.dart`, `test/sheet_review_test.dart`, `test/sheet_page_review_test.dart`, `test/sheet_failed_page_test.dart`, `test/goal_linking_test.dart`, `test/sheet_goal_picker_test.dart`, `tool/standards_counts.txt`
- Plan slice: build the Check screens as the design doc says (PIN-3). Show one page at a time, its picture, and its items under it. One constant picks tap on a part or the plain list under the picture (PIN-34, PIN-7). Set it from the placement block in `FX/eval_report.json`, and test that on means a placement pass. A missing score means the plain list. A sheet with no parts shows today's list. Show Check this pair on a flagged part and where app code finds the English order in doubt (PIN-5). The failed page shows the real reason and three choices, and its retake opens Crop for a picture (PIN-13). After 2 retakes, follow A5. Looks right writes the merged result, removes the draft and closes the sheet (PIN-9). New constructor parameters are optional. Keep the widget keys `sheet-review-looks-right` and `sheets-check`.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_page_review_test.dart test/sheet_failed_page_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3.1, 3.2]
- target repo: superproject

### Task 3.4: The wait, and the links between screens (#562, #569)
- Files: `lib/quiet_room/sheets/sheet_job_widget.dart`, `test/sheet_wait_test.dart`, `test/sheet_upload_test.dart`, `test/sheet_goal_picker_test.dart`, `test/onboarding_flow_test.dart`, `test/library_lessons_test.dart`, `tool/standards_counts.txt`
- Plan slice: show the seed to sapling loop and the three lines, and set each line from the server's progress (PIN-2, PIN-10). With Reduce Motion on, nothing moves. If a sheet has no progress field, show the first line as current. Link Pages, Crop, Read, Check and Save, with the step strip on each. Update the listed tests that drive the old one-tap upload. Keep each assertion that still holds.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_wait_test.dart test/sheet_upload_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3.2, 3.3]
- target repo: superproject

## Phase 4 — The switch

### Task 4.1: Turn upload on only after a pass
- Files: `lib/quiet_room/onboarding/material_step.dart`, `pipeline/jp/tests/test_upload_switch.py`, `docs/runbooks/course-material-upload.md`, `docs/design/lessons-and-learning-tree.md`, `docs/opm-sheet-extraction.md`
- Plan slice: if the committed report says `pass`, set `kSheetUploadReady` to true. If it says `miss`, leave it false and do not edit `material_step.dart` (PIN-4). The new test checks that the report covers the 4 deciding sheets, that it records placement, and that the switch is on exactly when the bar is `pass`. Update the status lines in the three docs to the result.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_upload_switch.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- One phone pass: add a sheet with the camera, add a PDF from Downloads, crop, leave during the wait, fix an item, retake a failed page, then Looks right · why deferred: widget tests have no camera, no file picker and no real server · runner: the operator, on a phone build after Phase 4 and the server deploy, before the PR merges.
- Deploy of the sheet functions · why deferred: the web deploy ships hosting only, and a deploy changes the live server · runner: the Lead, by hand, on the operator's word, before the phone build.
- App builds with `pdfrx` on Android, iPhone and web · why deferred: TRIAL-3 proved only that the package resolves · runner: the CI build workflows, on the PR.

## Notes / conscious deviations

- The second verifier pass found 8 faults. This plan holds a fix for each (PIN-22 and PIN-27 to PIN-34). No third pass checked those fixes. `/red-team` tests them.
- Phase 3 is one chain, because each screen opens the next one.
- If Phase 2 holds and relaunches, drop Task 2.1 or Task 2.2 from the relaunch once it is merged, so the paid run never starts again.
- On a miss, Phase 3 and Phase 4 still land, with upload off.

## Open decisions

None.
