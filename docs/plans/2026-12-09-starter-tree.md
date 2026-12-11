# Starter trees, live sync, and the last old-style goal screens

**Evidence consumed**, one row per linked artifact:
- `docs/plans/2026-12-06-design-update.md` and its landed result on `main` at `f919e61` · read 2026-12-09
- The coffee tree Mark entered by hand on the phone, 7 skills (users/{uid}/jp_goals, 2026-12-09) · read
- Phone screenshots of build 64 (Today, Goals, Library, Progress, You) in `Desktop/du-phone/du4-*.png` · read 2026-12-09
- `lib/quiet_room/course_source.dart`, `lib/quiet_room/lesson_catalog.dart`, `lib/quiet_room/goals/*` at `f919e61` · read 2026-12-09
- The course test run on Mark's real course folder after the class notes upload, 612 passed and 1 failed · run 2026-12-09

**Trials run**:
- None: no fork qualified.

## Context — the gap / problem

Mark has four big goals, but only the coffee goal has a skill tree, and he built it by hand, one skill at a time (user, 2026-12-09).

- Small goal setup makes one skill at a time and cannot set a gate, so a hand-made tree has no order. Family and Past-tense stories show as Growing though they come after other skills (verified: phone, 2026-12-09).
- The Little Prince, JLPT N4 and Speak like a 5-year-old goals have 0 skills (verified: Progress screenshot, build 64).
- The app reads the course manifest once per app run, so an upload while the app is open shows only after a restart (verified: `AccountCourseSource._sync` in `lib/quiet_room/course_source.dart` at `f919e61`). Goals are read with a one-time `get()`, so a goal saved on the web shows on an open phone only when a screen reloads (verified: `goal_store.dart:56` at `f919e61`). The study record syncs only at sign-in and app resume, so an answer on the phone reaches an open web tab only when the tab resumes, and the other way round (verified: `JpSyncHost` header in `jp_sync_host_service.dart` at `f919e61`).
- Big goal setup asks for lessons a week and "About how many", then drops both on save (verified: `BigGoal.toMap` in `goal_model.dart` at `f919e61` has neither field).
- Some goal screens still look like the old app: big goal setup and its bright blue Save, the stock date pickers, the blue links "Pause or drop", "Set a big goal" and "Study record", and a back arrow on the Goals and Progress tab pages (verified: build 64 screenshots).
- Three pipeline gaps showed up on the class notes upload (verified: run of 2026-12-09):
  - `test_lesson_doc_restates_no_count` reads "Task 29" and "Task 15" in `docs/japanese-lessons.md` as course counts.
  - The upload step in the runbook fails without `GOOGLE_CLOUD_PROJECT`.
  - The R1 kanji guard skips class points.

## Pivotal constraints

- No server work: no new Cloud Function, no AI call. The starter tree runs on the device (user, design update D5 carried forward).
- The learning and mastery rules in `mastery_rule.dart` stay as they are (user).
- A goal or course document that an older build wrote still reads, and an older build still reads what this plan writes (existing rule: unknown values read as `unknown` and are written back, `goal_model.dart` header).
- Mark knows no kanji yet, so any kanji skill starts from zero (user, 2026-12-09).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Starter tree home | A pure Dart module, `lib/quiet_room/goals/starter_tree.dart`, from a big goal, a template, the course and the pace to a list of proposed skills with gates and roots. No Flutter, no Firebase, no clock | (user: "a separate code module") | PIN-1→end state 1 |
| D2 | How a tree is made | The learner picks a template, sees the proposed tree, removes or edits skills, then saves them all at once. Nothing saves until the learner taps Save | [assumed: the learner keeps control — if wrong: a tree saves skills the learner did not want] | PIN-2→slice (T8) |
| D3 | Live sync scope | For one account signed in on the phone and the web at once, each open app picks up a new course upload, goals saved on the other device, and answers given on the other device, with no restart and no resume | (user, 2026-12-09: "the sync between the same mobile and web account") | PIN-3→end state 3 |
| D4 | OPM diagram | A new goals diagram, `docs/opm-goals.gen.js` writing `docs/opm-goals.drawio`, with OPL sentences in `docs/opm-goals.md` and a sync test, the same pattern as the lesson extraction diagram | (user) | PIN-4→end state 5 |
| D5 | Old FlutterFlow pages | Not in this plan. Their layouts go to a separate cleanup plan | (user, 2026-12-09) | PIN-5→non-goal |
| D6 | Test cases | The coffee tree is the first case. The Little Prince, JLPT N4 and Speak like a 5-year-old goals are the other three | (user) | PIN-6→slice (T7) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | A Firestore snapshot listener on `users/{uid}/jp_course/manifest` fires on phone and web when `course_upload.py` rewrites it | the manifest is written last by the admin SDK (`course_source.dart` header) | the open app still needs a restart | End state 3's test, and backstop 2 |
| A2 | `SmallGoal.gate` with ids of skills saved in the same batch draws as locked in the tree | `blockingGates` in `goal_model.dart` reads ids only | a starter tree shows every skill as Growing | End state 2's test |
| A3 | `sheetsOf` in `goal_setup_widget.dart` gives every word and grammar lesson a template needs | it reads the item catalog by lesson | a template proposes a skill with no tools | End state 1's test |
| A4 | A snapshot listener on `jp_events` newer than the cursor fires on the other device within seconds of a push | the pusher writes each event with `serverAt` (`jp_remote_firestore.dart` header) | answers reach the other device only at resume | End state 3's test, and backstop 2 |

## Non-goals / deferred

- Kanji items in the course. The course has no kanji item kind today (`core_skills.dart`). See Open decision O2.
- Retiring or restyling the old FlutterFlow pages (D5).
- An AI-written tree, a check-in flow, push reminders.
- Editing a saved skill. The starter tree edits skills before they save.

## New domain terms · Recommended ADRs

- **Starter tree**: a proposed set of small goals for one big goal, with gates and roots, made on the device from a template.
- **Tree template**: one of four goal shapes: Talk with a person, Read a book, Pass an exam, Everyday talk.
- ADRs: none.

## Commander's Intent

- **Purpose:** Mark sets up a whole skill tree for a big goal in a few minutes, in the right order, and the phone and the web signed in to the same account always show the same goals, course and study record (operator, 2026-12-09).
- **Method:** a pure starter tree module with four templates and a review screen, live listeners for the course manifest, the goals and the study record, the pace saved on the big goal, and the last goal screens moved to the Quiet Room style.
- **Mechanism latitude:** template contents, widget structure, how listeners are wired inside `lib/quiet_room/`, and test fixture shapes are the implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** no server work · the rules in `mastery_rule.dart` stay as they are · an older build still reads every document this plan writes · nothing saves from a starter tree until the learner taps Save.
- **End state:**
  1. For each of the four templates, the starter tree module gives a tree whose first skills have no gate, whose later skills gate on earlier ones, whose tools all exist in the course, and whose end days fall on or before the big goal's due day at the saved pace · check: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart`.
  2. Saving a reviewed starter tree saves every kept skill with its gate, and the tree shows the gated skills as locked · check: `/c/src/flutter/bin/flutter test test/starter_tree_screen_test.dart`.
  3. For one account open on the phone and the web, each app reloads the course when the manifest changes, shows a goal saved on the other device, and pulls an answer given on the other device, with no restart and no resume · check: `/c/src/flutter/bin/flutter test test/course_live_sync_test.dart test/goal_live_sync_test.dart test/jp_sync_live_test.dart`.
  4. Big goal setup saves lessons a week and the size estimate, and an older goal with neither field still reads · check: `/c/src/flutter/bin/flutter test test/goal_model_test.dart test/big_goal_test.dart`.
  5. The goals OPM diagram matches its generator, and its processes match the starter tree templates · check: `/c/src/flutter/bin/flutter test test/opm_goals_sync_test.dart`.
  6. The goal screens show no stock date picker, no blue link and no back arrow on a tab page · check: `/c/src/flutter/bin/flutter test test/quiet_room_controls_test.dart test/quest_log_test.dart test/goal_tree_test.dart`.
  7. The course tests pass on Mark's real course folder, class points included in the kanji guard · check: `cd pipeline && uv run --no-project --with pytest --with pydantic python -m pytest jp/tests -q`.
  8. The whole suite stays green · gate: all CI jobs.
  9. The goal screens look like the Quiet Room boards on the phone · backstop: row 1.
  10. Starter trees for the Little Prince, JLPT N4 and Speak like a 5-year-old goals are saved on Mark's account · backstop: row 3.

## Build order (for /war)

Phase 1 (Tasks 1 to 4: live sync and pipeline fixes) → Phase 2 (Tasks 5 and 6: Quiet Room controls and big goal setup) → Phase 3 (Tasks 7 to 9: starter tree module, screen and OPM diagram) → Phase 4 (Tasks 10 to 13: fixes from the Checkpoint 3 and 4 rulings, added 2026-12-10) → Phase 5 (Tasks 14 to 17: fixes from the Checkpoint 5 rulings, added 2026-12-10) → Phase 6 (Task 18: the Checkpoint 6 gate fix, added 2026-12-10).

## Phase 1 — Live sync and pipeline fixes

### Task 1: Live course sync
- Files: `lib/quiet_room/course_source.dart`, `lib/quiet_room/course_source_firebase.dart`, `lib/quiet_room/lesson_catalog.dart`, new `test/course_live_sync_test.dart`
- Plan slice: `CourseRemote` gains a stream of manifests. The Firebase remote reads it from a snapshot listener on `users/{uid}/jp_course/manifest`. When a manifest arrives whose hashes differ from the loaded one, `AccountCourseSource` drops its sync for that account, and `LessonCatalog` drops its parsed files, so the next read loads the new course. `LessonCatalog` exposes a change signal, a `ValueListenable` or a stream, that screens use to reload. Today, the Library and the item page reload on it. Offline, nothing changes: the cached copy stays. Phone and web share this code (PIN-3).
- Done when: `/c/src/flutter/bin/flutter test test/course_live_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: Live goal sync
- Files: `lib/quiet_room/goals/goal_store.dart`, `lib/quiet_room/goals/goal_source.dart`, new `test/goal_live_sync_test.dart`
- Plan slice: the goal store gains a stream of the account's goals from a snapshot listener on `users/{uid}/jp_goals`. Today's quest card, the quest tree and the quest log reload when it emits, so a goal saved on the web shows on an open phone, and the other way round (PIN-3). The one-time reads stay for callers that want one answer.
- Done when: `/c/src/flutter/bin/flutter test test/goal_live_sync_test.dart test/goal_store_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3: Live study record sync
- Files: `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`, `lib/components/pages/quiet_room_mastery/jp_remote.dart`, `lib/components/pages/quiet_room_mastery/jp_remote_firestore.dart`, new `test/jp_sync_live_test.dart`
- Plan slice: while a non-anonymous user stays signed in and the app is open, the sync host also syncs when the account's study record changes on another device. `JpRemote` gains a change signal from a snapshot listener on `users/{uid}/jp_events` and `users/{uid}/jp_days`, newer than the sync cursor. A change runs one sync through the host's existing one-at-a-time queue, debounced, so a burst of answers runs one sync. An answer given on this device pushes soon after, debounced the same way, so the other device sees it without waiting for a resume. The listener stops at sign-out, account delete and account switch, before any wipe, and never runs for an anonymous user. Every existing ruling in the host header stays as it is (PIN-3). Read the `docs/learnings/` lessons that name the sync host before changing it.
- Done when: `/c/src/flutter/bin/flutter test test/jp_sync_live_test.dart test/jp_sync_host_test.dart test/jp_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Pipeline fixes from the class notes upload
- Files: `pipeline/jp/tests/test_catalog_sources.py`, `pipeline/jp/tests/test_kanji_list.py`, `docs/runbooks/course-material-upload.md`
- Plan slice: three fixes.
  1. `test_lesson_doc_restates_no_count` skips a number that follows "Task" or "#".
  2. `_twins()` in `test_kanji_list.py` also yields the twins of every class point in `INPUT_DIR/class_notes.json`, when the file exists (R1 ruling, 2026-12-09).
  3. Runbook step 7 sets `GOOGLE_CLOUD_PROJECT=tiny-habits-jf61nl` before the upload command.
  Each test fix gets a case on the made-up fixtures, so CI covers it.
- Done when: `cd pipeline && uv run --no-project --with pytest --with pydantic python -m pytest jp/tests/test_catalog_sources.py jp/tests/test_kanji_list.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Quiet Room controls and big goal setup

### Task 5: Quiet Room controls on the goal screens
- Files: new `lib/quiet_room/quiet_room_controls.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, new `test/quiet_room_controls_test.dart`, `test/quest_log_test.dart`, `test/goal_tree_test.dart`, `test/goal_setup_test.dart`
- Plan slice: shared Quiet Room controls drawn from the Quiet Room tokens in `lib/flutter_flow/quiet_room.dart`: a day picker in place of `showDatePicker`, a quiet text link, a primary button and a secondary button. Use them in small goal setup, the quest tree ("Pause or drop") and the quest log ("Set a big goal", "Study record"). The Goals and Progress tab pages show no back arrow, and the quest log title reads as a Quiet Room heading.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_controls_test.dart test/quest_log_test.dart test/goal_tree_test.dart test/goal_setup_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 6: Big goal setup in the Quiet Room style, and the pace saved
- Files: `lib/quiet_room/goals/big_goal_widget.dart`, `lib/quiet_room/goals/goal_model.dart`, `test/big_goal_test.dart`, `test/goal_model_test.dart`
- Plan slice: restyle big goal setup with the Task 5 controls: its Save, its date picker and its chips. `BigGoal` gains two optional fields, `lessonsPerWeek` and `sizeEstimate` (O1). Big goal setup saves both. A document without them reads as null, and `toMap` leaves them out when null, so an older build reads the new document unchanged.
- Done when: `/c/src/flutter/bin/flutter test test/big_goal_test.dart test/goal_model_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [5]
- target repo: superproject

## Phase 3 — Starter trees

### Task 7: The starter tree module
- Files: new `lib/quiet_room/goals/starter_tree.dart`, new `test/starter_tree_test.dart`
- Plan slice: a pure function `starterTree(big, template, catalog, today, lessonsPerWeek, leftLearning)` that returns proposed skills: each a `SmallGoalDraft` plus a gate of other proposed skills and its roots. Four templates (O3):
  - Talk with a person: topic skills from word sheets, a repair skill, then story and advice skills gated on them. The coffee tree is its test case.
  - Read a book: kana reading, then word and grammar sheets in lesson order, each gated on the one before. Kanji follows O2.
  - Pass an exam: the grammar sheets of lessons 26 to 50 and their word sheets, in order, plus a listening skill.
  - Everyday talk: word sheets of lessons 1 to 25 with a spoken can-do each.
  Skills spread across the days from today to the due day at the pace, at least `kSmallGoalMinDays` each. A sheet whose items are all past Learning is left out. Tests cover the four goals of D6 with a made-up catalog: no gate cycles, gates only on earlier skills, every tool in the catalog, every end day on or before the due day, and key phrases in kana.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 8: The starter tree screen
- Files: new `lib/quiet_room/goals/starter_tree_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, new `test/starter_tree_screen_test.dart`
- Plan slice: a Quiet Room page at `/quietRoomStarterTree` for one big goal. Step 1 picks a template. Step 2 shows the proposed tree as the quest tree draws it, with each skill's can-do, tools, key phrase and dates, a remove control and an edit control per skill. Removing a skill also removes it from the gates of later skills. Save writes every kept skill through the existing small goal save path, with its gate, in one batch (D2). A big goal with no skills shows "Build a starter tree" on its quest tree, and a goal with skills shows it as a quiet link.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_screen_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [7]
- target repo: superproject

### Task 9: The goals OPM diagram
- Files: new `docs/opm-goals.gen.js`, new `docs/opm-goals.drawio`, new `docs/opm-goals.md`, new `test/opm_goals_sync_test.dart`
- Plan slice: an OPM diagram of the goal system: big goal, small goal, gate, roots, the starter tree process with its four templates, small goal setup, "I did it", and the live sync of goals and course. Each template process names its template id in its cell style, as `opmTemplate=<id>`. The test proves that the committed `.drawio` equals a fresh run of the generator (`node docs/opm-goals.gen.js`), and that its template ids equal the templates in `starter_tree.dart`. `docs/opm-goals.md` holds the OPL sentences.
- Done when: `/c/src/flutter/bin/flutter test test/opm_goals_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [7]
- target repo: superproject

## Phase 4 — Checkpoint fixes

Added 2026-12-10 from Mark's Checkpoint 3 and 4 rulings. The Phase 3 rerun carried these as seeds, but each seed folded into a task that was already merged, so none ran.

### Task 10: Starter tree spans at the teach pace, and no repeat skills
- Files: `lib/quiet_room/goals/starter_tree.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, `test/starter_tree_test.dart`, `test/starter_tree_screen_test.dart`
- Plan slice: two rulings (#370, #373). First, `starterTree` sizes each skill's span with `kTeachPerDay` (2, `plan_builder.dart`), what the daily lesson teaches, in place of the `kNewPerDay` (8) default. A 30-item sheet at 5 lessons a week then spans about 21 days, and the due-day rule from Task 7 still holds (a skill that cannot end by the due day drops, as Task 7 does today). Second, a starter tree on a goal that already has skills skips each proposed skill whose tools all sit in an open small goal of that goal. `starterTree` gains an input for the tools already covered (for example `Set<String> coveredTools`, empty by default), and `_pick` in `starter_tree_widget.dart` passes the tools of the goal's open small goals. Tests: the span at the teach pace, a skipped skill when an open skill covers all its tools, a kept skill when it covers only some, and the screen test that a second tree on a goal with skills shows no repeat.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart test/starter_tree_screen_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 11: The Hear it button reachable by a screen reader
- Files: `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`, `test/quiet_room_lesson_test.dart`
- Plan slice: ruling #371. The word card's Semantics sets `excludeSemantics: true` over the whole card body, which holds the `Hear it` IconButton, so a screen reader cannot reach it. Move the speaker button outside the card's excludeSemantics node, the way the grade pills already sit outside it, and keep the card's own tap. Test: find the speaker button by its semantics label and assert it has `SemanticsAction.tap`, and the card keeps its tap.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_lesson_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Goals OPM links go through a process
- Files: `docs/opm-goals.gen.js`, `docs/opm-goals.drawio`, `docs/opm-goals.md`, `test/opm_goals_sync_test.dart`
- Plan slice: ruling #369. Three links join two objects with no process: Course Cache to Lesson Catalog, Answer to Local Study Store, and Small Goals to Firestore. Delete the Course Cache to Lesson Catalog link, since an OPL sentence already says Course Reloading makes Lesson Catalog drop its parsed files. Add an Answer Recording process between Answer and Local Study Store, with an OPL sentence. Draw the Firestore link from Starter Tree Saving. Regenerate `docs/opm-goals.drawio`. Extend the sync test so every consume and result link has a process at one end.
- Done when: `/c/src/flutter/bin/flutter test test/opm_goals_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 13: The nav.dart register row says how the starter tree really opens
- Files: `docs/architecture/adopted-files.md`
- Plan slice: ruling #372. The nav.dart row says the quest tree's Build a starter tree opens the registered `/quietRoomStarterTree` route, and that a regenerate would make it open the error page. Both are false: `_openStarterTree` in `goal_tree_widget.dart` pushes `StarterTreeWidget` directly. Change the clause to: registers the starter tree route `/quietRoomStarterTree`, which a link or a web reload opens (the quest tree pushes the screen directly). Change the why text to: a regenerate would drop the route, so a web reload or link to `/quietRoomStarterTree` would open the error page.
- Done when: None — a one-row doc fix with no executable surface.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — Checkpoint 5 fixes

Added 2026-12-10 from Mark's Checkpoint 5 rulings on the Phase 4 audit asks, plus follow-up #375.

### Task 14: A second starter tree waits for the goal's open skills, and skips a repeat kanji skill
- Files: `lib/quiet_room/goals/starter_tree.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, `test/starter_tree_test.dart`, `test/starter_tree_screen_test.dart`
- Plan slice: two rulings (#376, #377). First, when a proposed skill is left out because an open skill of the goal covers its tools, a later kept skill gated on it gates on that existing open small goal (its id), and starts no earlier than the day after that small goal's end day. `starterTree` takes the open skills it needs for this (for example their ids, tools and end days) in place of the bare `coveredTools` set, and `starterSmallGoals` passes a gate id that names an existing small goal through unchanged. Second, the Read a book template leaves out its kanji waiting skill when an open skill of the goal already carries the `kKanjiItemsGate` gate. `_pick` in `starter_tree_widget.dart` passes the goal's open skills, locked or not, as `coveredToolsOf` reads them today. Tests: a kept skill gated on a covered skill gates on the existing id and starts after its end day, a skill gated on a left-out sheet that has left Learning still gates as before, a second Read a book tree shows no kanji waiting skill, and the screen test saves the existing gate id.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart test/starter_tree_screen_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 15: The Hear it speaker overlays the word card
- Files: `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`, `test/quiet_room_lesson_test.dart`
- Plan slice: ruling #378. The speaker now sits beside the word card in a Row, so a strip under it does not turn the card. Put the card and the speaker in a Stack: the card takes the full width and keeps its tap, the speaker sits on top at the right, and the card reserves right padding so its text never runs under the speaker. The speaker stays outside the card's excludeSemantics node and keeps its ink (a transparent Material under it). Tests: a tap at the card's right edge below the speaker turns the card, the speaker keeps `SemanticsAction.tap`, and a tap on the speaker does not turn the card.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_lesson_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 16: The big goal size check counts the teach pace
- Files: `lib/quiet_room/goals/goal_checks.dart`, `test/big_goal_test.dart`
- Plan slice: ruling #379. `checkBigStretch` defaults `dailyNew` to `kTeachPerDay` (2, `plan_builder.dart`) in place of `kNewPerDay` (8), so big goal setup and the starter tree agree on what fits. Update the doc comments on `BigPaceMath` and its line example. The small goal checks (`paceMath`, `overLimitWarning`) stay as they are. Update the pinned strings and comments in `test/big_goal_test.dart`, and add a case where a target fits at 8 a day but not at 2.
- Done when: `/c/src/flutter/bin/flutter test test/big_goal_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 17: Goals OPM says which skills cover a starter skill, and the new gate rule
- Files: `docs/opm-goals.gen.js`, `docs/opm-goals.drawio`, `docs/opm-goals.md`, `test/opm_goals_sync_test.dart`
- Plan slice: follow-up #375 and the Task 14 rule. SD sentence 3 and SD1 sentence 8, and the Day Placing text in the generator, say "open Small Goals", but the code counts every active, not-done skill of the goal, locked or not. Say "Small Goals of the same Big Goal that are active and not done, locked or not". Change sentence 8 so a later skill gated on a left-out skill gates on the existing Small Goal and starts after its end day, and add that the kanji waiting skill is left out when an existing Small Goal waits on kanji items. Regenerate `docs/opm-goals.drawio`, and extend the sync test to pin the new wording.
- Done when: `/c/src/flutter/bin/flutter test test/opm_goals_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [14]
- target repo: superproject

## Phase 6 — Checkpoint 6 fix

Added 2026-12-10 from Mark's Checkpoint 6 ruling on the Phase 5 audit ask.

### Task 18: A kept skill also waits for the left-out skill's own gate
- Files: `lib/quiet_room/goals/starter_tree.dart`, `test/starter_tree_test.dart`, `docs/opm-goals.gen.js`, `docs/opm-goals.drawio`, `docs/opm-goals.md`, `test/opm_goals_sync_test.dart`
- Plan slice: ruling (Checkpoint 6). Skills A, B and C come in that order. B is left out because an open skill O covers its tools. C was gated on B. Today `_uncovered` stores only the covering open skill ids in `gapGate[B]`, so C gates on O alone and unlocks before A is done. Store the covering open skill ids plus B's own resolved gate (its gate after earlier gap gates are applied), with no repeats, so C gates on O and A. The left-out skill with no gate of its own still gives only the covering ids. Tests in `test/starter_tree_test.dart`: C gates on both O and A, a chain of two left-out skills carries the first one's gate through, and the existing case where the left-out skill has no kept gate still gates on the open skill only. Update SD1 sentence 8 in `docs/opm-goals.md` and the Day Placing text in `docs/opm-goals.gen.js` to say the later skill gates on the existing Small Goal and on the left-out skill's own gate. Regenerate `docs/opm-goals.drawio`, and update the pinned wording in the sync test.
- Done when: `/c/src/flutter/bin/flutter test test/starter_tree_test.dart test/starter_tree_screen_test.dart test/opm_goals_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

1. The goal screens and big goal setup look like the Quiet Room boards on the phone · why deferred: a visual match needs eyes on a real screen · runner: Mark, on the phone after Phase 2 and Phase 3 land.
2. With one account open on the phone and the web, an upload shows on both, a goal saved on one shows on the other, and an answer given on one shows on the other, all with no restart · why deferred: it needs the real upload and two real devices · runner: Mark, with the Lead running `course_upload.py`, after Phase 1 lands.
3. Starter trees for the Little Prince, JLPT N4 and Speak like a 5-year-old goals, made on the phone and saved · why deferred: Mark decides what stays in each tree · runner: Mark, after Phase 3 lands.

## Notes / conscious deviations

- Phases land in order, so a task may use any earlier phase's merged code (Task 8 uses the Task 5 controls, Task 7 reads the pace from Task 6) with no `deps` edge. A `deps` edge orders tasks inside one phase only, and no two tasks in one phase share a file.
- Task 8 edits `goal_tree_widget.dart`, which Task 5 also edits. They sit in different phases, so they never conflict.
- Mark adds items to this plan as he reviews build 64. Each new item becomes a task in the phase it fits, before any WAR run.

## Open decisions

All three resolved 2026-12-09: Mark started the run without changing them, so each recommendation stands (O1 yes, O2 option a, O3 yes).

- **O1: Save the pace on the big goal.** Add `lessonsPerWeek` and `sizeEstimate` as optional `BigGoal` fields. Recommended: yes. The starter tree needs the pace to space skills, and the fields are optional, so older builds read the new documents unchanged.
- **O2: Kanji for the Little Prince tree.** The course has no kanji items. Option a: the Read a book template proposes a kanji skill with a written can-do, locked with "Opens when kanji items arrive", and a later plan adds kanji items from `kanji_n5_n4.json`. Option b: this plan adds kanji items to the course too, which is a pipeline and catalog change. Recommended: a, because kanji items need their own design.
- **O3: How a template is chosen.** The learner picks one of the four templates. Recommended: yes, over guessing a template from the goal text.
