# Lesson end that shows the tree grow, and four fixes

Part 1 is the decision record from the plan interview of 2026-12-30. Part 2 is the build, for `/war`.
Scope: GitHub milestone 2, "Next plan: lesson end screen and fixes" (#671, #672, #673, #674, #675).

**Evidence consumed** (one row per linked artifact):
- issue #671 (2026-12-30) · read, body and 0 comments
- issue #672 (2026-12-30) · read, body and 0 comments
- issue #673 (2026-12-30) · read, body and 0 comments
- issue #674 (2026-12-30) · read, body and 0 comments
- issue #675 (2026-12-30) · read, body and 0 comments
- `lib/quiet_room/lessons/lesson_builder.dart` `_sameKanaRule`, `kMeaningJoin` at `08d6d19` · read
- `lib/quiet_room/lessons/lesson_end_widget.dart` `LessonEndWidget`, `stageName()`, `stageIcon()` at `08d6d19` · read
- `lib/quiet_room/lessons/sheet_lesson_page.dart` `SheetLessonPart.start`, `kSheetLessonLoudKey`, `sheetLessonParts` at `08d6d19` · read
- `lib/components/pages/quiet_room_mastery/tonight_card.dart` `_chooseAnother` at `08d6d19` · read
- `lib/quiet_room/goals/` readers of `itemIds` and the "past Learning" strings at `08d6d19` · read by grep
- `docs/design/lessons-and-learning-tree.md` section "The lesson end" at `08d6d19` · read

**Trials run**
- None — no fork qualified

## Context — the gap / problem

- A lesson end screen exists. "What grew" (`LessonEndWidget`, board R3End) shows each item's stage icon and gains, the lesson pill fill, a practice-from-tomorrow note, Do it again and See your Little tree (verified: `lesson_end_widget.dart` and the design doc section "The lesson end" at `08d6d19`).
- What grew does not say which goal skill the lesson fed, or how that skill's count moved (verified: issue #675 (2026-12-30)).
- A skill can never complete when its sheet holds two words with the same kana and written form. `_sameKanaRule` (D18) folds the second word into the first, so no lesson teaches the second id, but the skill still counts it (verified: issue #673 (2026-12-30), `lesson_builder.dart` at `08d6d19`). Course lessons 2 to 17 hold 8 such ids.
- Skill cards, skill detail and the self-check read "N of M past Learning", which reads as jargon (verified: issue #672 (2026-12-30), `pastLine` in `goal_tree_widget.dart` at `08d6d19`).
- A sheet lesson page shows two "Start lesson" controls on a first visit (verified: issue #671 (2026-12-30)).
- The "Choose a lesson" sheet title draws under the status bar when the list is long (verified: issue #674 (2026-12-30)). The cause in the issue is a hypothesis: `showModalBottomSheet` drops the top inset, so the inner `SafeArea` adds no top padding.

## Pivotal constraints

- The D18 merge rule and stored data stay unchanged (user).
- Stage names come only from `stageName()`: Seed, Sapling, Young tree, Fruit, Full tree (user).
- Rule numbers stay in code comments, never in user-facing text (user).
- No build task edits `docs/design/lessons-and-learning-tree.md` (user). Phase 1 owns it.
- The app is not live, so no migration or back-compat work (user).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Lesson end for #675 | Extend What grew with a skill and goal block and counts of stage moves. No new screen | (user) | PIN-1→slice (T4.1) |
| D2 | Fix for #673 | An alias lookup: a merged-away id reads its partner's state. One shared lookup that every `itemIds` reader uses | (user) | PIN-2→slice (T2.1) ‡ |
| D3 | Wording for #672 | "N of M grown". Skill detail adds "Grown means Young tree or further" | (user) | PIN-3→slice (T3.1) |
| D4 | Fix for #671 | Hide the Start lesson row on a first visit. Show part rows after a part is done | (user) | PIN-4→slice (T3.2) |
| D5 | Design first | Phase 1 drafts the design with a recommendation for each of the 7 questions in #675. Mark rules at its checkpoint | (user) | PIN-5→guardrail |
| D6 | Intent | Purpose and Method as written in Commander's Intent | (user) | PIN-6→intent |
| D7 | Fix for #674 | `useSafeArea: true` on the Choose a lesson sheet | [assumed: one-line fix — if wrong: a layout task in the same file] | slice (T3.3) |
| D8 | #672 quotes in the design doc | Phase 1 changes them | [assumed: phase 1 owns the design doc — if wrong: a later task collides with phase 1] | slice (T1.1) |
| D10 | Alias reach | Task 2.1 covers every reader that judges a skill or goal item's state, including the Today done card's ready check, the starter tree and the screens that call `goalTreeOf` | red-team 2026-12-30 (user) | PIN-7→slice (T2.1) |
| D11 | Doc lines on the pill count | The four doc lines that say a skill pill fills by items "past Learning" change to "grown", in the docs and the OPM generators | red-team 2026-12-30 (user) | PIN-8→slice (T1.1, T3.1) |
| D12 | Recording the rulings | A docs-only Task 2.2 writes Mark's rulings into the design doc | red-team 2026-12-30 (user) | PIN-9→slice (T2.2) |
| D13 | Sheets in the alias | Pairs come from every sheet the merge rule runs on, course and uploaded | red-team 2026-12-30 (user) | PIN-10→slice (T2.1) |
| D9 | Phone check | One phone pass after the last phase | [assumed: one pass is enough — if wrong: a pass per phase] | backstop row 1 |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | `useSafeArea: true` alone puts the sheet title below the status bar | issue #674's hypothesis | T3.3 grows into a layout change in `tonight_card.dart` | End state 5's test |
| A2 | Phase 1 owns every #672 quote in the design doc | the plan's file split | a later task collides with T1.1 | the Phase 1 checkpoint |
| A3 | One phone pass after phase 4 catches what widget tests miss | the last plan's phone test | a phone-only fault lands unseen across phases | backstop row 1 |
| A4 | A merged-away id can find its partner from any sheet's words, course or uploaded, by the same rule `_sameKanaRule` applies (PIN-10) | `lesson_builder.dart` at `08d6d19` | the lookup misses a pair | End state 2's test |

## Non-goals / deferred

- Teaching each meaning of a same-kana pair as its own item (option 3 in #673).
- Changing "past Learning" in code comments that describe the mastery state. User-facing text, comments that quote it, and the four doc lines on the pill count change (PIN-8).
- The April 2027 Apple SDK and iOS 15 upload warnings.

## New domain terms · Recommended ADRs

- **Grown:** an item at Young tree or further. It replaces "past Learning" in user-facing text.
- **Merged-away id:** the id `_sameKanaRule` folds into an earlier word. Its **partner** is the kept id.

No ADR.

## Commander's Intent

- **Purpose:** after each lesson, a learner sees honestly how their skill tree grew. Every count on the tree can reach done, and every count reads in plain words.
- **Method:** design first, then build. Phase 1 updates the design doc and OPM, and Mark rules. Then the build fixes #673 first, then #671, #672 and #674, then extends What grew (#675).
- **Mechanism latitude:** where the alias lookup lives, the widget layout of the skill and goal block, and how each test is built are the implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** the D18 merge rule and stored data stay unchanged · stage names only from `stageName()` · rule numbers stay in code · only Task 1.1, Task 2.2 and Task 4.2 edit the design doc · every reader that judges a skill or goal item's state uses the one alias lookup (PIN-2, PIN-7) · no Phase 4 work starts before Mark rules on the Phase 1 design (PIN-5).
- **End state:**
  1. The design doc section "The lesson end" answers the 7 questions in #675 with Mark's rulings, and no answer still reads "awaiting Mark's ruling" · check: `grep -q "awaiting Mark's ruling" docs/design/lessons-and-learning-tree.md || echo RULED` prints `RULED`.
  2. A merged-away id reads as grown once its partner has grown, so a skill shows N of N grown, its goal can complete, and the Today done card lists it as ready · check: `/c/src/flutter/bin/flutter test test/merged_word_alias_test.dart`.
  3. No user-facing string in the goal screens says "past Learning", the three screens read "N of M grown", and no doc line says items or patterns "past Learning" · check: `/c/src/flutter/bin/flutter test test/grown_wording_test.dart`.
  4. A sheet lesson page with no part done shows exactly one "Start lesson" control · check: `/c/src/flutter/bin/flutter test test/sheet_lesson_page_test.dart`.
  5. The Choose a lesson title sits below the top inset · check: `/c/src/flutter/bin/flutter test test/quiet_room_today_tonight_test.dart`.
  6. What grew shows the skill and goal block as ruled in RULE-1 to RULE-11 · check: `/c/src/flutter/bin/flutter test test/lesson_end_test.dart`.
  7. The whole suite passes · gate: `flutter analyze` and `flutter test`.
  8. Goal setup does not recommend a sheet when an open goal already holds each new word of it, by the word's own id or its partner's id, and a merged-away word of an uploaded sheet shows its partner's label and opens its partner's page · check: `/c/src/flutter/bin/flutter test test/merged_word_alias_test.dart`.
  9. No user-facing string in `lib/` says "left Learning" · check: `/c/src/flutter/bin/flutter test test/grown_wording_test.dart`.

## Build order (for /war)

Phase 1 (design) → Mark rules at the checkpoint → Phase 2 (#673, plus the rulings written into the design doc) → Phase 3 (#671, #672, #674) → Phase 4 (#675 build, the RULE-11 doc line, the merged-word gaps and the last "left Learning" strings). The Phase 4 file list is checked again at the Phase 1 checkpoint, against the rulings.

## Phase 1 — Lesson end design

### Task 1.1: Design the skill and goal block of What grew
- Files: `docs/design/lessons-and-learning-tree.md`, `docs/opm-lesson-extraction.md`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.drawio`, `docs/opm-sheet-extraction.md`, `docs/opm-sheet-extraction.gen.js`, `docs/opm-sheet-extraction.drawio`
- Plan slice: in the design doc section "The lesson end", add the skill and goal block (PIN-1). Answer each of the 7 questions in #675 with one recommendation and its reason: what moved, which skill grew, which goal, a small or zero change, repeats, next step, sheet lessons. Use stage names from `stageName()` and the word "grown" (PIN-3). Mark each answer "recommended, awaiting Mark's ruling". Change the design doc line "A skill pill still fills by items past Learning" to "grown" (PIN-8). Add the lesson end to the Studying process in `docs/opm-lesson-extraction.md` and its generator. Change the skill pill line to "grown" in `docs/opm-sheet-extraction.md` and in the LEG4 legend of `docs/opm-sheet-extraction.gen.js`. Regenerate each `.drawio` with `node docs/opm-<name>.gen.js`. Stage names in the docs quote `stageName()` and name it as their source.
- Done when: None — a docs-only task. Mark rules on it at the Phase 1 checkpoint, and Task 2.2 records the rulings.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Merged words count once

### Task 2.1: One alias lookup for merged-away ids
- Files: `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/goals/goal_model.dart`, `lib/quiet_room/goals/goal_checks.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/goals/self_assessment_widget.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `lib/quiet_room/goals/starter_tree.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `lib/quiet_room/tree/learning_tree.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `test/merged_word_alias_test.dart`
- Plan slice: derive the merged-away id → partner id pairs from the same rule `_sameKanaRule` applies, for every sheet it runs on, course and uploaded, without changing that rule (PIN-2, PIN-10). Give the goal code one lookup with a public name: a merged-away id reads its partner's mastery state. Route every reader that judges a skill or goal item's state through it (PIN-7): `leftLearning` counts, goal completion, the tree counts in `goalTreeOf`, skill detail, the self-check, goal setup, the starter tree, and the Today done card's ready check and counts in `lessonMovedOf`. If the lookup reaches `goalTreeOf` by a new parameter, pass it from each caller in the listed files. Test over a course sheet and an uploaded sheet with a same-kana pair: once the partner leaves Learning, the skill counts N of N, the goal can complete, and `lessonMovedOf` lists the skill as ready.
- Done when: `/c/src/flutter/bin/flutter test test/merged_word_alias_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2.2: Write Mark's rulings into the design doc and OPM
- Files: `docs/design/lessons-and-learning-tree.md`, `docs/opm-lesson-extraction.md`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.drawio`
- Plan slice: Replace each "recommended, awaiting Mark's ruling" mark in the design doc section "The lesson end" with the ruling Mark gave at the Phase 1 checkpoint, as recorded in adjudication rows RULE-1 to RULE-8 (PIN-9). Answer 4 takes the #682 fix from RULE-4: the reason holds for every item with no per-format numbers, and the copy reads "Not grown yet". Then re-sync docs/opm-lesson-extraction.md and its generator to the ruled block, regenerate the .drawio with node docs/opm-lesson-extraction.gen.js, and keep test_drawio_is_a_fresh_run_of_the_generator green. Change no other part of the design doc.
- Done when: None — a docs-only task, checked by End state 1's grep.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — Plain words and two screen fixes

### Task 3.1: "N of M grown" on the goal screens (#672)
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/goals/self_assessment_widget.dart`, `lib/quiet_room/goals/goal_model.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `docs/learning-and-mastery-pathways.md`, `test/grown_wording_test.dart`, `test/goal_tree_test.dart`, `test/skill_detail_sections_test.dart`, `test/self_assessment_test.dart`, `test/goal_setup_test.dart`
- Plan slice: change `pastLine`, the skill detail count line, the self-check `Now:` line, the goal model's learning measure description and the goal setup empty line to "grown" (PIN-3). Skill detail adds "Grown means Young tree or further". Change the two "past Learning" lines in `docs/learning-and-mastery-pathways.md` (the goal tree bar and the Measures row) to "grown" (PIN-8). Update comments that quote a changed string. Update the tests that assert the old strings. The new test asserts the OLD phrase is absent, without regard to case: no string literal in the five lib files contains "past learning", and the regex `(items|patterns) past Learning` matches nothing in `docs/learning-and-mastery-pathways.md`, `docs/design/lessons-and-learning-tree.md`, `docs/opm-sheet-extraction.md` or `docs/opm-sheet-extraction.gen.js`. It is red at the Phase 2 tip. Survey the other test files that hold "past Learning" and fix any that assert a rendered string.
- Done when: `/c/src/flutter/bin/flutter test test/grown_wording_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.2: One Start lesson on a first visit (#671)
- Files: `lib/quiet_room/lessons/sheet_lesson_page.dart`, `docs/japanese-lessons.md`, `test/sheet_lesson_page_test.dart`
- Plan slice: while the page has no part done in this visit, leave only the Start lesson row out of the part rows, so the loud button is the one Start lesson. Show the Start lesson row again once a part is done (PIN-4). Describe the first-visit layout in `docs/japanese-lessons.md`. Test: a page with no part done finds exactly one control labeled "Start lesson".
- Done when: `/c/src/flutter/bin/flutter test test/sheet_lesson_page_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.3: Choose a lesson title below the status bar (#674)
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `test/quiet_room_today_tonight_test.dart`
- Plan slice: in `_chooseAnother`, pass `useSafeArea: true` to `showModalBottomSheet` (A1). Test with a top inset and more lessons than fit the screen: the sheet title's top sits below the inset. Copy the tap path of "Choose another opens the lesson picked" in `test/lesson_launch_test.dart`.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_today_tonight_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 4 — What grew shows the skill and goal

### Task 4.1: The skill and goal block (#675)
- Files: `lib/quiet_room/lessons/lesson_end_widget.dart`, `lib/quiet_room/lessons/lesson_session_page.dart`, `test/lesson_end_test.dart`
- Plan slice: build the skill and goal block exactly as Mark ruled in Phase 1 and Task 2.2 recorded (PIN-1, PIN-5): counts of stage moves in `stageName()` words, the skill's "N of M grown" before and after through the alias lookup from Task 2.1, the goal as ruled, the copy for a small or zero change, the repeat case, the next step and the sheet lesson case. The "Not grown yet" line shows only on a first run where no lesson item is at Young tree or further after the run (RULE-11). On a repeat, or when any lesson item is grown, only the count shows. Test each ruled case, with these three for RULE-11: a first run with no grown item, a first run with one item already grown, and a repeat.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_end_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4.2: Write the "Not grown yet" trigger into the design doc and OPM (#675)
- Files: `docs/design/lessons-and-learning-tree.md`, `docs/opm-lesson-extraction.md`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.drawio`
- Plan slice: in the design doc section "The lesson end", change the trigger in answer 4 to Mark's ruling of 2026-12-31 (RULE-11): the "Not grown yet" line shows only on a first run where no lesson item is at Young tree or further after the run. When any lesson item is grown, only the count shows. In answer 5, say that a repeat does not show the line. Mirror the trigger in `docs/opm-lesson-extraction.md` sentence 16 and in the LEND box of its generator, then regenerate the `.drawio` with `node docs/opm-lesson-extraction.gen.js`. Cite the ruling by its date and #675, not by a run ledger. Change no other part of the design doc.
- Done when: None — a docs-only task. The OPM freshness test in the gate checks the `.drawio`.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4.3: The merged-word gaps (#673)
- Files: `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/goals/goal_checks.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `test/merged_word_alias_test.dart`
- Plan slice: close the merged-word gaps that remain after Phase 3 (RULE-12). Phase 3 fixed the goal setup recommendation with `coveredByOpenGoals`, so leave that code as it is. First, in `_row` in skill detail, when the catalog holds no item for a merged-away id, show the partner's label and open the partner's page. The merge rule folds only words with the same kana and the same written form, so the partner's label is the right text. Keep the row's own key and the counts as they are. Second, `newPerDayNeeded` in goal checks counts an unmet merged pair as two new items. Count the pair once, and pass the merged words from `_warning` in goal setup. Third, the lesson tests in `test/merged_word_alias_test.dart` read only `docs/learnings/`. Read through `lessonFile` in `test/support/lesson_file.dart`, and keep each assertion. Fourth, change the `checkStretch` string to "Every tool is grown already. Add something new?" (RULE-13), because this task owns that file. Test: over an uploaded sheet, the merged-away row shows the partner's label, not an id, and a tap opens the partner's page. A goal that lists one word of a pair and a draft that lists the other need the same new items a day as one word.
- Done when: `/c/src/flutter/bin/flutter test test/merged_word_alias_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4.4: The last "left Learning" strings (#672)
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/self_assessment_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `test/grown_wording_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/tonight_panel_test.dart`
- Plan slice: change each user-facing "left Learning" string to "grown" (RULE-13). `statusLine` reads "Every item is grown". `kNotReadyLine` reads "\"I did it\" opens when every item of this skill is grown." `movedLine` reads "2 grown" in its count, and "On your goal: nothing grown today." or "Nothing grown today." when nothing moved. Task 4.3 changes the `checkStretch` string. Code comments and names that describe the mastery state keep the phrase. Extend `test/grown_wording_test.dart` so it fails on a user-facing "left Learning" string in `lib/`, and update the tests that assert the old text.
- Done when: `/c/src/flutter/bin/flutter test test/grown_wording_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [4.3]
- target repo: superproject

## Deferred validations (backstops)

- A phone pass on the S26 after Phase 4: finish a course lesson and read What grew, open a skill whose sheet holds a same-kana pair, open a first-visit sheet lesson, and open Choose a lesson with a long list · why deferred: widget tests cannot show the real status bar or the real data · runner: Mark, on a phone build from the landed working branch, before the PR merges.

## Notes / conscious deviations

- Red-team 2026-12-30 widened Task 2.1 (PIN-7, PIN-10), changed the four pill-count doc lines (PIN-8), and added Task 2.2 so End state 1 is a check, not a judgment (PIN-9).
- End state 3 limits the "past Learning" check to user-facing strings. Code comments and docs that name the mastery state keep the phrase. The plan interview said "no past Learning in lib/". A grep at `08d6d19` finds about 15 comment uses that describe the state, so only user-facing text changes.
- Phase 2 checkpoint 2026-12-31: Mark ruled the exact "Not grown yet" trigger (RULE-11) and added two merged-word gaps to Phase 4 (RULE-12). Tasks 4.2 and 4.3 and End state 8 hold them.
- Phase 3 checkpoint 2026-12-31: Phase 3 fixed the goal setup gap of RULE-12, so Task 4.3 keeps the skill list row and takes the two defects Phase 3 carried. Mark ruled that each "left Learning" string says "grown" (RULE-13). Task 4.4 and End state 9 hold it.

## Open decisions

None.
