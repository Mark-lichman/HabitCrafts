# Upload a sheet in the app, extract it with the lean contract, and link it to a goal (Japanese)

Plan 2 of 2. The roadmap is `docs/roadmaps/2026-12-16-lessons-tree-and-sheet-upload.md`. Plan 1,
`docs/plans/2026-12-16-lessons-and-learning-tree.md`, lands first. Tracks issue #329.

**Evidence consumed** (one row per linked artifact):
- `docs/opm-sheet-extraction.md` (SD Sheet Adding, SD1 Sheet Extracting, SD3 Extraction Evaluating, SD5 Goal Linking, the extraction test, Q13 to Q19), as plan 1 Task 1 lands it · read in the `plan/sheet-extraction-opm` worktree
- Extraction test 2026-12-16 (plan 1, TRIAL-1) · read, results in the OPM's "Extraction test, 2026-12-16" section
- `pipeline/jp/lab/` (the A3 prompt scored 0.99 on held-out lessons) at `d7d4e3b`, on the unmerged branch `exp/extraction-lab` · read. Task 2 copies the prompt into the repo
- Issue #329 · read (title and state). Issue #426 question 4 · read
- Code survey at `2c79e06`, on plan 1's line (unchanged to `23b256b` for these files): `firebase/firebase.json`, `firebase/storage.rules`, `firebase/firestore.rules` (`jpOwner`, `jp_materials`), `firebase/custom_cloud_functions/delete_all_user_data.js`, `firebase/speech_functions/`, `lib/quiet_room/materials.dart`, `.github/workflows/ci.yml` · read
- Lessons `live-storage-ruleset-d3a07e98-has-no-committed-copy`, `a-goal-save-replaces-the-whole-document-so-an-older-build-drops-fields-a-later-build-adds`, `hypothesis-a-new-rules-test-file-that-loads-the-storage-ruleset-races-course-rules-under-parallel-node-test`, `seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them` · read
- Design canvas "HabitCrafts Lessons and Daily Practice", boards LTSheets (goal gap, Add a sheet) and R3Changes (the lean contract table) · read
- Design canvas boards LTHome, LTSheets and LTItem, compared with the phone on 2026-12-18 · read
- The same boards redrawn as a tree on 2026-12-19 (canvas version 1797739195-b46c, boards LTStages, LTSheets, LTItem, LTHome; D21) · read
- `lib/quiet_room/onboarding/material_step.dart` (`kSheetUploadReady`) and `test/quest_log_test.dart` at `23b256b` · read
- Red team 2026-12-18 of this plan (`docs/red-team/2026-12-18-sheet-upload-and-extraction.md`) · read
- Phone test of plan 1, build 1.9.0-lessons (versionCode 70), 2026-12-18, and issues #425, #484 to #494 · read
- The sheet test set, `pipeline/jp/tests/fixtures/sheets/` (12 original sheets with lean answer keys, written 2026-12-18 by four research agents) and each sheet's `notes.md` · read
- `pipeline/jp/lab/program.py` (the A3 prompt and the `JudgePage` judge) at `d7d4e3b` · read

**Trials run**
- TRIAL-2 · settled · 2026-12-18 · All 12 answer keys, each one sheet record wrapped as `{"sheets": [key]}`, pass `lean.errors()` and `lean.warnings()` at `origin/main` `23b256b`. `lean.build()` on `gram-01-te-form-chart` gives the 行って table try the choices "★ exception 行く → 行って" and "to go", drawn from the Ending, Rule and Meaning cells of the same row, so the try gives its answer away. On `jlpt-01-n5-kanji` it gives the kanji 日 the romaji "nichi・jitsu／hi・ka", because one `kana` field holds every reading.
- Plan 1's TRIAL-1 is reused for the contract's cost and table results.

## Context — the gap / problem

- A learner cannot add a sheet in the app. "Add your study sheet" shows a next-update sheet and uploads nothing, because `kSheetUploadReady` is false (verified: `lib/quiet_room/onboarding/material_step.dart` at `23b256b`).
- `users/{uid}/jp_materials/{id}` already names a later `sheet` kind (verified: `lib/quiet_room/materials.dart` header at `2c79e06`).
- Storage already gives the owner read and write under `users/{uid}/` and nobody else (verified: `firebase/storage.rules` at `2c79e06`).
- Account delete already removes `users/{uid}/` in Storage and every subcollection of `users/{uid}` (verified: `delete_all_user_data.js` at `2c79e06`).
- Cloud functions are Node codebases listed in `firebase/firebase.json`. CI installs each codebase by name and runs `node --test` on the speech tests (verified: `firebase/firebase.json` and `.github/workflows/ci.yml` at `2c79e06`).
- The lean contract extracts 8 test pages for $0.15, with table marks right 143 of 143 and readings complete 33 of 33 (verified: OPM "Extraction test, 2026-12-16").
- A goal save replaces the whole goal document, so an older build drops any key a newer build adds (verified: lesson `a-goal-save-replaces-the-whole-document...`).
- Goal skills should come from uploaded sheets. A new upload offers to connect to a goal. A goal with no sheet shows as a gap (user, 2026-12-16).
- A sheet with no pictures gets text tries in plan 1. When the sheet itself has a picture, the extraction crops it, and the server counts the cost (user, 2026-12-18, red team). Generated pictures are deferred.
- Voices by role (staff, you, man or woman voice) render once per line and cache (user, 2026-12-16, Round 3).
- The plan 1 phone test found six bugs, three design gaps against the canvas and the leftover Week rows. Mark asked to fix them in this plan (user, 2026-12-18 · verified: issues #425, #484 to #494).
- The A3 prompt and its judge were tuned and scored on Minna slides only. The prompt names Minna no Nihongo and writes words and grammar, not lean records (verified: `pipeline/jp/lab/program.py` at `d7d4e3b`).
- Twelve sheets in other formats show the lean contract cannot hold corrections, romaji-only text, picture-only cues, kanji on and kun readings, counter sound changes, verb class, tip boxes, or tables with more than one label column (verified: the test set's `notes.md` files, TRIAL-2).
- Mark ruled to grow the contract in this plan, keep A3's picture rule, commit the test set, and gate upload on an eval bar (user, 2026-12-18).

## Pivotal constraints

- Everything in plan 1's Pivotal constraints holds.
- Uploaded material stays under `users/{uid}/`. Nothing goes to a path that every signed-in user can read.
- Model and voice calls run server side. No API key ships in the app.
- Cost: extraction stops at a per-account monthly cap. Extraction, picture crops and voices each add to the usage count. Only the server writes it.
- Goal links live on the sheet's material document, never on the goal document.
- Mari's sheets are test samples with her permission. Mark clears them before a store release.

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Extraction contract | The lean contract from plan 1 (D16), run by a cloud function. Code builds every try. | (user) 2026-12-16, after TRIAL-1 | PIN-1→guardrail ‡ |
| D2 | Model and prompt | The function reads the model from `config.js` (Task 2) and the prompt from `prompt.md` (Task 16), both in `firebase/sheet_functions`. Task 16 writes the prompt from the lab's A3 rules at `d7d4e3b`, with Minna named nowhere, for the contract as Task 15 lands it, and tunes it until the eval bar passes. The lab branch stays unmerged. The plan names no model id. | (operator-ratified 2026-12-18, red team) · (user) 2026-12-18, test set | PIN-2→slice (T2, T16) |
| D3 | Review before use | The learner sees the found items and the lesson cut before Looks right. Nothing joins practice before that. | OPM SD Sheet Adding | PIN-3→end-state |
| D4 | Goal linking | After Looks right, offer the learner's goals. The chosen goal ids sit on the sheet's material document. A goal with no linked sheet stays a gap on Your tree. | (user) 2026-12-16 · (verified: goal full-replace lesson) | PIN-4→end-state |
| D5 | Sheet pictures | When the sheet has a picture for an item, the extraction records its place in the item's `picture` field, and after Looks right Task 7 crops it and caches it per item under the sheet. Always on. Each crop adds to the usage count. No picture generation in this plan. | (operator-ratified 2026-12-18, red team) | PIN-5→slice (T7) |
| D6 | Role voices | Azure neural voices by role, rendered once per line per role voice, plus a slow copy, after Looks right, so removed items cost nothing, and cached under the sheet in Storage, with a slow copy. | (user) 2026-12-16, round 2 voices · trigger (operator-ratified 2026-12-18, red team) | PIN-6→slice (T6) |
| D7 | Library and #426 | Add a sheet on Your tree opens the upload. This answers #426 question 4. | (user) 2026-12-16 | PIN-7→slice (T4) |
| D8 | Where things live | The upload and its results sit in Storage under `users/{uid}/sheets/{id}/`. The job state sits on `users/{uid}/jp_materials/{id}` with kind `sheet`. The usage count sits on `users/{uid}/jp_usage/{month}`, server-written only. | [assumed: reuse the owner paths and the delete cascade — if wrong: a new collection needs its own rules and cascade test] | PIN-8→slice (T1) |
| D9 | Function home | A new Node codebase `firebase/sheet_functions`, listed in `firebase/firebase.json` and in both CI function steps. | (verified: `firebase/firebase.json` at `2c79e06`) | PIN-9→slice (T2) |
| D11 | Plan 1 fit and finish | Fix the phone test's issues in their own phase before ship: #425, #484 to #494. Home, Your tree and the item page follow boards LTHome, LTSheets and LTItem. | (user) 2026-12-18 | PIN-11→slice (T9 to T14) |
| D10 | One validator, two languages | The Node function validates with a port of plan 1's `lean.py` rules. One shared case file binds them, and both test suites run it. | drift-guard rule 5 | PIN-10→guardrail |
| D12 | Onboarding upload | "Add your study sheet" in onboarding opens the same upload flow. Task 3 sets `kSheetUploadReady` to true. | (operator-ratified 2026-12-18, red team) | PIN-12→slice (T3) |
| D13 | Contract v2 | Task 15 grows the lean contract with optional fields, so every v1 record stays valid. Item: `from` (`page`, the default, or `romaji` or `picture`: where its Japanese came from), `class` (`u-verb`, `ru-verb`, `irregular`, `i-adj`, `na-adj`), `on` and `kun` (reading lists for a `kanji` item, whose `kana` holds one reading), `strokes`, `variants` (sound changes such as ぽん and ぼん), `parent` (the surface of the kanji or counter it belongs to) and `picture` (`{page, box}`: the page number and the box as fractions of the page, where the sheet prints its picture). Item kana also allows △, ！ and 、. Example: `from`, and `wrong` with `why` (a corrected sentence). Pattern: `keys`, the alternatives beside `key` (て and で). Table: `labelCols` and `labelRows` (default 1), a reason as an optional third element of a `marked` entry, and readings in braces inside cells. Sheet: `notes`, the tip boxes. Builders: a table try's prompt joins every label cell of its row and column, and it takes its choices from the marked cell's own column only. A `kanji` item gets a meaning pick and a reading pick (try kind `pickReading`) and no say try. A correction gets a pick between the right and the wrong sentence (try kind `pickCorrection`). Both new kinds play no voice and show their own heading. A pattern try accepts any of `key` and `keys`. A contrast-meanings field stays a follow-up plan. | (user) 2026-12-18, test set, superseding the red team's freeze · TRIAL-2 | PIN-13→slice (T15), guardrail |
| D17 | Picture-only cues | A3's rule holds: for a picture with no Japanese, the model writes the Japanese the picture cues at the sheet's level, with `from: picture`. The review screen marks every `picture` and `romaji` item for the learner to check before Looks right. | (user) 2026-12-18 | PIN-17→slice (T4, T16) |
| D18 | The test set | The 12 sheets and their answer keys sit in `pipeline/jp/tests/fixtures/sheets/`. Task 16 moves the keys to contract v2. Mark's own sheets stay out of git. | (user) 2026-12-18 | PIN-18→slice (T16) |
| D19 | Eval and release bar | Task 16 scores an extraction against the answer keys and runs a judge from a different vendor than the extractor. The judge names no course, grades lean records, and knows these rules: a blank, a struck wrong sentence, a heading and a homework line are not content. A faithful kana for printed romaji is right. A `picture` item is right if the picture cues it at the sheet's level. Upload ships when the committed eval report meets the bar on the held-out sheets: item recall 0.85, item precision 0.90, judge wrong at most 0.05, marked cells 0.90, each pooled over the held-out sheets. Four sheets are held out, one per family: `tutor-02-class-handout`, `jlpt-02-counters`, `talk-03-jikoshoukai`, `gram-03-adjectives-blog`. Tuning never reads their keys or results. The live run uses the extractor in `config.js`, a judge model from another vendor named in `sheet_eval.py`, the key in `~/.secrets/openrouter.key` or `OPENROUTER_API_KEY`, and stops at $10. | (user) 2026-12-18, bar values confirmed the same day · held-out set, live run and $10 cap (operator-ratified 2026-12-18, red team round 2) | PIN-19→end-state |
| D20 | An eval miss | If the final eval misses the bar, Phase 1 lands with the report as it is, upload stays off (`kSheetUploadReady` false, both entries keep the next-update sheet), and phases 2 to 6 continue. A later run that passes the bar turns upload on. | (user) 2026-12-18, before an away day | PIN-20→slice (T3, T16) |
| D21 | The tree, not the flower | The boards now draw each item as a tree: Seed, Sapling (Learning, four leaves), Young tree (Left Learning, gold ring), Fruit (In checks, one fruit per check) and Full tree (Mastered, roots). Your tree draws the goal as the crown, each sheet as a limb on one trunk, and each lesson as a leaf cluster on a twig that fills by ticks. On-screen "garden", "petal", "bud" and "blossom" give way to these words. `ItemStage` keeps its values, so stored data and the mastery rules do not change. | (user) 2026-12-19 | PIN-11→slice (T11, T13, T14) |
| D14 | Progress tab (#491) | The Progress page is titled Progress. It keeps Core skills, Study record and the goal list, because a later plan redesigns Progress and the goal list is the only list of paused, dropped and done goals. | (operator-ratified 2026-12-18, red team) | PIN-14→slice (T14) |
| D15 | What studied counts (#488) | "Studied" counts items past Seed, met in a lesson or practice, by the same rule Your tree's stage counts use. | (operator-ratified 2026-12-18, red team) | PIN-15→slice (T14) |
| D16 | Function tests | Logic files take their clients as parameters. Tests pass fakes and import no npm package, as `speech_functions` does, so CI's function test job needs no install. | (operator-ratified 2026-12-18, red team) | PIN-16→slice (T2) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Contract v2 holds what the 12 test sheets teach, and real sheets add no new shape | TRIAL-1, TRIAL-2, the test set's notes | more review edits per sheet | End state 14 and backstop row 1 |
| A2 | Azure neural voices fit the free tier at early use | round 2 voices note | voice cost | backstop row 2 |
| A3 | The model finds and crops the sheet's pictures with usable bounds | TRIAL-1 found pictures on the test pages | text tries instead of pictures | End state 7 and backstop row 3 |
| A4 | The live Storage ruleset still matches `firebase/storage.rules` | lesson `live-storage-ruleset-d3a07e98...` | a deploy changes live rules by surprise | backstop row 4 |

## Non-goals / deferred

- Subjects other than Japanese.
- Editing extracted items beyond the review screen's fix and remove.
- Sharing sheets between accounts.
- Generated pictures for items the sheet has no picture for (D5).
- A contrast-meanings field in the lean contract (D13).
- Exercises and their accepted answers as records. An answer-key sentence enters as an example.
- Tries built from `notes`, `variants`, `parent` and `strokes`. The fields are stored and shown on the review screen.

## New domain terms · Recommended ADRs

- Terms: Sheet upload, Extraction job, Review screen, Goal gap, Role voice, Sheet picture.
- ADR recommended: "Extraction returns the lean contract; code builds the tries".

## Commander's Intent

- **Purpose:** a learner adds their own sheet in the app, sees it become lessons on Your tree, and can link it to a goal.
- **Method:** upload to the account's own Storage path; a cloud function extracts with the lean contract and validates; the learner reviews and confirms; plan 1's lesson building cuts the lessons; the learner links the sheet to a goal; voices render once after Looks right, and the sheet's own pictures are cropped, and both cache.
- **Mechanism latitude:** the function trigger, the job's status fields, the review screen's layout, the voice file format and the crop method are implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** the lean contract is the only extraction output (PIN-1) · the two validators agree on every shared case (PIN-10) · no key in the app · owner-only paths · a per-account extraction cap and a usage count that only the server writes · the contract as Task 15 lands it (PIN-13) · nothing joins practice before Looks right.
- **End state:**
  1. Only the owner reads or writes an uploaded sheet and its material document. The owner changes the material's status only from review to ready. No client writes the usage count. A deleted account leaves none of them · check: `npm --prefix firebase/rules-tests test`.
  2. The extraction function returns valid lean records for the fixture pages, rejects malformed output, reads no page past the page cap and stops at the usage cap · check: `node --test firebase/sheet_functions/extract.test.js`.
  3. The Node and Python validators agree on every shared case · check: `node --test firebase/sheet_functions/lean.test.js && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean_cases.py -q`.
  4. Nothing from a new sheet reaches practice before Looks right (PIN-3) · check: `/c/src/flutter/bin/flutter test test/sheet_review_test.dart`.
  5. After Looks right, the goal offer stores the link on the sheet, and Your tree shows the sheet under that goal with no gap (PIN-4) · check: `/c/src/flutter/bin/flutter test test/goal_linking_test.dart`.
  6. Each example line has a cached role voice and a slow copy, and each render adds to the usage count · check: `node --test firebase/sheet_functions/voices.test.js`.
  7. A sheet picture is cropped and cached per item, and each crop adds to the usage count · check: `node --test firebase/sheet_functions/pictures.test.js`.
  8. Every CI job passes on the final PR · gate: `.github/workflows/ci.yml`.
  9. The plan 1 phone test issues are fixed: picture choices carry a label before the answer, the feedback panel scrolls into view, the Week rows are gone, a full format shows no +1, the item page names one stage, one format order holds everywhere, pills read no bare percent, and the counts agree (PIN-11) · check: `/c/src/flutter/bin/flutter test test/lesson_session_fit_test.dart test/library_week_rows_test.dart test/practice_gain_line_test.dart test/item_page_board_test.dart test/tree_board_test.dart test/garden_counts_test.dart test/lesson_end_test.dart test/your_tree_test.dart test/core_skills_test.dart test/quiet_room_today_tonight_test.dart`.
  10. Home, Your tree and the item page carry every board element the Task 11, 13 and 14 slices list · check: `/c/src/flutter/bin/flutter test test/item_page_board_test.dart test/tree_board_test.dart test/home_board_test.dart`.
  11. The three screens look like boards LTHome, LTSheets and LTItem (drawing, spacing and color) · HARD at audit_sha: a seat compares screenshots with the boards, because no committed test decides visual likeness.
  12. Onboarding's "Add your study sheet" opens the upload when the eval passed, and the next-update sheet when it missed (PIN-12, D20) · check: `/c/src/flutter/bin/flutter test test/sheet_upload_test.dart`.
  13. Contract v2 validates in both languages, and both builders take a table try's choices from its column only, give a `kanji` item no say try, and give a correction a pick (PIN-13) · check: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q && /c/src/flutter/bin/flutter test test/lesson_builder_test.dart test/lean_fixture_test.dart`.
  14. The committed eval report meets the bar on the four held-out sheets, or records a miss while upload stays off, and its prompt and key hashes match the committed files (PIN-19, D20) · check: `pipeline/.venv/Scripts/python pipeline/jp/sheet_eval.py check pipeline/jp/tests/fixtures/sheets/eval_report.json`.
  15. After Looks right, the sheet's lessons appear under the sheet on Your tree (PIN-3) · check: `/c/src/flutter/bin/flutter test test/sheet_review_test.dart`.
  16. Add a sheet on Your tree opens the upload when the eval passed (PIN-7, D20) · check: `/c/src/flutter/bin/flutter test test/your_tree_test.dart`.

## Build order (for /war)

Phase 1 (rules and extraction) → Phase 2 (upload and review in the app) → Phase 3 (goal linking) → Phase 4 (voices and pictures) → Phase 5 (plan 1 fit and finish) → Phase 6 (ship).

## Phase 1 — Rules and extraction

### Task 1: Rules for sheets and usage
- Files: `firebase/firestore.rules`, `firebase/rules-tests/sheet_rules.test.js`, `firebase/rules-tests/delete_cascade.test.js`
- Plan slice: add `users/{uid}/jp_usage/{month}` with read by `jpOwner(uid)` and no client write (PIN-8). Test that the owner reads and writes `users/{uid}/sheets/` in Storage and a `sheet` material, that another account cannot, and that the cascade removes all three. The Storage half of the cascade test is new: it uploads under `users/{uid}/sheets/` in the Storage emulator, then deletes the account. Add a rule that lets the owner change a `sheet` material's `status` only from `review` to `ready`, and test it. `storage.rules` needs no change. If it does, diff it against the console first. If the Storage emulator's default bucket does not resolve, list the config change. The test polls Storage and Firestore separately until both are empty. The rules tests need `npm ci --prefix firebase/rules-tests` and Java 21 first.
- Done when: `npm --prefix firebase/rules-tests test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: The extraction function and the shared cases
- Files: `firebase/sheet_functions/package.json`, `firebase/sheet_functions/index.js`, `firebase/sheet_functions/config.js`, `firebase/sheet_functions/extract.js`, `firebase/sheet_functions/extract.test.js`, `firebase/sheet_functions/lean.js`, `firebase/sheet_functions/lean.test.js`, `firebase/sheet_functions/fixtures/`, `pipeline/jp/tests/fixtures/lean_cases.json`, `pipeline/jp/tests/test_lean_cases.py`, `firebase/firebase.json`, `.github/workflows/ci.yml`
- Plan slice: a new codebase (PIN-9). On a finished upload under `users/{uid}/sheets/`, read the pages, call the model named in `config.js` with `prompt.md` and the lean contract as Task 15 lands it (PIN-2, PIN-13), validate with `lean.js`, and write the results. `prompt.md` belongs to Task 16: `extract.js` reads it by path, and tests pass a fake prompt. Count usage and stop at the cap from `config.js`. Read no page past the page cap in `config.js`, record `cutPages` on the material when it cuts, and test both. The model reads the PDF pages or pictures directly, so the function needs no page renderer. The function reads its provider key from a Firebase secret. Port `lean.py`'s v2 rules, with the helpers they call, to `lean.js`, and bind them with `lean_cases.json`, which both test suites read (PIN-10). Logic files take their Firestore, Storage and model clients as parameters, and tests pass fakes and import no npm package (PIN-16). Add the codebase to `firebase/firebase.json`, the CI install loop, and the CI function tests step as `node --test firebase/sheet_functions/*.test.js`. `index.js` loads an explicit list of trigger modules, never `*.test.js`.
  The contract the app tasks read: the records sit at `users/{uid}/sheets/{id}/lean.json`. The material's `status` field moves through `extracting`, `review`, `failed` (server-written) and `ready` (written by the app at Looks right). Goal links sit in the material's `goalIds` list.
- Done when: `node --test firebase/sheet_functions/*.test.js && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean_cases.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: [15]
- target repo: superproject

### Task 15: Contract v2
- Files: `pipeline/jp/lean.py`, `pipeline/jp/tests/test_lean.py`, `lib/quiet_room/lessons/lesson_model.dart`, `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/lesson_tries.dart`, `lib/quiet_room/lessons/lesson_session_widget.dart`, `test/lesson_builder_test.dart`, `test/lean_fixture_test.dart`, `test/lesson_try_kinds_test.dart`, `docs/opm-sheet-extraction.md`
- Plan slice: add the D13 fields to the contract, all optional, so every v1 record stays valid (PIN-13). `errors()` checks each new field's type and values, allows △, ！ and 、 in item kana, accepts a `marked` entry of two or three elements (the third a non-empty string), checks braces in table cells as it checks example ruby, and checks a `kanji` item's `kana` is one of its `on` or `kun` readings after a katakana-to-hiragana fold. `lesson_model.dart` parses every new field: sheet `notes`, item `from`, `class`, `on`, `kun`, `strokes`, `variants`, `parent` and `picture`, example `from`, `wrong` and `why`, pattern `keys`, table `labelCols`, `labelRows` and mark reasons. Both builders give a table try a prompt of every label cell of its row and column, and choices from the marked cell's own column, skipping `labelRows` and `labelCols` and comparing cells without their braces. A `kanji` item gets a meaning pick and a `pickReading` try among its `on` and `kun` readings, and no say try. An example with `wrong` gets a `pickCorrection` try between its text and its wrong sentence. Add both try kinds to `TryKind`, with no voice and their own heading in the session. Test on the made-up course with a three-label-column table, a kanji item and a correction added, and test that the session renders both new kinds. Rewrite the contract section of the OPM doc to point at the `lean.py` module docstring for the fields and their values, and restate no field name or value there (drift-guard rule 8, de-mirror).
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q && /c/src/flutter/bin/flutter test test/lesson_builder_test.dart test/lean_fixture_test.dart test/lesson_try_kinds_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 16: The prompt, the judge and the eval
- Files: `firebase/sheet_functions/prompt.md`, `pipeline/jp/sheet_eval.py`, `pipeline/jp/tests/test_sheet_eval.py`, `pipeline/jp/tests/fixtures/sheets/`
- Plan slice: write `prompt.md` from the lab's A3 rules at `d7d4e3b` for contract v2, naming no course, and keep A3's picture rule with `from: picture` (PIN-2, PIN-17). Move the 12 answer keys to v2: `from`, `class`, `on` and `kun`, `wrong` and `why`, `labelCols`, `picture`, `notes` where each sheet shows them (PIN-18). A key stays one sheet record, and validation and scoring wrap it as `{"sheets": [key]}`. `sheet_eval.py` scores an extraction against a key. An item matches when its surface matches after NFKC and dropping spaces and end marks, or its kana matches after a katakana-to-hiragana fold. A `kanji` item matches on surface. A sheet whose key has no items adds nothing to recall, and its precision counts each extracted item as extra. Examples match by text, patterns by `key` or `keys`, and marked cells by row and column after both sides drop label rows and columns. Its judge follows the D19 rules. `run --tune` scores only the eight tuning sheets. `run --final` scores all 12 once and writes `eval_report.json` with the held-out and tuning numbers apart, the extractor and judge model ids, and the sha256 of `prompt.md` and of each key. `check` fails below the bar on the held-out numbers, when the two model ids share a vendor (the part before `/`), or when a hash differs from the committed file (PIN-19). `sheet_eval.py` imports its model client and any renderer only inside `run`, so `check` and the tests need only `requirements-test.txt`. Tests score recorded outputs offline, and one test runs `check` on the committed report, so CI runs it. Tune `prompt.md` with `run --tune` only, then run `--final` once and commit the report. If `--final` misses the bar, commit the report as it is, with `"bar": "miss"`, and tune no further (D20, PIN-20). `check` exits 0 on a pass. On a recorded miss it exits 0 only while `kSheetUploadReady` in `material_step.dart` is false, and prints `MISS: upload stays off`.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_sheet_eval.py -q && pipeline/.venv/Scripts/python pipeline/jp/sheet_eval.py check pipeline/jp/tests/fixtures/sheets/eval_report.json`
- requiresTest: true
- requiresPackaging: false
- deps: [2]
- target repo: superproject

## Phase 2 — Upload and review in the app

### Task 3: Upload and job status
- Files: `lib/quiet_room/sheets/sheet_upload.dart`, `lib/quiet_room/sheets/sheet_job_widget.dart`, `lib/quiet_room/materials.dart`, `lib/quiet_room/onboarding/material_step.dart`, `test/sheet_upload_test.dart`, `test/onboarding_flow_test.dart`
- Plan slice: pick a PDF or pictures, upload under `users/{uid}/sheets/{id}/`, add the `sheet` material, show the job's progress from the material's `status`, retry on failure. Older builds keep an unknown kind unchanged. If `pipeline/jp/tests/fixtures/sheets/eval_report.json` records a pass, set `kSheetUploadReady` to true, so onboarding's "Add your study sheet" opens the same upload (PIN-12). On a recorded miss, leave it false (D20, PIN-20). Gate both entries on the flag, and test the upload flow directly as well. The test covers both entries. Rewrite `test/onboarding_flow_test.dart`'s next-update case, which pins the flag to false, to expect the upload. When the material has `cutPages`, the job view tells the learner which pages were read.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_upload_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Review and Looks right
- Files: `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/course_source_firebase.dart`, `test/sheet_review_test.dart`, `test/your_tree_test.dart`
- Plan slice: show the found items and the lesson cut, let the learner fix or remove an item, then Looks right marks the sheet ready. The course source reads a ready sheet's lean records into plan 1's lesson building. While `kSheetUploadReady` is true, Add a sheet on Your tree opens the upload in place of the next-update sheet (PIN-7), and `test/your_tree_test.dart`'s empty-tree case expects the upload. The review screen marks each `picture` and `romaji` item and example for the learner to check, and shows corrections and `notes` (PIN-17).
- Done when: `/c/src/flutter/bin/flutter test test/sheet_review_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3]
- target repo: superproject

## Phase 3 — Goal linking

### Task 5: Link a sheet to a goal
- Files: `lib/quiet_room/sheets/goal_linking_widget.dart`, `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/quiet_room/materials.dart`, `lib/quiet_room/tree/learning_tree.dart`, `test/goal_linking_test.dart`
- Plan slice: after Looks right, the review screen opens the goal offer, which stores the chosen ids in the material's `goalIds` (PIN-4). The tree model reads the links. A goal with no linked sheet shows as a gap. Read goals through `sharedGoalSource()`, never a new empty default.
- Done when: `/c/src/flutter/bin/flutter test test/goal_linking_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 4 — Voices and pictures

### Task 6: Role voices
- Files: `firebase/sheet_functions/voices.js`, `firebase/sheet_functions/voices.test.js`, `lib/quiet_room/lessons/role_audio.dart`, `lib/quiet_room/lessons/lesson_tries.dart`, `test/role_audio_test.dart`
- Plan slice: after Looks right, render each example line once per role voice with a slow copy, and cache it under the sheet (PIN-6). The trigger is the material's `status` becoming `ready`. Each render adds to the usage count. Lesson tries play the cached file and fall back to device speech.
- Done when: `node --test firebase/sheet_functions/voices.test.js && /c/src/flutter/bin/flutter test test/role_audio_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 7: Sheet pictures
- Files: `firebase/sheet_functions/pictures.js`, `firebase/sheet_functions/pictures.test.js`
- Plan slice: when the material's `status` becomes `ready`, crop each kept item's `picture` box from its page, and cache it per item under the sheet (PIN-5). The page renderer and cropper are clients passed in, as the other logic files take theirs, and tests pass fakes. Each crop adds to the usage count. Items with no picture keep plan 1's text tries.
- Done when: `node --test firebase/sheet_functions/pictures.test.js`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — Plan 1 fit and finish

### Task 9: Lesson card labels and the feedback panel
- Files: `lib/quiet_room/lessons/lesson_session_widget.dart`, `test/lesson_session_fit_test.dart`
- Plan slice: give each picture choice a `Semantics` button with a neutral label before the answer and the meaning after it (#484). After an answer, scroll the feedback panel and Next into view, and respect reduced motion (#485, PIN-11). Tests: a 360 x 640 surface answers a picture card and finds the panel and Next in view, and each picture choice has a button label with no meaning before the answer.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_session_fit_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 10: Remove the Week rows
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `test/library_week_rows_test.dart`
- Plan slice: remove the Week rows and their `lessons` collection stream from the Lessons tab, and fix the header comment (#425). If a route serves only the Week rows, remove it too.
- Done when: `/c/src/flutter/bin/flutter test test/library_week_rows_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 11: The item page and one format order
- Files: `lib/quiet_room/progress_marks.dart`, `lib/quiet_room/progress_dots_info.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/quiet_room/tree/item_tree_widget.dart`, `lib/quiet_room/lessons/lesson_end_widget.dart`, `test/item_page_board_test.dart`, `test/lesson_end_test.dart`
- Plan slice: one format order constant in `progress_marks.dart` (`kBoardFormatOrder`) feeds every dots row, and each row sorts by it in its own widget (#489). The heading, chip and tree name one stage (#487). Draw the item's tree from board LTItem as redrawn under D21 (the stage tree icons replace the flower), with format pills with dots, Check 1 to 3 with windows from `kCheckWindows`, Mastered at the top, the seed's lesson and date, a play button, and a status band such as "Learning, 7 of 10 ticks". Keep Still to do and History below (#494). History labels an answer that added no tick as not counted (#486). Task 11 owns the one D21 stage name and icon source: `stageName()` and `stageIcon()` in `lesson_end_widget.dart`. The item tree imports them in place of `kStageNames` and `kStageIcons`. The lesson end names and draws stages the same way (D21). Tests cover an item at `ItemStage.leaves` (shown as Sapling) and one at `ItemStage.petals` (shown as Fruit), and check that no flower name appears. Update `test/lesson_end_test.dart` to the D21 names.
- Done when: `/c/src/flutter/bin/flutter test test/item_page_board_test.dart test/lesson_end_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Practice gain line
- Files: `lib/components/pages/quiet_room_mastery/right_answer.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `test/practice_gain_line_test.dart`
- Plan slice: a right answer on a full format shows no "+1" line (#486). Task 11 owns the History label. The practice header reads the format order from Task 11 (#489).
- Done when: `/c/src/flutter/bin/flutter test test/practice_gain_line_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 13: Your tree and the panel, drawn from board LTSheets
- Files: `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/tree_panel_widget.dart`, `test/tree_board_test.dart`, `test/your_tree_test.dart`
- Plan slice: draw Your tree from board LTSheets as redrawn under D21: the goal as the crown, one trunk, each sheet as a limb, each lesson as a leaf cluster on a twig alternating left and right, the four cluster states with a legend, a gold halo on the lesson just done, a status line per pill, sheet bands with name and date, and the goal gap (#493). Pills read one label with no bare percent (#490). The panel reads the format order from Task 11 (#489). The panel's stage labels use Task 11's `stageName()` and `stageIcon()`, and `kStageNames` and `kStageIcons` are deleted. Tests cover each of the four cluster states and one D21 stage name. Update `test/your_tree_test.dart` to the new drawing.
- Done when: `/c/src/flutter/bin/flutter test test/tree_board_test.dart test/your_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 14: Stage counts, Home and the Progress title
- Files: `lib/quiet_room/tree/learning_tree.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/core_skills.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `test/quest_log_test.dart`, `test/garden_counts_test.dart`, `test/home_board_test.dart`, `test/core_skills_test.dart`, `test/quiet_room_today_tonight_test.dart`
- Plan slice: one count function in `learning_tree.dart` feeds Your tree's stage counts and Core skills. `gardenCountOf` in `tonight_card.dart` and the studied count in `core_skills.dart` both call it. "Studied" counts items past Seed (#488, PIN-15). Milestone pages keep their "past Learning" count, which measures a different thing. Home follows board LTHome: the practice card, the lesson card with minutes and source, and a separate Your tree card with stage counts, each beside Task 11's `stageIcon()` and `stageName()`, and See your tree (#492, D21). `kYourGarden` becomes "Your tree", and `home_board_test.dart` asserts that no garden, bud, petal or blossom word appears. The Progress page is titled Progress, and nothing else on it changes (#491, D14, PIN-14). Progress keeps its Study record entry, and plan 3 removes the entries on Today and You. Task 14 does not edit `quiet_room_japanese_widget.dart`, because plan 3 deletes it. `TonightCard` and `readHomeLesson` keep their signatures, with any new parameter optional, so that file still compiles. Update `test/quest_log_test.dart` to match.
- Done when: `/c/src/flutter/bin/flutter test test/garden_counts_test.dart test/home_board_test.dart test/quest_log_test.dart test/core_skills_test.dart test/quiet_room_today_tonight_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

## Phase 6 — Ship

### Task 8: Docs, runbook and version
- Files: `docs/runbooks/course-material-upload.md`, `docs/deploy.md`, `docs/japanese-lessons.md`, `pubspec.yaml`
- Plan slice: the runbook makes in-app upload the main path and keeps the operator pipeline as the fallback. `docs/deploy.md` adds the `sheet_functions` deploy, the model and cap config and the storage rules console diff. Point to the config for cap values, never restate them. Bump to the next free patch above `pubspec.yaml` at the base. The build number goes above 70, the versionCode of the phone build installed on 2026-12-18.
- Done when: None — docs and the release slot, the gate runs the full suite
- requiresTest: false
- requiresPackaging: true
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- Five real sheets unlike the test pages extract with few review edits · why deferred: needs new material · runner: Mark, after Phase 2 deploys.
- Voice, crop and extraction costs in the usage count match the first monthly bill, and extraction stays under its cap · why deferred: needs real use · runner: Mark, at the first monthly bill.
- Crops from five real sheets frame the right picture · why deferred: needs new material · runner: Mark, after Phase 4 deploys.
- The live Storage ruleset matches `firebase/storage.rules` before the first deploy · why deferred: needs the console · runner: Mark, at deploy, per `docs/deploy.md`.

## Notes / conscious deviations

- Task 4 edits `your_tree_widget.dart` and Task 5 edits `learning_tree.dart`. Plan 1 creates both and lands first.
- Task 2 edits `.github/workflows/ci.yml` and `firebase/firebase.json`. No other task in this plan touches them.
- Phase 1 runs in three waves: Tasks 1 and 15, then Task 2 (it ports Task 15's rules), then Task 16 (it reads Task 2's `config.js`). Task 16 owns `prompt.md`, so Task 2 never edits it.
- Task 15 edits `lesson_builder.dart` and `lesson_model.dart`, which plan 1 created. No other task in this plan edits them.
- D13 first froze the contract (red team, 2026-12-18). Mark grew it the same day, after the test set showed the gaps. D17 keeps A3's picture rule, against the contract's "invents nothing", because every `picture` item reaches the review screen first.
- Task 16's live eval run calls paid models from the worker's machine, with a spend cap.
- Task 15 edits `lesson_tries.dart` (Task 6, Phase 4) and `lesson_session_widget.dart` (Task 9, Phase 5), to add the two try kinds. The phase edges order them, and Tasks 6 and 9 rebase onto Task 15's change.
- The Done when lines use `pipeline/.venv/Scripts/python`, the Windows path the run config's provision step creates. CI runs the same tests with its own Python.
- The OPM page cap holds (Mark, red team round 2, 2026-12-18): Task 2 reads no page past the cap in `config.js`, and Task 3 tells the learner.
- Phase 5 edits files that Phase 2 and 3 tasks also edit (`your_tree_widget.dart` in Tasks 4 and 13, `learning_tree.dart` in Tasks 5 and 14). The phase edge keeps them apart.
- Task 11 owns the format order constant and the D21 stage names and icons. Tasks 12, 13 and 14 read them, so they carry `deps: [11]`.
- D21 stage words outside Tasks 11, 13 and 14, and in `GLOSSARY.md`, move to plan 3 Phase 5, which owns the learner strings.
- Tasks 2, 6 and 7 share the `firebase/sheet_functions` codebase but touch disjoint files. `index.js` belongs to Task 2. Tasks 6 and 7 export triggers from their own files. Task 2's `index.js` lists `voices.js` and `pictures.js` by name and loads each only if the file exists, so Tasks 6 and 7 need no edit to it.
- Task 10 removes the Week rows, which plan 1 D13 kept. This plan's D11 supersedes that line of plan 1.
- Task 5 edits `sheet_review_widget.dart` and `materials.dart`, which Tasks 3 and 4 create or edit. The phase edge keeps them apart.
- This branch is behind `main`. Before `/war`, the plan must reach the working branch's base, which holds plan 1.

## Open decisions

- Whether Mari's sheets stay as samples for a store release.
- Plan 1 D19 and D20 (proposed 2026-12-17) ask the extraction for two things: a pattern key on the part the rule changes, and contrast meanings per example (the same words with the pattern changed). D13 (2026-12-18) adds `keys` for the first. A contrast field stays a follow-up plan.
