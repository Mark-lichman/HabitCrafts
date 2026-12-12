# New user onboarding, a course for every account, and the open bug sweep

**Evidence consumed**, one row per linked artifact:
- The new-account test on the web, account hc-e2e-20261211 (since deleted), build 1.7.0-st · run 2026-12-11
- Issues #385 to #398, #319 to #329 and #293 · read 2026-12-11
- Design canvas "HabitCrafts Target Design" (claude.ai artifact MHCB8JeKMn992VthtRa2F8), page Onboarding: the interactive board `Onboarding.dc.html` and the static boards OBStart, OBGoal, OBFirstDay. Page Target design: boards 21 (BigTree) and 22 (BranchTree) · read 2026-12-11
- `docs/opm-sheet-extraction.md` and `.gen.js` (draft, 2026-12-11): the Sheet Job states, the Learner Items seam and the item taxonomy. The extraction itself is the next plan · read 2026-12-11
- A code map of `main` at `111481b`: auth routes, delete account, course loading, plan builder, probes, goals, rules (Lead research pass, 2026-12-11) · read

**Trials run**:
- None: no fork qualified.

## Context — the gap / problem

A brand-new account cannot use the app (user, new-account test 2026-12-11).

- A new account has no course. The course is per account, and only Mark's offline pipeline uploads one. So Today, the starter tree, a new small goal and Discuss with Mari all fail with `CourseUnavailable`. Its message, "connect once to load it", is wrong for a new account (verified: `_load` in `lib/quiet_room/course_source.dart:399` at `111481b`, #327).
- The web login at `/` and `/homePage` has no Sign up link. The link lives only on `QuietRoomLaunchWidget`, which a learner reaches only after a sign-out. A fresh phone install has the same gap (verified: `quiet_room_login_widget.dart:430-510`, #386).
- The sign-up page is the generated FlutterFlow page in the old blue style (verified: `signup_page_widget.dart`, #387).
- Delete Account deletes the user's data first, then calls `authManager.deleteUser`. On `requires-recent-login` that call shows a snackbar and returns normally, so the page signs out and leaves the login. The account then has no `users/{uid}` and cannot sync (verified: `firebase_auth_manager.dart:91-110`, `profile_page_widget.dart:589-628`, #385).
- No onboarding runs. `FFAppState.showOnboard` is set at sign-up but read only by the retired `HomePageWidget`, so `/onboarding` is dead (verified: `app_state.dart:57`, `home_page_widget.dart:61`).
- Google and Apple sign-in create an account when none exists, but skip the setup the email path does (verified: `_social` in `quiet_room_login_widget.dart:416`).
- The goals have no level above one tree. `BigGoal` has no link to another goal, and the Goals tab draws only the main goal (verified: `goal_model.dart:210-309`, `mainGoalOf` at `goal_tree_widget.dart:243`, #394).
- Phone tests of build 65 found card, session and starter tree bugs: #388 to #393 and #395 to #398 (verified: issue bodies, each against `origin/main`).
- Already fixed on `main` but still open: #293 (the Goals tab), #319, #320, #323, #324 and #325 (verified: merges `5cd37cf`, `cd0b39f`, `c741252`, `1878d54` of the design update plan). #322 has its rule in `firstLessonsIntake` (`plan_builder.dart:618`), but a new account has no course to draw from.

## Pivotal constraints

- No AI call and no new Cloud Function. Sheet reading is the next plan (user, 2026-12-11).
- Content is Japanese only for now, but names and shapes stay general, so a later subject fits (user, 2026-12-11).
- The rules in `mastery_rule.dart` stay as they are (user, carried).
- An older build still reads every document this plan writes. A new field is left out of `toMap` when null (existing rule, `goal_model.dart` header).
- Mari's sheets are samples with her permission for testing. Mark clears it with her before a store release (user, 2026-12-11).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Onboarding journey | The Onboarding board of the Target Design canvas: welcome, sign-up, add material, level, north star, goal, "After I" habit, tree, first lesson, done | (user, 2026-12-11) | PIN-1→end state 5 |
| D2 | Material step | Three choices in this order: "Add your study sheet", "Try a sample sheet", "I am new to Japanese" (the starter course) | (user: "add your study sheet at the forefront") | PIN-2→slice (T15) |
| D3 | The sheet gap | "Add your study sheet" shows, and a tap opens a plain sheet: "Reading your own sheets comes in the next update. Try a sample for now." It uploads nothing. A switch, `kSheetUploadReady = false`, guards it for the next plan | (user, 2026-12-11: "noting there will be a gap") | PIN-3→guardrail ‡ |
| D4 | Plain words | The level answers and every onboarding line use plain words: no "kana", no JLPT names on screen | (user) | PIN-4→slice (T15) |
| D5 | Habit wording | "After I …, I will …", label "Your habit". Saved in the existing `BigGoal.ifThen` | (user: "After I", not "If-then") | PIN-5→slice (T16) |
| D6 | Starter course | Hiragana and katakana, built into the app as a course asset. A new account with no course gets it | (user: "we'll need to add the starter skills") | PIN-6→end state 3 |
| D7 | Samples | Mari's sheets as samples in Storage `samples/jp/{sampleId}/`, the same file shape as a course. A choice is recorded per account | (user: permission given for testing) | PIN-7→end state 3 |
| D8 | North star and tree style | `BigGoal` gains an optional `supportsGoalId`. A top-level tree draws the north star and its supporting goals in the style of board 21, and each goal's tree takes the style of board 22: trunk, paired skill pills, gate captions, milestone node, roots row | (user, #394, boards 21 and 22) | PIN-8→end state 6 |
| D9 | Bug scope | Every bug filed from the 2026-12-11 test and the build 65 phone test: #385 to #398, plus #321, #322, #327, #328. Issues fixed already are closed, not reworked | (user: "cover all of the open bugs filed") | PIN-9→end state 4 |
| D10 | Extraction | Not in this plan. `docs/opm-sheet-extraction.*` lands here as a reviewed draft with a sync test, so the next plan starts from it | (user, 2026-12-11) | PIN-10→non-goal |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Kana items fit the existing word item kind: title the character, reading its sound, with pick, hear and write probes | "A format the item does not have is skipped" (`mastery_rule.dart:8`) | a kana item never reaches Learning | End state 3's test |
| A2 | Storage `samples/jp/` is already readable by any signed-in, non-anonymous user | `storage.rules:21-24` (`top != 'users'`) | a sample fails to load | End state 3's rules test |
| A3 | `firstLessonsIntake` gives a first lesson from the starter course with no other change | its rule at `plan_builder.dart:13` | Today still shows done on day 1 (#322) | End state 3's test |
| A4 | An account with any `jp_goals` document or a course manifest counts as onboarded | Mark's account has both | Mark is sent through onboarding | End state 5's test |
| A5 | `auth.user().onDelete` still removes every subcollection under `users/{uid}` once the Auth user is gone | `delete_all_user_data.js:124` (`recursiveDelete`) | a deleted account leaves `jp_materials` or `jp_profile` | End state 2's rules test |

## Non-goals / deferred

- Sheet reading: upload, `extractMaterial`, the review screen, cost caps, evals (#329, the next plan, per `docs/opm-sheet-extraction.md`).
- Push reminders at the habit time. The habit is saved, and no notification is sent (O3).
- Kanji items, other subjects, the responsive shell (#55).
- The legacy FlutterFlow-era issues #1 to #62 and the `war-followup` issues. They are not bugs from these tests.

## New domain terms · Recommended ADRs

- **Starter course**: the built-in hiragana and katakana lessons that any account can study.
- **Sample sheet**: one of Mari's sheets, in Storage, that a learner adds with one tap.
- **Material**: what feeds an account's catalog: its own course, the starter course, a sample, and later a study sheet.
- **North star**: the big goal that other big goals support.
- ADRs: none.

## Commander's Intent

- **Purpose:** a stranger signs up on the phone or the web, adds a sheet or a sample or starts from zero, sets a north star and a first goal, and finishes a first lesson on day 1. Every bug filed from the 2026-12-11 tests is fixed (operator, 2026-12-11).
- **Method:** a Quiet Room sign-up, a safe Delete Account, a starter course and samples as material, a saved onboarding step that gates the start screen, the north star tree in the board 21 and 22 style, and the onboarding screens from the Target Design canvas.
- **Mechanism latitude:** widget structure, file split inside `lib/quiet_room/`, the kana lesson numbers and ids, and test fixture shapes are the implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** no AI call and no new Cloud Function · the rules in `mastery_rule.dart` stay as they are · an older build still reads every document this plan writes · "Add your study sheet" uploads nothing while `kSheetUploadReady` is false · no "kana" or JLPT name on an onboarding screen.
- **End state:**
  1. The login on web and phone links to a Quiet Room sign-up page, and Google or Apple sign-in on a new account sets up the account the same way as email · check: `/c/src/flutter/bin/flutter test test/quiet_room_signup_test.dart`.
  2. Delete Account deletes nothing until the sign-in is recent. If the Auth delete fails, the account keeps its data and login and the learner sees why · check: `/c/src/flutter/bin/flutter test test/delete_account_test.dart`, and the rules suite `firestore-rules-tests` CI job.
  3. A new account with no course studies the starter course or a chosen sample, Today offers a first lesson, and kana items reach Learning by the existing rule · check: `/c/src/flutter/bin/flutter test test/course_starter_test.dart test/materials_test.dart`.
  4. The card and session bugs (#388 to #393), the item meaning (#396) and the starter tree bugs (#395, #397, #398) are fixed · check: `/c/src/flutter/bin/flutter test test/word_card_probe_test.dart test/session_flow_test.dart test/item_label_test.dart test/starter_tree_test.dart test/goal_tree_test.dart`.
  5. A new account opens onboarding, its step survives a restart and a device switch, and an onboarded account opens Today · check: `/c/src/flutter/bin/flutter test test/onboarding_gate_test.dart test/onboarding_flow_test.dart`.
  6. A big goal can support another, the Goals tab opens the north star tree, and each goal's tree draws trunk, pills, gate captions, milestone and roots · check: `/c/src/flutter/bin/flutter test test/north_star_tree_test.dart test/goal_tree_test.dart test/goal_model_test.dart`.
  7. The sheet extraction OPM diagram matches its generator · check: `/c/src/flutter/bin/flutter test test/opm_sheet_extraction_sync_test.dart`.
  8. The whole suite stays green · gate: all CI jobs.
  9. A new account walks the whole journey on the phone and the web · backstop: row 1.

## Build order (for /war)

Phase 1 (Tasks 1 to 3: account entry, Delete Account, the OPM draft) → Phase 2 (Tasks 4 to 6: card, session and item fixes) → Phase 3 (Tasks 7 to 10: starter course, samples, materials, onboarding gate) → Phase 4 (Tasks 11 to 14: north star and the tree style) → Phase 5 (Tasks 15 to 17: the onboarding screens).

## Phase 1 — Account entry and Delete Account

### Task 1: A Quiet Room sign-up page, linked from the login (#386, #387)
- Files: `lib/components/pages/quiet_room_auth/quiet_room_login_widget.dart`, new `lib/components/pages/quiet_room_auth/quiet_room_signup_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/adopted-files.md`, new `test/quiet_room_signup_test.dart`
- Plan slice: a sign-up page in the Quiet Room style of the login: name, email, password, Create account, and Google (Apple on iOS). The `/signupPage` route builds it, and the generated `SignupPageWidget` stays in the tree unused. The login shows "New here? Create an account" on every platform. Google and Apple sign-in on a new account run the same setup as email (`_social` gains what `_submit` does at :380 to :394). Record each hand edit in `adopted-files.md`.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_signup_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: Delete Account that cannot leave a half-deleted account (#385)
- Files: `lib/auth/firebase_auth/firebase_auth_manager.dart`, `lib/components/pages/profile_page/profile_page_widget.dart`, `lib/custom_code/actions/delete_account_data.dart`, `docs/architecture/adopted-files.md`, `firebase/rules-tests/delete_cascade.test.js`, new `test/delete_account_test.dart`
- Plan slice: the order becomes: confirm, re-authenticate if the last sign-in is older than 5 minutes (password, or the same social provider), delete the Auth user, then forget the local record and go to the launch screen. The server cascade (`auth.user().onDelete`) deletes the data. `deleteUser` returns or throws a failure that the page checks. On any failure nothing is deleted, the learner stays signed in, and the page says why. Read the lessons `delete-account-has-no-try-so-a-failed-batch-delete-shows-no-message` and `generated-auth-file-hand-edit-needs-an-adopted-files-row` first. The cascade test also covers `jp_materials` and `jp_profile` (A5).
- Done when: `/c/src/flutter/bin/flutter test test/delete_account_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3: The sheet extraction OPM draft and its sync test
- Files: `docs/opm-sheet-extraction.gen.js`, `docs/opm-sheet-extraction.drawio`, `docs/opm-sheet-extraction.md`, new `test/opm_sheet_extraction_sync_test.dart`
- Plan slice: commit the draft Mark reviewed, with his edits. Mirror `test/opm_goals_sync_test.dart`: the committed `.drawio` equals a fresh generator run, every procedural link has a process at one end, and every process title is named in bold in the `.md`. The `.md` notes the D3 gap: "Add your study sheet" shows, and reading waits for the next plan.
- Done when: `/c/src/flutter/bin/flutter test test/opm_sheet_extraction_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Card, session and item fixes

### Task 4: Word card and probe fixes (#388, #389, #391, #393)
- Files: `lib/components/pages/quiet_room_mastery/probe_widgets.dart`, new `test/word_card_probe_test.dart`
- Plan slice:
  - The word card shows Skip before the reveal, as the typed probe does: "Not counted · It comes back later in this part" (#388).
  - If the last hint step shows the answer, the card counts as revealed: no second Show me, no duplicate answer line, and no Knew it. A word with no hint steps still grades Knew it as right (#389).
  - In `ChooseProbe`, the first wrong choice is marked and disabled on the second try (#391).
  - A fill blank never breaks across a line. Item pictures sit in a framed light card, not on black (#393).
- Done when: `/c/src/flutter/bin/flutter test test/word_card_probe_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 5: Session flow fixes (#390, #391, #392)
- Files: `lib/components/pages/quiet_room_mastery/session_widget.dart`, new `test/session_flow_test.dart`
- Plan slice:
  - A miss with the answer shown tells the learner the card comes back, as Skip does (#390).
  - A card asked again keeps its first position number, and two different cards never share one (#390).
  - "Not quite. One more try." does not shift the choices down (#391).
  - The end card's parts add up to its total, with a "not counted" part when there are unscored answers (#392).
- Done when: `/c/src/flutter/bin/flutter test test/session_flow_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 6: Item meaning, and words with the same kana (#396)
- Files: `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, new `lib/quiet_room/item_label.dart`, `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, new `test/item_label_test.dart`
- Plan slice: an item label helper looks up a word item's `JpWord` (`gloss`, `kanji`) by id. The item page shows the English and the kanji form when there is one. A list with two items of the same kana shows each one's English beside it, in the skill page and the starter tree.
- Done when: `/c/src/flutter/bin/flutter test test/item_label_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — A course for every account

### Task 7: The starter course: hiragana and katakana
- Files: new `pipeline/jp/starter_kana.py`, new `pipeline/jp/tests/test_starter_kana.py`, new `assets/jsons/starter_course/jp_lessons.json`
- Plan slice: a script writes the starter course in the `jp_lessons.json` shape: hiragana lessons by row, then katakana lessons by row, each character a word item with its sound as the reading and the meaning "the sound a" (A1). Lesson numbers sort before lesson 1 of any course. The test checks all 46 base characters of each script appear once, every reading is romaji, and the file equals a fresh script run.
- Done when: `cd pipeline && uv run --no-project --with pytest --with pydantic python -m pytest jp/tests/test_starter_kana.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 8: Materials: starter course and samples in the catalog (#327, #322)
- Files: `lib/quiet_room/course_source.dart`, `lib/quiet_room/course_source_firebase.dart`, new `lib/quiet_room/materials.dart`, `firebase/firestore.rules`, new `firebase/rules-tests/materials.test.js`, new `test/course_starter_test.dart`, new `test/materials_test.dart`
- Plan slice: an account's materials live in `users/{uid}/jp_materials/{id}`: kind (`starter`, `sample`, later `sheet`), `sampleId`, `addedAt`. Owner read and write, signed in and not anonymous (use the `signedIn()` helper). Add an owner-only `users/{uid}/jp_profile/{doc}` block for Task 10 in the same edit. With no manifest, the catalog loads the starter course from the asset, plus each chosen sample from Storage `samples/jp/{sampleId}/`. An account with its own course keeps it unchanged. With no course and no material, the message says "Pick a sample or the starter course to begin", not "connect once". The test proves a new account with the starter course gets a first lesson on Today (A3, #322).
- Done when: `/c/src/flutter/bin/flutter test test/course_starter_test.dart test/materials_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 9: Upload a sample sheet
- Files: `pipeline/jp/course_upload.py`, `pipeline/jp/tests/test_course_upload.py`, `docs/runbooks/course-material-upload.md`
- Plan slice: `course_upload.py --sample <sampleId>` writes a bundle to `samples/jp/{sampleId}/` with its own manifest, `samples/jp/index.json` lists each sample's id, title and sheet count. The runbook adds the sample steps and the note that Mari's permission is cleared before a store release.
- Done when: `cd pipeline && uv run --no-project --with pytest --with pydantic python -m pytest jp/tests/test_course_upload.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 10: The onboarding step and the start gate
- Files: new `lib/quiet_room/onboarding/onboarding_state.dart`, `lib/flutter_flow/nav/nav.dart`, `lib/app_state.dart`, new `test/onboarding_gate_test.dart`
- Plan slice: `users/{uid}/jp_profile/onboarding` holds the step, the material choice and `done`. `_startScreen` sends a signed-in account to `/onboarding` until `done`. An account with no such document but any `jp_goals` document or a course manifest counts as done (A4). The `/onboarding` route builds a Quiet Room placeholder that Phase 5 fills. Retire the dead `showOnboard` flag and the old `OnboardingWidget` route.
- Done when: `/c/src/flutter/bin/flutter test test/onboarding_gate_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [8]
- target repo: superproject

## Phase 4 — North star and the tree style

### Task 11: North star: a goal that supports another (#394)
- Files: `lib/quiet_room/goals/goal_model.dart`, `lib/quiet_room/goals/big_goal_widget.dart`, new `lib/quiet_room/goals/north_star_tree_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `lib/quiet_room/quiet_room_nav_bar.dart`, `test/goal_model_test.dart`, new `test/north_star_tree_test.dart`
- Plan slice: `BigGoal` gains optional `supportsGoalId`, left out of `toMap` when null. Big goal setup offers "This supports…" with the account's other goals, and never a cycle. A new page draws the north star with its supporting goals as branches in the board 21 style, a goal under a goal included. The Goals tab opens it when any goal supports another, else the main goal's tree as today. Tap a branch to open that goal's tree. Task 12 adds the link back up.
- Done when: `/c/src/flutter/bin/flutter test test/north_star_tree_test.dart test/goal_model_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Each goal's tree in the board 22 style, and Listening (#398)
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `test/goal_tree_test.dart`
- Plan slice: the goal tree draws a trunk, skills as paired pills in gate order, a gate caption on each locked skill, the milestone node and the roots row. `addsLine` counts a listening skill toward Listening, so a root the tree lists always has a skill that adds to it. A goal that supports another links back up to the north star tree (Task 11).
- Done when: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 13: Starter tree fixes (#395, #397)
- Files: `lib/quiet_room/goals/starter_tree.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, `test/starter_tree_test.dart`, `test/starter_tree_screen_test.dart`
- Plan slice: a key phrase is a short sentence from the skill's own sheet, never a pattern with 〜 cut out, and never a single dictionary word. A grammar skill with no such sentence uses its pattern's title as written. The review screen says how many skills the due day left out and offers a later due day. Remove moves the later skills up to close the gap.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart test/starter_tree_screen_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 14: Quiet Room controls on the last three goal screens
- Files: `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/goals/self_assessment_widget.dart`, `lib/quiet_room/goals/milestone_reminder.dart`, `test/quiet_room_controls_test.dart`
- Plan slice: replace the stock `FilledButton`, `OutlinedButton` and `TextButton` uses with the controls in `lib/quiet_room/quiet_room_controls.dart`. The test fails on a stock button in any `lib/quiet_room/goals/` file.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_controls_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — The onboarding screens

### Task 15: Welcome, material and level
- Files: new `lib/quiet_room/onboarding/onboarding_widget.dart`, new `lib/quiet_room/onboarding/material_step.dart`, new `test/onboarding_flow_test.dart`
- Plan slice: the steps of the Onboarding board up to level. The material step offers, in order, "Add your study sheet" (D3: it opens the next-update sheet), "Try a sample sheet" (the list from `samples/jp/index.json`, a tap shows what it holds and adds it), and "I am new to Japanese" (the starter course). The level step asks in plain words (D4). Each step saves to the onboarding document, so a restart resumes it. On the web, the steps sit in one centered column (`QuietRoomMetrics.readMax`).
- Done when: `/c/src/flutter/bin/flutter test test/onboarding_flow_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 16: North star, goal, habit and tree
- Files: new `lib/quiet_room/onboarding/goal_steps.dart`, new `test/onboarding_goal_steps_test.dart`
- Plan slice: the north star step saves a big goal. The goal step saves a first goal that supports it (Task 11). The habit step saves "After I …, I will …" in `ifThen` (D5). The tree step runs `starterTree` on the chosen material and saves through the starter tree screen's save path.
- Done when: `/c/src/flutter/bin/flutter test test/onboarding_goal_steps_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 17: First lesson, the dots, and done (#321, #328)
- Files: new `lib/quiet_room/onboarding/first_day_step.dart`, new `lib/quiet_room/progress_dots_info.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, new `test/onboarding_first_day_test.dart`
- Plan slice: the first lesson step explains the dots in one card: one dot is one right answer without help, one per format a day, and Learning ends when all fill. It then opens today's lesson. The item page shows an "i" beside the dots line with the same text (#321). Today's first-run line says the pace: "2 new items a day. Mark a lesson Studied to add its words" (#328). Done marks the onboarding document `done` and opens Today. The say card asks for the mic at first use, as now.
- Done when: `/c/src/flutter/bin/flutter test test/onboarding_first_day_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

1. A new account walks the whole journey on the phone and the web: sign up, pick a sample, the starter course on a second account, north star, goal, habit, tree, first lesson, then Delete Account · why deferred: it needs real devices and real Auth · runner: Mark, with the Lead, after Phase 5 lands.
2. Mari's verb pairs sheet is uploaded as a sample with `course_upload.py --sample` · why deferred: it writes to production Storage · runner: the Lead, with Mark's go, after Phase 3 lands.

## Notes / conscious deviations

- Phases land in order, so a task uses any earlier phase's merged code with no `deps` edge. No two tasks in one phase share a file.
- #293, #319, #320, #323, #324 and #325 were closed before the run, each with a pointer to the merge that fixed it (O4).
- Mark may edit the OPM in draw.io (Drive file `opm-sheet-extraction.drawio`) before Phase 1. Task 3 copies those edits into the generator.
- #329 stays open for the extraction plan.

## Open decisions

All four resolved 2026-12-11: Mark approved each recommendation. The Lead closed #293, #319, #320, #323, #324 and #325 the same day (O4).

- **O1: Kana as word items.** Recommended: yes (A1). A new `kana` kind needs new probes and touches the item kind enum. The taxonomy keeps Kana as its own kind for later.
- **O2: Samples in Storage, not in the app.** Recommended: Storage. A sample can then be pulled without a release, which matters while Mari's permission is for testing only.
- **O3: Reminders at the habit time.** Recommended: save the habit and send nothing in this plan. A reminder needs a time field, a scheduler and a notification ask, so it is a later plan.
- **O4: Close the already-fixed issues before the run.** Recommended: yes, so the plan's bug list matches what is really open.
