# Lessons cut from your sheets, and a learning tree that grows with every answer (Japanese)

Plan 1 of 2. The roadmap is `docs/roadmaps/2026-12-16-lessons-tree-and-sheet-upload.md`. Plan 2,
`docs/plans/2026-12-16-sheet-upload-and-extraction.md`, follows this one.

**Evidence consumed** (one row per linked artifact):
- Design canvas "HabitCrafts Lessons and Daily Practice", https://claude.ai/artifact/SMeTRiT3VZmqURRrVk43Bw, version 1797460168-9de4, page "Round 3 and the learning tree": boards Play, JourneyA, JourneyB, R3New, R3Hear, R3Build, R3Key, R3Table, R3Role, R3End, LTSheets, LTItem, LTHome, LTStages, R3Changes and the Grow cards · read, and Play run in a browser
- Design canvas "HabitCrafts Target Design", board BranchTree (the skill tree graphic) · read
- `docs/opm-sheet-extraction.md`, `.gen.js`, `.drawio` in worktree `plan/sheet-extraction-opm` at `2f2bde9` plus its uncommitted 2026-12-16 edits (SD4, SD5, SD6, the lean contract, the extraction test) · read
- Extraction test 2026-12-16 (8 sheet pages, full, simple and lean contracts, OpenRouter) · run, results in the OPM's "Extraction test, 2026-12-16" section · read
- Code survey of `origin/main` at `2c79e06` on 2026-12-16: `attempt.dart` (`Source`, `AttemptFormat`, `kFormatCreditsNeeded`), `check_scheduler.dart`, `mastery_rule.dart`, `plan_builder.dart`, `tonight_card.dart`, `session_widget.dart`, `lessons_path_widget.dart`, `lesson_page_widget.dart`, `item_detail_widget.dart`, `speak_lesson_events.dart`, `studied.dart`, `quiet_room_library_widget.dart`, `quiet_room_today_widget.dart`, `lib/quiet_room/course_source.dart`, `pipeline/extraction_schemas.py`, `pipeline/jp/ruby.py`, `pipeline/jp/course_upload.py`, `pipeline/jp/lab/` · read
- Issue #426 (Library usability review, body, 0 comments), #425 (Week rows), #329 (sheet upload) · read
- `docs/plans/2026-11-30-learning-mastery-build.md` (the rule this plan builds on) · read
- Memory: lessons-are-10-to-15-minutes-on-mobile (Mark's 2026-12-16 rulings), library-usability-joins-the-extraction-plan · read

**Trials run**
- TRIAL-1 · fact: does the lean contract extract well enough for code to build every try? · ran 8 pages through full, simple and lean prompts on 2026-12-16 · result: settled — lean $0.15 for 8 pages, table marks 143 of 143, readings complete 33 of 33, lean tiles matched full tiles in 21 of 27 (6 judgment calls) · chosen: lean (user) · record: `docs/opm-sheet-extraction.md` section "Extraction test, 2026-12-16" · not replayable from the repo: it called a paid model API, and the pages are course material, which stays out of the repo
- TRIAL-2 · fact: does a lesson plus daily practice reach Mastered under the current rule? · the Play prototype simulated 31 days in Node and in a browser · result: settled — 4 of 4 words Mastered by day 25 with all-right answers, no script errors · not replayable from the repo: the prototype lives on the design canvas, not in the repo
- No pair beat ran. The exported contracts here are new pure Dart models, and their shape follows the existing fold.

## Context — the gap / problem

- The app already runs the Learning and Mastery rule: 4 formats, 1 right answer for pick and 3 for the rest, once per format per day, then 3 surprise checks (verified: `attempt.dart` `kFormatCreditsNeeded`, `check_scheduler.dart` at `2c79e06`).
- The app has one daily session, called the daily lesson, built by `plan_builder.dart` and shown by `tonight_card.dart` (verified: at `2c79e06`). It has no lesson in the new sense: a 10 to 15 minute set of new items cut from one sheet.
- The premise of HabitCrafts is study material cut into 10 to 15 minute lessons on a phone (user, 2026-12-16).
- Mark ruled on 2026-12-16 (user):
  - a lesson teaches new items and counts toward Learning, never Mastery
  - a repeat changes no tick and no check
  - daily practice is the Mastery path and adds new items only from unfinished lessons of the last 14 days
  - the rule card is one tap away, and opening it during a try voids that try's tick
  - a misses-round answer right with no help earns the day's tick
  - 8 new items a day is encouragement, not a cap
  - home shows practice beside one lesson suggestion
- Round 3 (the canvas page "Round 3 and the learning tree") drops cartoon avatars, match pairs and odd one out. It labels voices by role and shows crops of the learner's own sheet (user, 2026-12-16).
- The learning tree carries the skill tree's blossom theme down to each item: seed (Not met), four leaves (Learning), bud (left Learning), three petals (checks), blossom (Mastered) (user, 2026-12-16).
- The Play prototype pairs a phone-width session with a live tree panel. Mark wants this layout for the web too (user, 2026-12-16).
- Library > Sheets rows open nothing, and Library > Lessons mixes the course with legacy Week rows (verified: issue #426). Mark's gate said a Library target design must come first (memory, 2026-12-13). Your tree is that design for Sheets and Lessons (user, 2026-12-16).
- Sheets reach an account only through the operator pipeline today (verified: `pipeline/jp/course_upload.py`, `docs/runbooks/course-material-upload.md` at `2c79e06`). In-app upload is plan 2 (issue #329).
- The OPM edits for SD4 Lesson Building, SD5 Goal Linking, SD6 Daily Choosing and the lean contract sit uncommitted in the `plan/sheet-extraction-opm` worktree (verified: `git status` on 2026-12-16).

## Pivotal constraints

- One repo, `Mark-lichman/HabitCrafts`. Base `main`. PRs target `main`.
- Hand-written code follows `docs/standards.md`. A hand edit to a FlutterFlow-generated file needs a row in `docs/architecture/adopted-files.md`.
- The record is an append-only event log with pure replay. A rule change is a change to the replay fold.
- An older build keeps an unknown event kind, source or template as opaque and never throws (plan 2026-11-30, D3, landed in its Phase 0).
- All CI jobs pass before a merge. Never install on the phone before the PR's CI is green.
- The Flutter binary is `/c/src/flutter/bin/flutter`.
- App text says "hiragana", never "kana". Plain words on learner screens.
- Course material stays per account, never in the repo. Tests use the small made-up course under `test/` and `pipeline/jp/tests/fixtures/course/`.

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Split | Two plans and a roadmap. This plan: lessons, the tree, home, the web layout, Library, the lean contract for the operator pipeline, and the docs. Plan 2: in-app upload, lean extraction in the cloud, goal linking, role voices, generated pictures. | (user) Q1, 2026-12-16 | PIN-1→context |
| D2 | What a lesson is | A cut of one sheet's items in the sheet's order, aimed at 10 to 15 minutes. The time is a guideline target, not a rule: the cut keeps related items together, and a lesson may run shorter or longer. A big sheet gives 2 to 4 lessons. | (user) 2026-12-16, target not rule (user) 2026-12-16 | PIN-2→slice (T4) ‡ |
| D3 | Lesson answers and the fold | A first-run lesson answer earns Learning ticks by the same rule as practice. A repeat earns nothing. A lesson answer never counts as a surprise check. | (user) 2026-12-16 | PIN-3→guardrail ‡ |
| D4 | First run versus repeat | A lesson's first run ends when its last try is answered. A `lesson_done` side event records it, so every device agrees. | [assumed: a side event, like `last_lesson` — if wrong: repeats look like first runs on a second device] | PIN-4→slice (T5) |
| D5 | Lesson pill fill | A lesson pill fills by its items' Learning ticks. A skill pill still fills by items past Learning. | (user) Q3, 2026-12-16 | PIN-5→end-state |
| D6 | Tree stages | seed = Not met, leaves = Learning (one leaf per format), bud = left Learning, petals = checks 1 to 3, blossom = Mastered. Pills keep the skill tree's four states. | (user) 2026-12-16 | PIN-6→slice (T6) |
| D7 | Tries in a lesson | New card, pick the meaning, hear and pick, build with tiles, fill the key, say it, pick the marked cell, role-play, and the rule card. No match pairs, no odd one out, no avatars. | (user) 2026-12-16, Round 3 | PIN-7→slice (T8) |
| D8 | Pictures | A try uses the sheet's own picture for the item when one exists. With none, the new card shows the word large and hear and pick shows English choices. Generated pictures wait for plan 2. | (user) 2026-12-16 | PIN-8→end-state |
| D9 | Look-alike pictures | After an answer, each picture shows its word and meaning. Hear and pick does not skip look-alike pairs. | [assumed: labels teach the difference — if wrong: a pair like lend and borrow stays a coin toss] | PIN-9→slice (T8) |
| D10 | Daily practice new items | New items come only from unfinished lessons added in the last 14 days. The existing D17 numbers stay. | (user) 2026-12-16; plan 2026-11-30 D17 | PIN-10→slice (T7) |
| D11 | One lesson suggestion | Home shows daily practice and one lesson: the oldest unfinished lesson, with "Choose another". | (user) 2026-12-16; [assumed: oldest unfinished — if wrong: a different pick rule in `daily_choosing.dart`] | PIN-11→slice (T7) |
| D12 | Web and phone layout | At 1000 px wide and up, a lesson or practice session sits at phone width with the live tree panel beside it. On a phone, a tree button opens the same panel as a sheet. | (user) Q4, 2026-12-16 | PIN-12→end-state |
| D13 | Library | Your tree replaces the Sheets tab and the course rows of the Lessons tab. The Week rows stay (#425). Resources stays. | (user) Q2, 2026-12-16 | PIN-13→slice (T12) |
| D14 | The Studied switch | Moves to each sheet on Your tree, with a one-line preview of what changes and a confirm. | [assumed: answers #426 question 5 — if wrong: the switch stays where it is] | PIN-14→slice (T12) |
| D15 | Rename | "Daily lesson" becomes "Daily practice" in every learner string, test title and doc. | (user) 2026-12-16 | PIN-15→end-state ‡ |
| D16 | Lean contract | items (kind, surface, kana, en), examples (one string, phrases split by spaces, kanji words with readings in braces, en, speaker staff or you), patterns (pattern, explain, key), tables (cells, marked). Code builds tiles, kana, romaji and choices. | (user) 2026-12-16, after TRIAL-1 | PIN-16→slice (T3) |
| D17 | Voices in this plan | Plan 1 plays audio through the existing speech path and labels the voice by role. Role-cast rendering with Azure voices is plan 2. | [assumed: the existing path can play a line — if wrong: say-it and hear tries ship text-only until plan 2] | PIN-17→context |
| D18 | Same-kana items | Two items of one sheet with the same kana and the same surface become one item, its meanings joined. With a different surface they stay two items, and every place that labels an item by its kana alone (new card, tree panel, lesson end, Your tree) shows its meaning beside it. Pick and hear already never offer a same-kana item as a wrong choice. | (user) 2026-12-17, ruled as written · [prototype run 2026-12-17 on Lesson 32: しっぱいします "fail" and しっぱいします "fail [an examination]" showed as two identical rows — if wrong: the learner cannot tell which item grew] | PIN-18→slice (T25) |
| D19 | The fill-the-key blank | The key is the part that changes with the rule, such as the た or ない form before ほうが いいです, never a fixed tail every example ends with. If a fill-the-key try offers choices, the wrong ones are other forms of the same word (のんだ, のまない, のみます), never endings of other patterns. | (user) 2026-12-17, ruled as written · [prototype run 2026-12-17 on Grammar 32: the blank fell on いいです, and たべられます and きます were wrong choices no sentence allows — if wrong: the try tests a fixed phrase, not the rule] | PIN-19→slice (T25) |
| D20 | Wrong meanings for a sentence | A try that picks a sentence's meaning takes its wrong meanings from sentences that share a word with it first, then the rest of the sheet, so the topic alone never gives the answer away. Plan 2's extraction adds contrast meanings: the same words with the pattern changed. | (user) 2026-12-17, ruled as written · [prototype run 2026-12-17 on Grammar 32: "You should go to the hospital soon" was the only choice about a hospital — if wrong: the try tests vocabulary, not the pattern] | PIN-20→slice (T25) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | The course's grammar examples can be cut into lean phrases with readings by the operator pipeline | TRIAL-1 on 8 real pages, where lean tiles matched full tiles in 21 of 27 | build-with-tiles has no tiles for some sheets | End state 11 |
| A2 | Each course word that has a picture has it as one file per item | `pipeline/jp/tests/fixtures/course/img/` at `2c79e06` | the new card falls back to text more often | End state 2 |
| A3 | Minutes per try average about 20 s, so 30 to 45 tries make 10 to 15 minutes | prototype timing, not measured on a phone | lessons run long or short | backstop row 1 |
| A4 | A `lesson_done` side event needs edits only in `jp_event.dart`, the three stores and the export | the `last_lesson` pattern in `speak_lesson_events.dart` | T5's Files widen at decompose | End state 1 |
| A5 | The existing speech path plays one line on web and phone | `speech_service.dart` at `2c79e06` | hear tries go text-only until plan 2 | End state 5 |

## Non-goals / deferred

- In-app sheet upload, cloud extraction, goal linking, role voices and generated pictures (plan 2).
- Library findings that Your tree does not answer: #426 findings 1, 5, 10 and 12 (the Topics reach, the hard-coded course name, legacy articles, the three record entries). They stay open on #426.
- A second subject. Japanese only, with general names.
- Sentence variety (#146).

## New domain terms · Recommended ADRs

- New terms for `GLOSSARY.md`: Lesson (a cut of one sheet, aimed at 10 to 15 minutes), First run, Repeat, Daily practice (was Daily lesson), Learning tree, Seed, Leaf, Bud, Petal, Blossom, Your tree, Lean contract, Picture fallback.
- ADR recommended: "Lessons feed Learning, practice feeds Mastery". It is hard to reverse (the fold), surprising without context, and a real trade-off.

## Commander's Intent

- **Purpose:** a learner does 10 to 15 minute lessons cut from their own sheets, and every answer visibly grows a tree, on the phone and on the web.
- **Method:** cut each sheet into lessons in code; run Round 3 tries in a lesson session; keep the existing Learning and Mastery fold and add only the lesson rules; draw the tree from the fold; pair daily practice with one lesson on home; show the live tree beside the session on wide screens and as a sheet on a phone; replace Library Sheets and Lessons with Your tree; land the OPM and design docs.
- **Mechanism latitude:** the lesson cut's timing model, the widget tree of each try, the tree panel's drawing (SVG, CustomPaint or widgets), the side event's body fields, and the breakpoint's exact value within 900 to 1100 px are implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** a lesson answer never counts as a surprise check, and a repeat changes nothing (PIN-3) · pure replay, no clock or random source in the fold · older builds keep unknown kinds and sources opaque · course material never enters the repo · Round 3 has no avatars, no match pairs and no odd one out (PIN-7).
- **End state:**
  1. A first-run lesson answer earns a tick by the existing rule, a repeat earns none, and no lesson answer counts as a check · check: `/c/src/flutter/bin/flutter test test/lesson_source_fold_test.dart`.
  2. Every made-up course sheet cuts into lessons in sheet order, each estimate aimed at the 10 to 15 minute target and no lesson split mid-pattern, with a text try in place of every missing picture (PIN-8) · check: `/c/src/flutter/bin/flutter test test/lesson_builder_test.dart`.
  3. The tree model gives each item its stage, a lesson pill its tick fill (PIN-5) and a skill pill its past-Learning fill · check: `/c/src/flutter/bin/flutter test test/learning_tree_test.dart`.
  4. Daily practice takes new items only from unfinished lessons of the last 14 days, and home suggests the oldest unfinished lesson · check: `/c/src/flutter/bin/flutter test test/daily_choosing_test.dart`.
  5. A lesson session runs its tries, voids the tick after the rule card, runs a misses round, and shows each gain · check: `/c/src/flutter/bin/flutter test test/lesson_session_test.dart`.
  6. At 1000 px and up the tree panel sits beside the session and updates after each answer. The test reads the breakpoint constant and covers 1000 px and 1280 px. On a phone the tree button opens it (PIN-12) · check: `/c/src/flutter/bin/flutter test test/session_layout_test.dart`.
  7. Your tree shows one branch per sheet, its lessons as pills, a dashed gap for a goal with no sheet, and Add a sheet when empty · check: `/c/src/flutter/bin/flutter test test/your_tree_test.dart`.
  8. Library shows Your tree in place of Sheets and the course rows, and keeps the Week rows · check: `/c/src/flutter/bin/flutter test test/library_tree_test.dart`.
  9. Home shows daily practice and one lesson card · check: `/c/src/flutter/bin/flutter test test/quiet_room_today_tonight_test.dart`.
  10. No code name, learner string, test or doc says "daily lesson" in any spelling, outside plans, lessons, red-team reports, specs, roadmaps and ADRs (PIN-15) · check: `git grep -niE "daily[ _-]?lesson" -- lib test docs ':!docs/plans' ':!docs/learnings' ':!docs/red-team' ':!docs/specs' ':!docs/roadmaps' ':!docs/adr'; test $? -eq 1 && echo NO-DAILY-LESSON`.
  11. The pipeline builds tiles, hiragana and choices from lean records of the made-up course · check: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q`.
  12. The OPM diagram matches its generator · check: `node docs/opm-sheet-extraction.gen.js && git diff --exit-code docs/opm-sheet-extraction.drawio && echo OPM-IN-SYNC`.
  13. Every CI job passes on the final PR · gate: `.github/workflows/ci.yml`.
  14. A real lesson on a phone lands near the 10 to 15 minute target · backstop: row 1.
  15. Tapping the home lesson card, or a lesson pill on Your tree, opens that lesson's session · check: `/c/src/flutter/bin/flutter test test/lesson_launch_test.dart`.
  16. The pathways and design docs state no rule number that code owns: no check window, no tick count, no day total · check: `git grep -nE "[0-9]+ to [0-9]+ days|[0-9]+ right answers" -- docs/learning-and-mastery-pathways.md docs/design/lessons-and-learning-tree.md; test $? -eq 1 && echo NO-RULE-NUMBERS`.
  17. No try gives its answer away: same-kana items merge or carry their meaning (PIN-18), a fill-the-key blank sits on the part the rule changes (PIN-19), and a sentence's wrong meanings share its words first (PIN-20) · check: `/c/src/flutter/bin/flutter test test/lesson_try_fairness_test.dart && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q`.

## Build order (for /war)

Phase 0 (docs) → Phase 1 (pure core) → Phase 2 (session) → Phase 3 (tree screens, home, Library) → Phase 4 (rename) → Phase 6 (fair tries) → Phase 5 (ship). Phase 6 runs before Phase 5 so the release stays last (Mark, 2026-12-17).

## Phase 0 — Docs and the OPM

### Task 1: Land the OPM edits
- Files: `docs/opm-sheet-extraction.md`, `docs/opm-sheet-extraction.gen.js`, `docs/opm-sheet-extraction.drawio`, `pipeline/jp/tests/test_opm_sync.py`
- Plan slice: bring the 2026-12-16 OPM edits committed on branch `plan/sheet-extraction-opm` (SD1 lean contract, SD2 Phrase kind, SD4 Lesson Building, SD5 Goal Linking, SD6 Daily Choosing, the extraction test, Q13 to Q19). Add this plan's rulings: lesson pills fill by ticks (D5), the picture fallback (D8), the phone tree toggle (D12). Regenerate the diagram from the generator. Extend `test_opm_sync.py` to bind this OPM's text to its generator, as it does for `opm-lesson-extraction`.
- Done when: `node docs/opm-sheet-extraction.gen.js && git diff --exit-code docs/opm-sheet-extraction.drawio && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_opm_sync.py -q && echo OPM-IN-SYNC`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: Pathways, design and glossary docs
- Files: `docs/learning-and-mastery-pathways.md`, `docs/design/lessons-and-learning-tree.md`, `GLOSSARY.md`, `docs/adr/0001-lessons-feed-learning-practice-feeds-mastery.md`
- Plan slice: write the lesson and practice rules (D2, D3, D10, D11), the tree stages (D6), the tries (D7), the picture fallback (D8) and the layout (D12). The design doc links the canvas page and board names. De-mirror every rule number that code owns: point to `attempt.dart` `kFormatCreditsNeeded` for tick counts and to `check_scheduler.dart` for check windows. Remove the restated windows, day totals and tick counts from the pathways doc. Name the new constants (lesson minutes in Task 4, the 14-day window in Task 7, the wide-layout breakpoint in Task 9) instead of their values. Create `GLOSSARY.md` at the repo root, `docs/design/` and `docs/adr/`: none exist yet, so the ADR is `0001`, in the usual context, decision and consequences form. Only `GLOSSARY.md` may name the old term "daily lesson".
- Done when: `git grep -nE "[0-9]+ to [0-9]+ days|[0-9]+ right answers" -- docs/learning-and-mastery-pathways.md docs/design/lessons-and-learning-tree.md; test $? -eq 1 && echo NO-RULE-NUMBERS`
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 1 — Pure core

### Task 3: The lean contract in the pipeline
- Files: `pipeline/jp/lean.py`, `pipeline/jp/tests/test_lean.py`, `pipeline/jp/course_upload.py`, `pipeline/jp/tests/fixtures/course/jp_lessons_lean.json`
- Plan slice: define the lean records (PIN-16). Build from them, in code: tiles from the example's spaces, hiragana from the braces with `ruby.py` `kana_of`, romaji, word choices from the same lesson, table tries from marked cells. `course_upload.py` publishes `jp_lessons_lean.json` per account beside the existing files. Test on the made-up course.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Lesson building
- Files: `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/lesson_model.dart`, `test/lesson_builder_test.dart`, `test/lean_fixture_test.dart`, `test/course_fixture.dart`
- Plan slice: cut each sheet's items into lessons in sheet order, aimed at the 10 to 15 minute target (PIN-2). The target guides the cut and is not a hard limit: keep a pattern with its words, and let a short last lesson stand. Give each item its tries by kind (D7), with the picture fallback (D8). Add a misses round to the end of the try list at run time. Read the lean file when present, else the existing course files. `lean_fixture_test.dart` parses Task 3's `pipeline/jp/tests/fixtures/course/jp_lessons_lean.json` in place, never a copy, so the Dart reader and `lean.py` share one fixture.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_builder_test.dart test/lean_fixture_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [3]
- target repo: superproject

### Task 5: Lesson sources and the lesson_done event
- Files: `lib/components/pages/quiet_room_mastery/attempt.dart`, `lib/components/pages/quiet_room_mastery/mastery_rule.dart`, `lib/components/pages/quiet_room_mastery/jp_event.dart`, `lib/components/pages/quiet_room_mastery/jp_store_memory.dart`, `lib/components/pages/quiet_room_mastery/jp_store_sqlite.dart`, `lib/components/pages/quiet_room_mastery/jp_store_web.dart`, `lib/components/pages/quiet_room_mastery/study_export.dart`, `test/lesson_source_fold_test.dart`
- Plan slice: add `Source.lesson` and `Source.lessonRepeat`. The fold credits `lesson` like practice, ignores `lessonRepeat`, and never counts either as a check (PIN-3). Add the `lesson_done` side event (PIN-4), kept by every store, sync and export. Old builds keep both as unknown.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_source_fold_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 6: The tree model
- Files: `lib/quiet_room/tree/learning_tree.dart`, `test/learning_tree_test.dart`
- Plan slice: from the fold's item states and the lessons, give each item its stage (PIN-6) and leaf dots. Give each lesson pill its tick fill (D5), each sheet its branch, and each goal with no sheet a gap. Pure, no store reads.
- Done when: `/c/src/flutter/bin/flutter test test/learning_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [4, 5]
- target repo: superproject

### Task 7: Daily choosing
- Files: `lib/quiet_room/lessons/daily_choosing.dart`, `lib/components/pages/quiet_room_mastery/plan_builder.dart`, `test/daily_choosing_test.dart`
- Plan slice: daily practice takes new items only from unfinished lessons added in the last 14 days (PIN-10), with the D17 numbers. Pick home's one lesson: the oldest unfinished (PIN-11).
- Done when: `/c/src/flutter/bin/flutter test test/daily_choosing_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [4, 5]
- target repo: superproject

## Phase 2 — The session

### Task 8: The lesson session and its tries
- Files: `lib/quiet_room/lessons/lesson_session_widget.dart`, `lib/quiet_room/lessons/lesson_tries.dart`, `lib/quiet_room/lessons/rule_card.dart`, `test/lesson_session_test.dart`
- Plan slice: run a lesson's tries (PIN-7). The answer sheet shows right or wrong, the right answer and the gain. The rule card is one tap away, and opening it during a try voids that try's tick. Wrong answers return in the misses round. Pictures show their word after an answer (PIN-9). Voices carry a role label (D17). A first run writes `Source.lesson` and `lesson_done`. A repeat writes `Source.lessonRepeat`.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_session_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 9: The tree panel and the session layout
- Files: `lib/quiet_room/tree/tree_panel_widget.dart`, `lib/quiet_room/tree/session_layout.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `test/session_layout_test.dart`
- Plan slice: the live tree panel from the Play prototype: the sheet's lesson pill, the items of the session with their stage track and leaves, a "now" mark on the try's item and leaf, and the newest gains. At 1000 px and up it sits beside the phone-width session. Below that, a tree button opens it as a sheet (PIN-12). Wire both the lesson session and daily practice.
- Done when: `/c/src/flutter/bin/flutter test test/session_layout_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [8]
- target repo: superproject

### Task 10: The lesson end
- Files: `lib/quiet_room/lessons/lesson_end_widget.dart`, `test/lesson_end_test.dart`
- Plan slice: "What grew": each item with its stage icon and its gains, the lesson pill's new fill, a note that practice continues from tomorrow, Do it again (grows nothing) and See your tree.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_end_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [8]
- target repo: superproject

## Phase 3 — Your tree, home and Library

### Task 11: Your tree and the item page
- Files: `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/item_tree_widget.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/adopted-files.md`, `test/your_tree_test.dart`
- Plan slice: Your tree: the goal blossom at the top, one branch per sheet, lessons as pills oldest at the bottom, a dashed gap for a goal with no sheet, Add a sheet when empty (it opens the existing next-update sheet until plan 2). A lesson pill opens that lesson's session. The item page shows the item's tree from seed to blossom. Add the Your tree route and the lesson session route.
- Done when: `/c/src/flutter/bin/flutter test test/your_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Library uses Your tree
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_mastery/studied_toggle.dart`, `test/library_tree_test.dart`, `test/library_lessons_open_test.dart`
- Plan slice: Your tree replaces the Sheets tab and the course rows of the Lessons tab (PIN-13). The Week rows stay. The Studied switch moves onto each sheet, with a preview line and a confirm (PIN-14). An account with no material sees the empty tree with Add a sheet, not an error (#426 finding 4).
- Done when: `/c/src/flutter/bin/flutter test test/library_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

### Task 13: Home pairs practice with one lesson
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, `test/quiet_room_today_tonight_test.dart`, `test/lesson_launch_test.dart`
- Plan slice: the practice card and one lesson card (PIN-11), with Choose another and a small garden count by stage. Both homes show the same pair. The lesson card opens the lesson session route from Task 11. `lesson_launch_test.dart` covers the home card tap and the Your tree pill tap.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_today_tonight_test.dart test/lesson_launch_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [11]
- target repo: superproject

## Phase 4 — The rename

### Task 14: Daily lesson becomes daily practice
- Files: `lib/components/pages/home_page/home_page_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/components/pages/quiet_room_mastery/plan_builder.dart`, `lib/components/pages/quiet_room_mastery/relaunch.dart`, `lib/components/pages/quiet_room_mastery/right_answer.dart`, `lib/components/pages/quiet_room_mastery/seed.dart`, `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/components/pages/quiet_room_mastery/studied_toggle.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/quiet_room/goals/big_goal_widget.dart`, `lib/quiet_room/goals/goal_checks.dart`, `lib/quiet_room/goals/goal_model.dart`, `lib/quiet_room/goals/goal_source.dart`, `lib/quiet_room/goals/goal_store.dart`, `lib/quiet_room/goals/milestone_reminder.dart`, `lib/quiet_room/goals/starter_tree.dart`, `test/daily_lesson_test.dart`, `test/daily_practice_test.dart`, `test/big_goal_test.dart`, `test/goal_model_test.dart`, `test/goal_source_seam_test.dart`, `test/goal_store_test.dart`, `test/item_detail_test.dart`, `test/learning_mastery_simulation_test.dart`, `test/lesson_card_count_test.dart`, `test/quiet_room_cards_test.dart`, `test/quiet_room_japanese_test.dart`, `test/quiet_room_nav_test.dart`, `test/quiet_room_today_links_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/relaunch_test.dart`, `test/seed_confirm_test.dart`, `test/seed_test.dart`, `test/session_widget_test.dart`, `test/support/synthetic_learner.dart`, `test/today_ready_line_test.dart`, `docs/learning-and-mastery-pathways.md`, `docs/japanese-lessons.md`, `docs/testing/journeys.md`, `docs/testing/learning-mastery-test-plan.md`, `docs/opm-lesson-extraction.md`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.drawio`
- Plan slice: rename every code name, learner string, comment, test title and doc line from daily lesson to daily practice, in every spelling the grep matches: `DailyLessonCard`, `_dailyLesson`, the `daily-lesson` key and `test/daily_lesson_test.dart`, which becomes `test/daily_practice_test.dart` (PIN-15). Update every doc that names the old test path. Regenerate `docs/opm-lesson-extraction.drawio` from its generator. The Files list is a floor: re-run the grep at the rebased base and rename every hit, then list any new file in the PR. Plans, lessons, red-team reports, specs, roadmaps and ADRs keep their history.
- Done when: `git grep -niE "daily[ _-]?lesson" -- lib test docs ':!docs/plans' ':!docs/learnings' ':!docs/red-team' ':!docs/specs' ':!docs/roadmaps' ':!docs/adr'; test $? -eq 1 && echo NO-DAILY-LESSON`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — Ship

### Task 15: Version and release notes
- Files: `pubspec.yaml`, `docs/japanese-lessons.md`
- Plan slice: bump to the next free patch above the live base, keeping the repo's pre-release tag form and raising the build number. Add a short what-is-new section to `docs/japanese-lessons.md`. The section names no version number and no rule number.
- Done when: None — release slot only, the gate runs the full suite
- requiresTest: false
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 6 — Fair tries

### Task 25: No try gives its answer away
- Files: `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/lesson_model.dart`, `pipeline/jp/lean.py`, `pipeline/jp/tests/test_lean.py`, `lib/quiet_room/tree/tree_panel_widget.dart`, `lib/quiet_room/lessons/lesson_end_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `test/lesson_try_fairness_test.dart`
- Plan slice: merge two items of a sheet that share kana and surface into one item with both meanings. Where same-kana items stay two, label each with its meaning on the new card, the tree panel, the lesson end and Your tree (PIN-18). `lean.py` warns when a pattern's key is the same fixed tail in every example (PIN-19). If a fill-the-key try offers choices, build the wrong ones from other forms of the blanked word. Pick a sentence's wrong meanings from sentences that share a word with it first, then the rest of the sheet (PIN-20). The builder and `lean._choices` keep one rule, as Task 3 and Task 4 do. Test on the made-up course, with a same-kana pair and a fixed-tail key added to it.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_try_fairness_test.dart && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py -q`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- A real lesson cut from 第7課 lands near the 10 to 15 minute target on a phone · why deferred: needs a person, a device and the course, which stays out of the repo · runner: Mark, on the phone build from the final PR, after its CI is green · if lessons run well off the target: ship, and file a follow-up issue to retune the lesson timing model.
- The side panel looks right on the deployed web app (End state 6 already tests the layout at 1000 px and 1280 px, so this covers only the look) · why deferred: needs real course material and a browser, which CI lacks · runner: Mark, on the first web deploy after the final PR merges · on a miss: file a follow-up issue.

## Notes / conscious deviations

- The interview asked its questions in two grouped rounds, not one per turn, at Mark's request to keep moving.
- Task 14 overlaps files of Tasks 2, 7, 9, 11, 12 and 13. It sits alone in Phase 4, and the phase edge is its dependency: every earlier phase lands before it starts.
- Tasks 8, 11 and 13 use code from earlier phases (Tasks 5, 6, 7). Phase edges carry those dependencies, so their deps lists name only same-phase tasks.
- Task 5 touches the three stores. If the side event pattern needs more files, the worker lists them in the PR, and the auditor checks the list against `last_lesson`.
- D18 to D20 and Task 25 were added on 2026-12-17, after a prototype run on Mark's sheets, while WAR run `fd3dfb53` was in Phase 3. Phase 6 sits after ship so that phases 0 to 5 of the live run do not change. Task 25 edits files that Tasks 3, 4, 9, 10 and 11 own, and the phase edge orders it after them. It is Task 25 because the run already uses task ids 16 to 24 for its own follow-up tasks.
- In the landed code, a pattern's fill-the-key try is typed and has no choices, and the only sentence meaning pick is a role-play `staff` line. D19's choice rule and D20 apply where those tries exist.

## Open decisions

- D18 to D20 are ruled as written (Mark, 2026-12-17).
- Phase 6 joins the live run `fd3dfb53` (Mark, 2026-12-17), epic #470.
