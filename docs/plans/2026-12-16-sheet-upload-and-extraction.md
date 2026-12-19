# Upload a sheet in the app, extract it with the lean contract, and link it to a goal (Japanese)

Plan 2 of 2. The roadmap is `docs/roadmaps/2026-12-16-lessons-tree-and-sheet-upload.md`. Plan 1,
`docs/plans/2026-12-16-lessons-and-learning-tree.md`, lands first. Tracks issue #329.

**Evidence consumed** (one row per linked artifact):
- `docs/opm-sheet-extraction.md` (SD Sheet Adding, SD1 Sheet Extracting, SD3 Extraction Evaluating, SD5 Goal Linking, the extraction test, Q13 to Q19), as plan 1 Task 1 lands it · read in the `plan/sheet-extraction-opm` worktree
- Extraction test 2026-12-16 (plan 1, TRIAL-1) · read, results in the OPM's "Extraction test, 2026-12-16" section
- `pipeline/jp/lab/` (the A3 prompt scored 0.99 on held-out lessons) at `d7d4e3b` · read
- Issue #329 · read (title and state). Issue #426 question 4 · read
- Code survey at `origin/main` `2c79e06`: `firebase/firebase.json`, `firebase/storage.rules`, `firebase/firestore.rules` (`jpOwner`, `jp_materials`), `firebase/custom_cloud_functions/delete_all_user_data.js`, `firebase/speech_functions/`, `lib/quiet_room/materials.dart`, `.github/workflows/ci.yml` · read
- Lessons `live-storage-ruleset-d3a07e98-has-no-committed-copy`, `a-goal-save-replaces-the-whole-document-so-an-older-build-drops-fields-a-later-build-adds`, `hypothesis-a-new-rules-test-file-that-loads-the-storage-ruleset-races-course-rules-under-parallel-node-test`, `seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them` · read
- Design canvas "HabitCrafts Lessons and Daily Practice", boards LTSheets (goal gap, Add a sheet) and R3Changes (the lean contract table) · read
- Design canvas boards LTHome, LTSheets and LTItem, compared with the phone on 2026-12-18 · read
- Phone test of plan 1, build 1.9.0-lessons (versionCode 70), 2026-12-18, and issues #425, #484 to #494 · read

**Trials run**
- None — no fork qualified beyond plan 1's TRIAL-1, which this plan reuses.

## Context — the gap / problem

- A learner cannot add a sheet in the app. "Add your study sheet" shows a next-update sheet and uploads nothing (verified: onboarding plan 2026-12-11, Task 7).
- `users/{uid}/jp_materials/{id}` already names a later `sheet` kind (verified: `lib/quiet_room/materials.dart` header at `2c79e06`).
- Storage already gives the owner read and write under `users/{uid}/` and nobody else (verified: `firebase/storage.rules` at `2c79e06`).
- Account delete already removes `users/{uid}/` in Storage and every subcollection of `users/{uid}` (verified: `delete_all_user_data.js` at `2c79e06`).
- Cloud functions are Node codebases listed in `firebase/firebase.json`. CI installs each codebase by name and runs `node --test` on the speech tests (verified: `firebase/firebase.json` and `.github/workflows/ci.yml` at `2c79e06`).
- The lean contract extracts 8 test pages for $0.15, with table marks right 143 of 143 and readings complete 33 of 33 (verified: OPM "Extraction test, 2026-12-16").
- A goal save replaces the whole goal document, so an older build drops any key a newer build adds (verified: lesson `a-goal-save-replaces-the-whole-document...`).
- Goal skills should come from uploaded sheets. A new upload offers to connect to a goal. A goal with no sheet shows as a gap (user, 2026-12-16).
- A sheet with no pictures gets text tries in plan 1. Generated pictures, one style, cached per item and behind a cost cap, come here (user, 2026-12-16).
- Voices by role (staff, you, man or woman voice) render once per line and cache (user, 2026-12-16, Round 3).
- The plan 1 phone test found six bugs, three design gaps against the canvas and the leftover Week rows. Mark asked to fix them in this plan (user, 2026-12-18 · verified: issues #425, #484 to #494).

## Pivotal constraints

- Everything in plan 1's Pivotal constraints holds.
- Uploaded material stays under `users/{uid}/`. Nothing goes to a path that every signed-in user can read.
- Model and voice calls run server side. No API key ships in the app.
- Cost caps: extraction and image generation each stop at a per-account monthly cap. Only the server writes the usage count.
- Goal links live on the sheet's material document, never on the goal document.
- Mari's sheets are test samples with her permission. Mark clears them before a store release.

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Extraction contract | The lean contract from plan 1 (D16), run by a cloud function. Code builds every try. | (user) 2026-12-16, after TRIAL-1 | PIN-1→guardrail ‡ |
| D2 | Model | The function reads the model and prompt from config, set to the lab winner. The plan names no model id. | [assumed: the lab picks — if wrong: re-run the lab before Phase 1] | PIN-2→context |
| D3 | Review before use | The learner sees the found items and the lesson cut before Looks right. Nothing joins practice before that. | OPM SD Sheet Adding | PIN-3→end-state |
| D4 | Goal linking | After Looks right, offer the learner's goals. The chosen goal ids sit on the sheet's material document. A goal with no linked sheet stays a gap on Your tree. | (user) 2026-12-16 · (verified: goal full-replace lesson) | PIN-4→end-state |
| D5 | Generated pictures | Optional, at upload, only for concrete words with no crop. One style, cached per item, monthly cap. Off until Mark sets the cap. | (user) 2026-12-16 | PIN-5→guardrail |
| D6 | Role voices | Azure neural voices by role, rendered once per line at upload and cached under the sheet in Storage, with a slow copy. | (user) 2026-12-16, round 2 voices | PIN-6→slice (T6) |
| D7 | Library and #426 | Add a sheet on Your tree opens the upload. This answers #426 question 4. | (user) 2026-12-16 | PIN-7→slice (T4) |
| D8 | Where things live | The upload and its results sit in Storage under `users/{uid}/sheets/{id}/`. The job state sits on `users/{uid}/jp_materials/{id}` with kind `sheet`. The usage count sits on `users/{uid}/jp_usage/{month}`, server-written only. | [assumed: reuse the owner paths and the delete cascade — if wrong: a new collection needs its own rules and cascade test] | PIN-8→slice (T1) |
| D9 | Function home | A new Node codebase `firebase/sheet_functions`, listed in `firebase/firebase.json` and in both CI function steps. | (verified: `firebase/firebase.json` at `2c79e06`) | PIN-9→slice (T2) |
| D11 | Plan 1 fit and finish | Fix the phone test's issues in their own phase before ship: #425, #484 to #494. Home, Your tree and the item page follow boards LTHome, LTSheets and LTItem. | (user) 2026-12-18 | PIN-11→slice (T9 to T14) |
| D10 | One validator, two languages | The Node function validates with a port of plan 1's `lean.py` rules. One shared case file binds them, and both test suites run it. | drift-guard rule 5 | PIN-10→guardrail |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | The lean contract holds on sheets unlike the 8 test pages | TRIAL-1, 8 pages | more review edits per sheet | backstop row 1 |
| A2 | Azure neural voices fit the free tier at early use | round 2 voices note | voice cost | backstop row 2 |
| A3 | An image model gives one consistent style | none yet | pictures look mismatched | End state 7 and backstop row 3 |
| A4 | The live Storage ruleset still matches `firebase/storage.rules` | lesson `live-storage-ruleset-d3a07e98...` | a deploy changes live rules by surprise | backstop row 4 |

## Non-goals / deferred

- Subjects other than Japanese.
- Editing extracted items beyond the review screen's fix and remove.
- Sharing sheets between accounts.

## New domain terms · Recommended ADRs

- Terms: Sheet upload, Extraction job, Review screen, Goal gap, Role voice, Generated picture.
- ADR recommended: "Extraction returns the lean contract; code builds the tries".

## Commander's Intent

- **Purpose:** a learner adds their own sheet in the app, sees it become lessons on Your tree, and can link it to a goal.
- **Method:** upload to the account's own Storage path; a cloud function extracts with the lean contract and validates; the learner reviews and confirms; plan 1's lesson building cuts the lessons; the learner links the sheet to a goal; voices and optional pictures render once and cache.
- **Mechanism latitude:** the function trigger, the job's status fields, the review screen's layout, the voice file format and the image model are implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** the lean contract is the only extraction output (PIN-1) · the two validators agree on every shared case (PIN-10) · no key in the app · owner-only paths · per-account cost caps that only the server counts · generated pictures off until a cap is set (PIN-5) · nothing joins practice before Looks right.
- **End state:**
  1. Only the owner reads or writes an uploaded sheet and its material document. No client writes the usage count. A deleted account leaves none of them · check: `npm --prefix firebase/rules-tests test`.
  2. The extraction function returns valid lean records for the fixture pages, rejects malformed output and stops at the cap · check: `node --test firebase/sheet_functions/extract.test.js`.
  3. The Node and Python validators agree on every shared case · check: `node --test firebase/sheet_functions/lean.test.js && python -m pytest pipeline/jp/tests/test_lean_cases.py -q`.
  4. Nothing from a new sheet reaches practice before Looks right (PIN-3) · check: `/c/src/flutter/bin/flutter test test/sheet_review_test.dart`.
  5. After Looks right, the goal offer stores the link on the sheet, and Your tree shows the sheet under that goal with no gap (PIN-4) · check: `/c/src/flutter/bin/flutter test test/goal_linking_test.dart`.
  6. Each example line has a cached role voice and a slow copy · check: `node --test firebase/sheet_functions/voices.test.js`.
  7. Generated pictures stay off without a cap, and stop at the cap · check: `node --test firebase/sheet_functions/pictures.test.js`.
  8. Every CI job passes on the final PR · gate: `.github/workflows/ci.yml`.
  9. The plan 1 phone test issues are fixed: picture choices carry a label before the answer, the feedback panel scrolls into view, the Week rows are gone, a full format shows no +1, the item page names one stage, one format order holds everywhere, pills read no bare percent, and the counts agree (PIN-11) · check: `/c/src/flutter/bin/flutter test test/lesson_session_fit_test.dart test/library_week_rows_test.dart test/practice_gain_line_test.dart test/item_page_board_test.dart test/tree_board_test.dart test/garden_counts_test.dart`.
  10. Home, Your tree and the item page match boards LTHome, LTSheets and LTItem in structure · HARD at audit_sha: a seat compares screenshots of the three screens with the boards.

## Build order (for /war)

Phase 1 (rules and extraction) → Phase 2 (upload and review in the app) → Phase 3 (goal linking) → Phase 4 (voices and pictures) → Phase 5 (plan 1 fit and finish) → Phase 6 (ship).

## Phase 1 — Rules and extraction

### Task 1: Rules for sheets and usage
- Files: `firebase/firestore.rules`, `firebase/rules-tests/sheet_rules.test.js`, `firebase/rules-tests/delete_cascade.test.js`
- Plan slice: add `users/{uid}/jp_usage/{month}` with read by `jpOwner(uid)` and no client write (PIN-8). Test that the owner reads and writes `users/{uid}/sheets/` in Storage and a `sheet` material, that another account cannot, and that the cascade removes all three. `storage.rules` needs no change. If it does, diff it against the console first.
- Done when: `npm --prefix firebase/rules-tests test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: The extraction function and the shared cases
- Files: `firebase/sheet_functions/package.json`, `firebase/sheet_functions/index.js`, `firebase/sheet_functions/extract.js`, `firebase/sheet_functions/extract.test.js`, `firebase/sheet_functions/lean.js`, `firebase/sheet_functions/lean.test.js`, `firebase/sheet_functions/fixtures/`, `pipeline/jp/tests/fixtures/lean_cases.json`, `pipeline/jp/tests/test_lean_cases.py`, `firebase/firebase.json`, `.github/workflows/ci.yml`
- Plan slice: a new codebase (PIN-9). On a finished upload under `users/{uid}/sheets/`, read the pages, call the configured model with the lab's prompt and the lean contract, validate with `lean.js`, write the records beside the upload and the status on the material. Count usage and stop at the cap. Port `lean.py`'s rules to `lean.js`, and bind them with `lean_cases.json`, which both test suites read (PIN-10). Add the codebase to `firebase/firebase.json`, the CI install loop and the CI function tests step.
- Done when: `node --test firebase/sheet_functions/extract.test.js firebase/sheet_functions/lean.test.js && python -m pytest pipeline/jp/tests/test_lean_cases.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Upload and review in the app

### Task 3: Upload and job status
- Files: `lib/quiet_room/sheets/sheet_upload.dart`, `lib/quiet_room/sheets/sheet_job_widget.dart`, `lib/quiet_room/materials.dart`, `test/sheet_upload_test.dart`
- Plan slice: pick a PDF or pictures, upload under `users/{uid}/sheets/{id}/`, add the `sheet` material, show the job's progress, retry on failure. Older builds keep an unknown kind unchanged.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_upload_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Review and Looks right
- Files: `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/course_source_firebase.dart`, `test/sheet_review_test.dart`
- Plan slice: show the found items and the lesson cut, let the learner fix or remove an item, then Looks right marks the sheet ready. The course source reads a ready sheet's lean records into plan 1's lesson building. Add a sheet on Your tree opens the upload in place of the next-update sheet (PIN-7).
- Done when: `/c/src/flutter/bin/flutter test test/sheet_review_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3]
- target repo: superproject

## Phase 3 — Goal linking

### Task 5: Link a sheet to a goal
- Files: `lib/quiet_room/sheets/goal_linking_widget.dart`, `lib/quiet_room/tree/learning_tree.dart`, `test/goal_linking_test.dart`
- Plan slice: after Looks right, offer the goals and store the chosen goal ids on the sheet's material (PIN-4). The tree model reads the links. A goal with no linked sheet shows as a gap. Read goals through `sharedGoalSource()`, never a new empty default.
- Done when: `/c/src/flutter/bin/flutter test test/goal_linking_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 4 — Voices and pictures

### Task 6: Role voices
- Files: `firebase/sheet_functions/voices.js`, `firebase/sheet_functions/voices.test.js`, `lib/quiet_room/lessons/role_audio.dart`, `test/role_audio_test.dart`
- Plan slice: after Looks right, render each example line once per role voice with a slow copy, and cache it under the sheet (PIN-6). Lesson tries play the cached file and fall back to device speech.
- Done when: `node --test firebase/sheet_functions/voices.test.js && /c/src/flutter/bin/flutter test test/role_audio_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 7: Generated pictures
- Files: `firebase/sheet_functions/pictures.js`, `firebase/sheet_functions/pictures.test.js`
- Plan slice: for concrete words with no crop, generate one picture in one style, cache it per item under the sheet, stop at the cap, and stay off until a cap is set (PIN-5).
- Done when: `node --test firebase/sheet_functions/pictures.test.js`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — Plan 1 fit and finish

### Task 9: Lesson card labels and the feedback panel
- Files: `lib/quiet_room/lessons/lesson_session_widget.dart`, `test/lesson_session_fit_test.dart`
- Plan slice: give each picture choice a `Semantics` button with a neutral label before the answer and the meaning after it (#484). After an answer, scroll the feedback panel and Next into view, and respect reduced motion (#485, PIN-11).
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
- Files: `lib/quiet_room/progress_marks.dart`, `lib/quiet_room/progress_dots_info.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/quiet_room/tree/item_tree_widget.dart`, `test/item_page_board_test.dart`
- Plan slice: one format order constant in `progress_marks.dart` feeds every dots row (#489). The heading, chip and tree name one stage (#487). Draw the item's tree from board LTItem: format pills with dots, Check 1 to 3 with windows from `kCheckWindows`, Mastered at the top, the seed's lesson and date, a play button. Keep Still to do and History below (#494).
- Done when: `/c/src/flutter/bin/flutter test test/item_page_board_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Practice gain line
- Files: `lib/components/pages/quiet_room_mastery/right_answer.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `test/practice_gain_line_test.dart`
- Plan slice: a right answer on a full format shows no "+1" line, and its History label says it added no tick (#486). The practice header reads the format order from Task 11 (#489).
- Done when: `/c/src/flutter/bin/flutter test test/practice_gain_line_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 13: Your tree and the panel, drawn from board LTSheets
- Files: `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/tree_panel_widget.dart`, `test/tree_board_test.dart`
- Plan slice: draw Your tree from board LTSheets: the trunk from the goal blossom, alternating branches, small pills with a leaf icon, the four pill states with a legend, a ring on the lesson just done, a status line per pill, sheet bands with name and date, and the goal gap (#493). Pills read one label with no bare percent (#490). The panel reads the format order from Task 11 (#489).
- Done when: `/c/src/flutter/bin/flutter test test/tree_board_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 14: Garden counts, Home and the Progress title
- Files: `lib/quiet_room/tree/learning_tree.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `test/garden_counts_test.dart`
- Plan slice: one count function in `learning_tree.dart` feeds the garden and Core skills, and each count names what it counts (#488). Home follows board LTHome: the practice card, the lesson card with minutes and source, and a separate garden with stage labels and See your tree (#492). The Progress page title follows the open decision on #491 (PIN-11).
- Done when: `/c/src/flutter/bin/flutter test test/garden_counts_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 6 — Ship

### Task 8: Docs, runbook and version
- Files: `docs/runbooks/course-material-upload.md`, `docs/deploy.md`, `docs/japanese-lessons.md`, `pubspec.yaml`
- Plan slice: the runbook makes in-app upload the main path and keeps the operator pipeline as the fallback. `docs/deploy.md` adds the `sheet_functions` deploy, the model and cap config and the storage rules console diff. Point to the config for cap values, never restate them. Bump to the next free patch above the live base.
- Done when: None — docs and the release slot, the gate runs the full suite
- requiresTest: false
- requiresPackaging: true
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- Five real sheets unlike the test pages extract with few review edits · why deferred: needs new material · runner: Mark, after Phase 2 deploys.
- Voice and picture costs stay under the caps for a month · why deferred: needs real use · runner: Mark, at the first monthly bill.
- Generated pictures share one style across a whole sheet · why deferred: needs a chosen model · runner: Mark, on the first generated sheet.
- The live Storage ruleset matches `firebase/storage.rules` before the first deploy · why deferred: needs the console · runner: Mark, at deploy, per `docs/deploy.md`.

## Notes / conscious deviations

- Task 4 edits `your_tree_widget.dart` and Task 5 edits `learning_tree.dart`. Plan 1 creates both and lands first.
- Task 2 edits `.github/workflows/ci.yml` and `firebase/firebase.json`. No other task in this plan touches them.
- Phase 5 edits files that Phase 2 and 3 tasks also edit (`your_tree_widget.dart` in Tasks 4 and 13, `learning_tree.dart` in Tasks 5 and 14). The phase edge keeps them apart.
- Task 11 owns the format order constant. Tasks 12 and 13 read it, so they carry `deps: [11]`.
- Tasks 2, 6 and 7 share the `firebase/sheet_functions` codebase but touch disjoint files. `index.js` belongs to Task 2. Tasks 6 and 7 export from their own files, and Task 2's `index.js` loads every `*.js` export, so they need no edit to it.

## Open decisions

- Which image model, and its cap. Mark decides before Phase 4.
- Whether Mari's sheets stay as samples for a store release.
- #491: does the Progress tab keep the goal list under a Progress title, or move it to the Goals tab? Mark decides before Phase 5.
- #488: what "studied" counts on Core skills (the Studied switch, or items with an answer). Mark decides before Phase 5.
- Plan 1 D19 and D20 (proposed 2026-12-17) ask the extraction for two things: a pattern key on the part the rule changes, and contrast meanings per example (the same words with the pattern changed). Whether the lean contract grows a field for contrast meanings is open.
