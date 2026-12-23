# One app shell, and short paths to every Japanese learning task

Plan 3. The roadmap is `docs/roadmaps/2026-12-16-lessons-tree-and-sheet-upload.md`. Plan 2,
`docs/plans/2026-12-16-sheet-upload-and-extraction.md`, lands first. Converted by `/war-strategy` on
2026-12-20 from the draft of 2026-12-19 and its red team report
`docs/red-team/2026-12-19-navigation-and-journeys.md`.

**Evidence consumed**
- Code survey of `main` at `58fc7c1` (the same navigation code as plan 2's Phase 1 base `85407d0`) · read
- File survey for every work item at `58fc7c1`: lib files, tests that pump or assert them, routes in `nav.dart` · read
- Design canvas "HabitCrafts Lessons and Daily Practice", page "Navigation and journeys", version 1797739195-b46c · read
- Local prototype habitcrafts-prototype, branch `study/lessons-tree-sim` at `3dfeff4` · read
- Plan 2 with its D21 amendment (PR #517, branch `plan/plan2-tree-boards` at `463283c`) · read
- Red team report `docs/red-team/2026-12-19-navigation-and-journeys.md` · read
- Prior lessons (`war-memory` query): adopted-files rows for generated files, a nav tab under a pushed screen, CI's `dart format` check, the no-migration ruling · read

**Trials run**
- TRIAL-1 · sweep · 2026-12-20 · each End-state check run at `0886009`, red at base. End state 13 was added at the 2026-12-23 re-survey and is not trialed.

## Context — the gap / problem

Paths are counted in taps from signed-in Today.

- The signed-in bar is Today, Goals, Library, Progress, You (verified: `quiet_room_nav_bar.dart` at `58fc7c1`).
- The Japanese home (`QuietRoomJapaneseWidget`) has no link from any signed-in screen. Only `nav.dart` imports it (verified: grep at `58fc7c1`). It alone draws Welcome back (verified: `quiet_room_japanese_widget.dart` `build()` at `58fc7c1`).
- `/quietRoomTopics`, `/quietRoomWelcomeBack` and `/quietRoomSeedConfirm` have no caller (verified: grep at `58fc7c1`).
- Topics search has no link from a signed-in screen (verified: only the home embeds `topics_widget.dart` at `58fc7c1`).
- Two lesson systems never link: numbered lessons (`LessonsPathWidget`, `LessonPageWidget`) and sheet lessons (`LessonSessionPage`). No sheet lesson overview page exists (verified at `58fc7c1`).
- `session_widget.dart` imports `lessonTargetOf` from `lesson_page_widget.dart`, and `studied_toggle.dart` imports `openLessonPageRoute` (verified at `58fc7c1`).
- `ItemDef.lesson` equals `LessonSheet.number`, the number in a sheet id such as `L02` (verified: `lesson_model.dart`, `lesson_builder.dart` at `58fc7c1`).
- Lesson session cards have no Discuss toggle. Practice cards and the item page do (verified: `session_widget.dart`, `item_detail_widget.dart` at `58fc7c1`).
- Today's quiet links hold three drills, Discuss with Mari and Study record (verified: `JapaneseQuietLinks` in `quiet_room_today_widget.dart` at `58fc7c1`).
- Study record has entries on Today, Progress and You. Devices and Sign out sit on both You and the generated profile page (verified at `58fc7c1`).
- "See your tree" at a lesson's end uses `goNamed` (verified: `lesson_session_page.dart` `_seeTree()` at `58fc7c1`).
- Nothing sets the Shaky status, but 16 lib files name it (verified: `git grep -il shaky -- lib` at `58fc7c1`).
- Onboarding is 9 screens with sign-up. "What will you study?" is its material step. The first practice session is `openReviewSession` (verified: `onboarding_widget.dart`, `first_day_step.dart` at `58fc7c1`).
- The only learner string about dots is in `progress_dots_info.dart` (verified at `58fc7c1`).
- "Water" and "plant" appear in no lib file (verified: grep at `58fc7c1`). The prototype's Today shows them (verified: `study-tonight.js` at `3dfeff4`).
- The app records no usage data, so the ranks below are an estimate (user).

### Ranked paths

| Rank | Task | Taps now | Target |
|---|---|---|---|
| 1 | Daily practice, Start or Resume | 1 | 1 |
| 2 | Do the suggested lesson | 1 | 1, Start lesson |
| 3 | Choose another lesson | 2 | 2 |
| 4 | Speak a lesson | 5 | 2, All parts then Speak |
| 5 | Read a lesson's grammar | 4 | 2 |
| 6 | Word cards | 4 | 2 |
| 7 | Look up a word or pattern | no link | 2 + typing, Library then Search |
| 8 | Mark for Discuss with Mari, outside a session | 3, via the debug page | 2, from a lesson page |
| 9 | Mark for Discuss with Mari, in a lesson session | no toggle | 1 |
| 10 | Open the Discuss list | 1, faint link | 1 when N > 0, else 2 through Library |
| 11 | Review a lesson's due items | 4 | 2 |
| 12 | Open an item and Practice now | 3, via the debug page | 2 from a lesson page |
| 13 | Practice a topic | no link | 3 + typing, from Search |
| 14 | Open Your tree and a lesson | 3 | 2, through Today's Your tree card |
| 15 | Run a drill | 1, faint link | 2, Library's Practice tools |
| 16 | Goal tree, I did it | 1 to 2 | no change |

## Pivotal constraints

- Everything in plan 1's and plan 2's Pivotal constraints holds.
- Plan 2 lands whole before Phase 1 of this plan starts (user).
- The app is not live and Mark is its only user (user, ruling 2026-12-19). Retired routes, screens and fields are deleted, with no redirects, step migrations or old-data readers. Mark's own account loads after each phase.
- `nav.dart` and `profile_page_widget.dart` are FlutterFlow-generated. Each hand edit keeps its row in `docs/architecture/adopted-files.md` true (verified: rows at `58fc7c1`).
- CI runs a `dart format` check that no worker gate runs (verified: lesson `ci-runs-dart-format-check-that-no-worker-gate-runs`).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|---|---|---|---|
| D1 | One lesson system (OD1) | One page per sheet lesson. Grammar, Words, Speak and Review these are its parts, walked as a guided path with a Next after each. Library's Lessons chip lists sheet lessons. `LessonsPathWidget` and `LessonPageWidget` are deleted. | (user) 2026-12-19 | PIN-1→slice (T1, T4, T6) |
| D2 | Where search lives (OD2) | A Search chip in Library. No icon on Today. | (user) 2026-12-19 | PIN-2→slice (T1) |
| D3 | The old Japanese home (OD3) | Delete it and its route. Welcome back moves to Today's card. | (user) 2026-12-19 | PIN-3→slice (T3) |
| D4 | Drills (OD4) | Library's Practice tools, a section on Library's first view. | (user) 2026-12-19 | PIN-4→slice (T10) |
| D5 | Study record (OD5) | One entry, on Progress. Plan 2 Task 14 keeps it there. | (user) 2026-12-19 | PIN-5→slice (T9, T11) |
| D6 | Library's Japanese vocabulary card (OD6) | Removed. | (user) 2026-12-19 | PIN-6→slice (T1) |
| D7 | Two views of one list (OD7) | Keep both. Lessons is the list, Your tree is the picture. | (user) 2026-12-19 | PIN-7→context |
| D8 | Tree words (OD8) | Water and plant, each with its plain word beside it. | (user) 2026-12-19 | PIN-8→slice (T14) |
| D9 | One-screen start (OD9) | Sign-up, then What will you study?, then the first practice session. The habit is asked on Today, goals on the Goals tab. The welcome, level and tree steps are deleted. | (user) 2026-12-19 | PIN-9→slice (T13) |
| D10 | Dots or ticks (OD10) | Ticks in every learner string. | (user) 2026-12-19 | PIN-10→slice (T13) |
| D11 | Shaky (OD11) | Remove the Shaky filter and delete the Shaky status and field everywhere. | (user) 2026-12-19 | PIN-11→slice (T12) |
| D12 | Today's lesson card | Keeps Start lesson, which opens the session, and adds All parts, which opens the lesson page. | AI-declared, from the prototype at `3dfeff4` | PIN-12→slice (T5) |
| D13 | Discuss list at 0 | Today shows no Discuss link at 0. The list opens from Library's Practice tools. | AI-declared, from the prototype at `3dfeff4` | PIN-13→slice (T9, T10) |
| D14 | Phases | Ten phases, so that tasks in one phase share no file. Phases 1 and 2 fix the sheet upload bugs (#564 to #568) first. | (user) Q3, bugs added at the re-survey 2026-12-23 | PIN-14→context |
| D15 | Sheet lesson parts | The Grammar and Words parts reuse `QuietRoomGrammarWidget` and `QuietRoomLessonWidget`, opened with the sheet's number. | [assumed: the numbered screens key on `LessonSheet.number` — if wrong: Task 4 adds a number map] | PIN-15→slice (T4) |
| D17 | Sheet upload bugs | Each of #564 to #568 gets a task in Phases 1 and 2. A re-cut of sheet lessons may renumber them, which needs no migration because the app is not live. Done marks on Mark's account for an old lesson number then land on a different lesson, and Mark accepts that. Mark also rules that the whole plan runs now, before the design gaps, and accepts rework when their tasks land. | (user) 2026-12-23 | PIN-17→slice (T17 to T21) |
| D16 | "How your tree grows" | A short guide page, opened from each "i" note. | AI-declared, from the prototype's NJGuide board | PIN-16→slice (T13, T14) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|---|---|---|---|---|
| A1 | The numbered grammar and word screens open by `LessonSheet.number` | `ItemDef.lesson` equals `LessonSheet.number` at `58fc7c1` | Task 4 adds a map from sheet to numbered lesson | Task 4's test opens Grammar from `L02` |
| A2 | Plan 2 keeps the file paths named here | plan 2 Files lists | a task names a moved file | re-survey Files when plan 2 lands, before `/war` |
| A3 | Mark's account holds no data that needs the Shaky field | nothing sets it at `58fc7c1` | a stored state fails to load | backstop row 1 |

## Non-goals / deferred

- A new Progress page. Plan 2 keeps Progress as it is, and a later plan redesigns it (user).
- Usage tracking for the ranked paths.
- A search icon on Today (D2).
- Community. Its entry and style wait for design gap #559 (Mark, 2026-12-23).

## New domain terms · Recommended ADRs

- Sheet lesson page: the one page for a sheet lesson, with Start lesson and the four parts.
- Practice tools: the Library section that holds the drills and the Discuss list.
- ADRs: none. The deletes follow the not-live ruling.

## Commander's Intent

- **Purpose:** every Japanese study task meets its target in the Ranked paths table from Today (2 taps for most, more only where a search needs typing), inside one app shell, with no hidden or duplicate Japanese study screens. (user, amended 2026-12-23)
- **Method:** move entry points and delete what they replace. No change to the mastery rule, the replay fold or the event log, except deleting the unused Shaky value. (user)
- **Mechanism latitude:** widget structure, how the Library chips and the lesson page parts are built, file names for new widgets, and test fixtures are implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue. (user)
- **Binding guardrails:** the bar stays Today, Goals, Library, Progress, You · tabs switch with `goToQuietRoomTab` · retired routes and screens are deleted with no redirects · no change to the mastery rule, replay fold or event log beyond Shaky · every hand edit to a FlutterFlow file keeps its adopted-files row true. (user)
- **End state:**
  1. From signed-in Today, ranks 1 to 15 each take at most their target taps · check: `/c/src/flutter/bin/flutter test test/journey_taps_test.dart`.
  2. The Japanese home and the routes `/quietRoomJapanese`, `/quietRoomTopics`, `/quietRoomWelcomeBack` and `/quietRoomSeedConfirm` are gone · check: `git grep -nE "QuietRoomJapaneseWidget|quiet_room_japanese_widget|quietRoomJapanese|quietRoomTopics|quietRoomWelcomeBack|quietRoomSeedConfirm" -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo HOME-GONE`.
  3. Welcome back shows on Today's card for a returning learner · check: `/c/src/flutter/bin/flutter test test/today_welcome_back_test.dart`.
  4. Every lesson row, in Your tree and in Lessons, and Today's All parts open the one sheet lesson page · check: `/c/src/flutter/bin/flutter test test/sheet_lesson_page_test.dart test/lesson_rows_open_page_test.dart`.
  5. `LessonsPathWidget` and `LessonPageWidget` are gone · check: `git grep -nE "LessonsPathWidget|LessonPageWidget|lesson_page_widget|lessons_path_widget" -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo NUMBERED-GONE`.
  6. The Discuss toggle shows on lesson session cards, search item rows and lesson page item rows · check: `/c/src/flutter/bin/flutter test test/lesson_session_discuss_test.dart test/item_rows_discuss_test.dart`.
  7. Only Progress opens the Study record · check: `test "$(git grep -l "MasteryDebugWidget.routeName" -- lib | grep -v flutter_flow | tr '\n' ' ')" = "lib/quiet_room/goals/all_goals_widget.dart " && echo STUDY-RECORD-ONE`.
  8. Shaky is gone from lib · check: `git grep -niI "shaky" -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo SHAKY-GONE`.
  9. A new account opens its first practice session after one choice past sign-up, and no learner string says dots · check: `/c/src/flutter/bin/flutter test test/one_screen_start_test.dart`.
  10. Each tree term on Today and Your tree has an "i" that opens its note · check: `/c/src/flutter/bin/flutter test test/tree_terms_info_test.dart`.
  11. The profile page has no Devices and no Sign out · check: `/c/src/flutter/bin/flutter test test/profile_page_trim_test.dart`.
  12. Mark's account loads after each phase · backstop: row 1.
  13. Sheet upload bugs #564 to #568 are fixed: Home shows sheet lessons with no course, a failed sheet keeps its row, a deleted course leaves the phone, extraction gaps warn, and sheet lessons fit 10 to 15 minutes · check: `/c/src/flutter/bin/flutter test test/home_sheets_only_test.dart test/sheet_failed_row_test.dart test/course_deleted_test.dart test/lesson_builder_test.dart && (cd firebase/sheet_functions && npm test) && echo SHEET-BUGS-FIXED`.

## Build order (for /war)

Phase 1 (sheet fixes) → Phase 2 (sheet rows) → Phase 3 (shell) → Phase 4 (retire the home) → Phase 5 (lesson page) → Phase 6 (retire the numbered lessons) → Phase 7 (items and Discuss) → Phase 8 (tidy and Shaky) → Phase 9 (start and help) → Phase 10 (ship).

## Phase 1 — Sheet fixes

### Task 17: Home shows sheet lessons on an account with no course
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/review_page.dart`, `lib/components/pages/quiet_room_mastery/item_catalog.dart`, `test/own_sheet_items_test.dart`, `test/home_sheets_only_test.dart`
- Plan slice: fixes #564 for Home. `TonightPanel._resolve` calls `ItemCatalog.load()` first, which throws `CourseNoMaterial` on an account with sheets and no course, so Home shows `kPickMaterialLine`. Add a load that gives an empty catalog on `CourseNoMaterial`, and use it in `tonight_card.dart` and `review_page.dart`. Show `kPickMaterialLine` only when `launchLessons()` also finds no sheet. Never cache the empty fallback as the course catalog, so a course added later loads. The new `home_sheets_only_test.dart` injects no catalog, holds only ready sheets, and finds the lesson card. Library's half of #564 is Task 1's Lessons chip.
- Done when: `/c/src/flutter/bin/flutter test test/home_sheets_only_test.dart test/own_sheet_items_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 19: A deleted course leaves the phone
- Files: `lib/quiet_room/course_source.dart`, `lib/quiet_room/course_source_firebase.dart`, `test/course_deleted_test.dart`, `test/materials_test.dart`, `test/course_cache_hardening_test.dart`, `test/lesson_catalog_test.dart`
- Plan slice: fixes #566. Only when `manifestRead && manifest == null && materials == _MaterialsLoad.none`, so a materials read that fails (`notRead`) keeps the cache, delete the cached course files and their index entries, then throw `CourseNoMaterial`. Offline (`manifestRead` false) keeps the cached copy. `manifest()` treats a reply from Firestore's offline cache as offline, as `manifests()` does with `isFromCache`. The new `course_deleted_test.dart` covers the deleted, offline and failed-materials-read cases.
- Done when: `/c/src/flutter/bin/flutter test test/course_deleted_test.dart test/materials_test.dart test/course_cache_hardening_test.dart test/lesson_catalog_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 20: Extraction reports content it may have missed
- Files: `firebase/sheet_functions/prompt.md`, `firebase/sheet_functions/count_prompt.md`, `firebase/sheet_functions/lean.js`, `firebase/sheet_functions/extract.js`, `firebase/sheet_functions/lean.test.js`, `firebase/sheet_functions/extract.test.js`, `pipeline/jp/lean.py`, `pipeline/jp/tests/test_lean.py`, `pipeline/jp/tests/test_lean_cases.py`, `pipeline/jp/tests/fixtures/lean_cases.json`
- Plan slice: the server half of #567. After extraction, `extract.js` makes a second, count-only model call on the same pages with the same model, and records it in the sheet's usage as extraction does (Mark, 2026-12-23). That call returns the example sentences, items and table rows printed per sheet record. A count-only prompt lives beside `prompt.md`. A count check in both `lean.js` and `lean.py` takes the lean doc and those counts, `{items, examples, tableRows}` per sheet record, compares them with what each record holds, and writes each gap as a warning that starts with `count gap:`, with the same text in both languages. Add a count-gap case to the shared `lean_cases.json`.
- Done when: `(cd firebase/sheet_functions && npm test) && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_lean.py pipeline/jp/tests/test_lean_cases.py -q`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 21: Sheet lessons fit 10 to 15 minutes
- Files: `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/lesson_model.dart`, `test/lesson_builder_test.dart`, `test/learning_tree_test.dart`, `test/lesson_session_fit_test.dart`, `test/home_board_test.dart`, `test/lesson_launch_test.dart`, `test/library_tree_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/sheet_review_test.dart`
- Plan slice: fixes #568 in `_cut`. Split a block that runs past `_maxTries`: a pattern keeps only the words its own examples use, and a big table or example set splits across lessons. Merge a lesson under `kLessonMinMinutes` into the next one only when the sum stays within `_maxTries`, else keep it, and let the last lesson stand. Add `lesson_builder_test.dart` cases for the 4, 29, 3 split and the 1-item 16-minute lesson. Update the tests that assert lesson numbers or cut lines.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_builder_test.dart test/learning_tree_test.dart test/lesson_session_fit_test.dart test/home_board_test.dart test/lesson_launch_test.dart test/library_tree_test.dart test/quiet_room_today_tonight_test.dart test/sheet_review_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 2 — Sheet rows

### Task 18: Your tree and the review show failed and partial sheets
- Files: `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `test/sheet_failed_row_test.dart`, `test/sheet_review_test.dart`, `test/your_tree_test.dart`
- Plan slice: fixes #565 and the app half of #567. `SheetReviewer` also reads failed sheets (`kSheetFailed`). Your tree draws a row for each, with `kSheetFailedLine` and Try again. The review reads the material doc's `warnings` that Task 20 writes and shows a "Something may be missing" line when any warning starts with `count gap:`. The new `sheet_failed_row_test.dart` finds the failed row and its Try again.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_failed_row_test.dart test/sheet_review_test.dart test/your_tree_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 3 — One shell

### Task 1: Library becomes the study hub
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_mastery/topics_widget.dart`, `test/library_hub_test.dart`, `test/library_tree_test.dart`, `test/library_lessons_open_test.dart`, `test/quiet_room_cards_test.dart`, `test/topics_widget_test.dart`, `test/course_live_sync_test.dart`, `test/library_week_rows_test.dart`
- Plan slice: Library's chips become Your tree, Lessons, Search and Resources (PIN-2). The Search chip replaces the old search box, and Resources keeps its content (Mark, 2026-12-23). Search embeds `QuietRoomTopicsWidget` with no back button. The Lessons chip lists the sheet lessons, the same lessons Your tree draws (`courseLessonSheets()`), so an account with sheets and no course lists them (#564), and each row opens the lesson session for now (PIN-1). Remove `JapaneseLibraryCard` and the Lessons link to `LessonsPathWidget` (PIN-6). Update the tests that pump Library or check its chips, and drop `topics_widget_test.dart`'s `/quietRoomTopics` route check. The new `library_hub_test.dart` taps each chip.
- Done when: `/c/src/flutter/bin/flutter test test/library_hub_test.dart test/library_tree_test.dart test/library_lessons_open_test.dart test/quiet_room_cards_test.dart test/topics_widget_test.dart test/course_live_sync_test.dart test/library_week_rows_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 2: See your tree keeps Today on the stack
- Files: `lib/quiet_room/lessons/lesson_session_page.dart`, `test/your_tree_test.dart`
- Plan slice: `_seeTree()` pushes Your tree instead of `goNamed`, so Back returns to the screen beneath. Rewrite the `your_tree_test.dart` case that expects the screen beneath to be gone.
- Done when: `/c/src/flutter/bin/flutter test test/your_tree_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 4 — Retire the old home

### Task 3: Welcome back moves to Today, and the home is deleted
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart`, `lib/components/pages/quiet_room_mastery/topics_widget.dart`, `lib/quiet_room/goals/goal_source.dart`, `docs/testing/journeys.md`, `docs/architecture/adopted-files.md`, `docs/japanese-lessons.md`, `test/quiet_room_japanese_test.dart`, `test/today_welcome_back_test.dart`, `test/welcome_back_test.dart`, `test/discuss_test.dart`, `test/goal_source_seam_test.dart`, `test/lesson_launch_test.dart`, `test/lessons_path_test.dart`, `test/mastery_debug_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/signed_out_start_test.dart`, `test/quiet_room_today_links_test.dart`, `test/own_sheet_items_test.dart`, `test/seed_confirm_test.dart`, `test/core_skills_test.dart`, `test/home_cards_doc_test.dart`
- Plan slice: `TonightPanel` shows `WelcomeBackWidget` when `onLaunch` returns `LaunchDecision.welcomeBack`, as the home did (PIN-3). Move any symbol a kept file or test still needs out of `quiet_room_japanese_widget.dart`, then delete that file and `test/quiet_room_japanese_test.dart`. Remove the routes `/quietRoomJapanese`, `/quietRoomTopics`, `/quietRoomWelcomeBack` and `/quietRoomSeedConfirm` from `nav.dart`, and keep its adopted-files row true. `SeedConfirmWidget` stays, shown in place by `review_page.dart`, but loses its `routeName` and `routePath`. `QuietRoomTopicsWidget` and `WelcomeBackWidget` lose theirs too. Drop the Japanese home line from the `goal_source.dart` comment. Point `core_skills_test.dart`'s Home reader at the file that now loads the core skills on Today. Rewrite the Home row and paragraph of `docs/japanese-lessons.md` so `home_cards_doc_test.dart` and `core_skills_test.dart` still find their anchors. Drop deleted test names from the Covered by lists in `docs/testing/journeys.md`. Rewrite each listed test that pumps the home, including `own_sheet_items_test.dart`'s Japanese home cases. Fix the `docs/japanese-lessons.md` prose that `quiet_room_today_links_test.dart` reads. The new `today_welcome_back_test.dart` shows Welcome back on Today.
- Done when: `/c/src/flutter/bin/flutter test test/today_welcome_back_test.dart test/welcome_back_test.dart test/discuss_test.dart test/goal_source_seam_test.dart test/lesson_launch_test.dart test/lessons_path_test.dart test/mastery_debug_test.dart test/quiet_room_today_tonight_test.dart test/signed_out_start_test.dart test/quiet_room_today_links_test.dart test/own_sheet_items_test.dart test/seed_confirm_test.dart test/core_skills_test.dart test/home_cards_doc_test.dart test/library_tree_test.dart test/web_routes_smoke_test.dart && git grep -nE "QuietRoomJapaneseWidget|quiet_room_japanese_widget|quietRoomJapanese|quietRoomTopics|quietRoomWelcomeBack|quietRoomSeedConfirm" -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo HOME-GONE`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 5 — One lesson page

### Task 4: The sheet lesson page
- Files: `lib/quiet_room/lessons/sheet_lesson_page.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/adopted-files.md`, `lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart`, `test/sheet_lesson_page_test.dart`, `test/quiet_room_grammar_test.dart`
- Plan slice: a new page per sheet lesson, with its own route. It offers Start lesson, then Grammar, Words, Speak and Review these as a guided path with a Next after each part (PIN-1). Grammar and Words open `QuietRoomGrammarWidget` and `QuietRoomLessonWidget` with the sheet's number (PIN-15). Speak this lesson leaves the grammar screen and sits on this page. Item rows list the lesson's items. Register the route in `nav.dart` and keep its adopted-files row true.
- Done when: `/c/src/flutter/bin/flutter test test/sheet_lesson_page_test.dart test/quiet_room_grammar_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 5: Lesson rows and Today open the page
- Files: `lib/quiet_room/tree/your_tree_widget.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `docs/architecture/adopted-files.md`, `test/lesson_rows_open_page_test.dart`, `test/library_lessons_open_test.dart`, `test/library_tree_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/lesson_launch_test.dart`
- Plan slice: each lesson row in Your tree and in Library's Lessons chip opens the sheet lesson page. Today's lesson card keeps Start lesson and adds All parts, which opens the page (PIN-12). Keep each `adopted-files.md` row that describes a lesson row true.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_rows_open_page_test.dart test/library_lessons_open_test.dart test/library_tree_test.dart test/quiet_room_today_tonight_test.dart test/lesson_launch_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: [4]
- target repo: superproject

## Phase 6 — Retire the numbered lessons

### Task 6: Delete the numbered lesson screens
- Files: `lib/components/pages/quiet_room_mastery/lessons_path_widget.dart`, `lib/components/pages/quiet_room_mastery/lesson_page_widget.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/components/pages/quiet_room_mastery/studied_toggle.dart`, `lib/quiet_room/goals/goal_source.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/adopted-files.md`, `docs/japanese-lessons.md`, `docs/testing/journeys.md`, `test/lesson_page_test.dart`, `test/lessons_path_test.dart`, `test/class_notes_course_test.dart`, `test/goal_source_seam_test.dart`, `test/studied_test.dart`, `test/session_widget_test.dart`, `test/topics_widget_test.dart`, `test/web_routes_smoke_test.dart`, `test/library_lessons_open_test.dart`, `test/library_tree_test.dart`
- Plan slice: delete `LessonsPathWidget`, `LessonPageWidget`, their routes and the route use of `kPathFirstGrammarLesson` (PIN-1). `lessonTargetOf` moves to `session_widget.dart` and points at the sheet lesson page. `openLessonPageRoute` moves out of `lesson_page_widget.dart` (for example into `studied_toggle.dart`) and opens the sheet lesson page. Fix the `goal_source.dart` comment that names `LessonPageWidget`. Rewrite `library_lessons_open_test.dart`'s studied-sheet cases to expect the sheet lesson page. Replace the Lessons and Lesson page rows and the `lessonTargetOf` note in `docs/japanese-lessons.md`, and drop deleted test names from the Covered by lists in `docs/testing/journeys.md`. Delete `lesson_page_test.dart` and `lessons_path_test.dart`, and rewrite the other listed tests.
- Done when: `/c/src/flutter/bin/flutter test test/class_notes_course_test.dart test/goal_source_seam_test.dart test/studied_test.dart test/session_widget_test.dart test/topics_widget_test.dart test/web_routes_smoke_test.dart test/library_lessons_open_test.dart test/library_tree_test.dart && git grep -nE "LessonsPathWidget|LessonPageWidget|lesson_page_widget|lessons_path_widget" -- lib test docs/japanese-lessons.md; test $? -eq 1 && echo NUMBERED-GONE`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 7 — Items and Discuss with Mari

### Task 7: Discuss toggle on lesson session cards
- Files: `lib/quiet_room/lessons/lesson_session_widget.dart`, `test/lesson_session_discuss_test.dart`, `test/lesson_session_test.dart`
- Plan slice: each lesson session card shows `DiscussToggle` for its item, as practice cards do.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_session_discuss_test.dart test/lesson_session_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 8: Item rows open the item page and carry the toggle
- Files: `lib/components/pages/quiet_room_mastery/topics_widget.dart`, `lib/quiet_room/lessons/sheet_lesson_page.dart`, `test/item_rows_discuss_test.dart`, `test/topics_widget_test.dart`, `test/sheet_lesson_page_test.dart`
- Plan slice: item rows in Search and on the sheet lesson page open the item page and show `DiscussToggle` for the row's item.
- Done when: `/c/src/flutter/bin/flutter test test/item_rows_discuss_test.dart test/topics_widget_test.dart test/sheet_lesson_page_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 9: Today loses the quiet links and gains the Discuss count
- Files: `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `test/quiet_room_today_links_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/quiet_room_nav_test.dart`
- Plan slice: delete `JapaneseQuietLinks`, which removes Today's drills, Discuss and Study record links (PIN-5). The practice card shows "Discuss with Mari (N)" when N is above 0, and nothing at 0 (PIN-13).
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_today_links_test.dart test/quiet_room_today_tonight_test.dart test/quiet_room_nav_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: [10]
- target repo: superproject

### Task 10: Library's Practice tools
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `test/library_practice_tools_test.dart`, `test/library_tree_test.dart`
- Plan slice: a Practice tools section on Library's first view holds the three drills and the Discuss list (PIN-4, PIN-13).
- Done when: `/c/src/flutter/bin/flutter test test/library_practice_tools_test.dart test/library_tree_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 8 — Tidy and Shaky

### Task 11: You and the profile page lose their duplicates
- Files: `lib/quiet_room/you_widget.dart`, `lib/components/pages/profile_page/profile_page_widget.dart`, `docs/architecture/adopted-files.md`, `test/profile_page_trim_test.dart`, `test/you_page_test.dart`, `test/delete_account_test.dart`, `test/jp_sync_host_test.dart`
- Plan slice: You loses its Study record row (PIN-5). The profile page loses Devices and Sign out, which stay on You. Keep the profile page's adopted-files row true, and point the sign-out source checks in `you_page_test.dart` and `delete_account_test.dart` at You's sign-out.
- Done when: `/c/src/flutter/bin/flutter test test/profile_page_trim_test.dart test/you_page_test.dart test/delete_account_test.dart test/jp_sync_host_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 12: Delete Shaky
- Files: `lib/components/pages/quiet_room_mastery/mastery_rule.dart`, `lib/components/pages/quiet_room_mastery/check_scheduler.dart`, `lib/components/pages/quiet_room_mastery/jp_store.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/components/pages/quiet_room_mastery/probe_widgets.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_mastery/topic_index.dart`, `lib/components/pages/quiet_room_mastery/topic_page_widget.dart`, `lib/components/pages/quiet_room_mastery/topics_widget.dart`, `lib/components/pages/quiet_room_mastery/mastery_debug_widget.dart`, `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/skill_detail_widget.dart`, `lib/quiet_room/tree/learning_tree.dart`, `docs/japanese-lessons.md`, `test/mastery_rule_test.dart`, `test/topics_widget_test.dart`, `test/topic_index_test.dart`, `test/welcome_back_test.dart`, `test/mastery_debug_test.dart`, `test/item_detail_test.dart`, `test/probe_widgets_test.dart`, `test/session_widget_test.dart`, `test/goal_tree_test.dart`, `test/learning_tree_test.dart`, `test/lesson_source_fold_test.dart`, `test/support/synthetic_learner.dart`, `test/item_page_board_test.dart`
- Plan slice: delete `MasteryStatus.shaky`, `MasteryState.shakyOn`, its JSON key, `BrowseSet.shaky`, `TopicCounts.shaky` and every reader (PIN-11). The fold and the rule logic do not change. Fix the Shaky lines in `docs/japanese-lessons.md`. Grep `shaky` across `lib` and `test`, and handle every match, including files this list misses, such as plan 2's `item_page_board_test.dart`.
- Done when: `/c/src/flutter/bin/flutter test test/mastery_rule_test.dart test/topics_widget_test.dart test/topic_index_test.dart test/welcome_back_test.dart test/mastery_debug_test.dart test/item_detail_test.dart test/probe_widgets_test.dart test/session_widget_test.dart test/goal_tree_test.dart test/learning_tree_test.dart test/lesson_source_fold_test.dart test/item_page_board_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Phase 9 — One-screen start and help in place

### Task 13: One-screen start, ticks, and How your tree grows
- Files: `lib/quiet_room/onboarding/onboarding_widget.dart`, `lib/quiet_room/onboarding/onboarding_state.dart`, `lib/quiet_room/onboarding/goal_steps.dart`, `lib/quiet_room/onboarding/first_day_step.dart`, `lib/quiet_room/onboarding/material_step.dart`, `lib/quiet_room/progress_dots_info.dart`, `lib/quiet_room/tree/tree_guide_page.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/adopted-files.md`, `test/one_screen_start_test.dart`, `test/onboarding_flow_test.dart`, `test/onboarding_gate_test.dart`, `test/onboarding_goal_steps_test.dart`, `test/onboarding_first_day_test.dart`, `test/nav_register_onboarding_steps_test.dart`, `test/sheet_upload_test.dart`
- Plan slice: after sign-up, onboarding asks only What will you study?, then opens the first practice session (PIN-9). Delete the welcome, level and tree steps, and take the habit and goal steps out of the first run. Every learner string says ticks, not dots (PIN-10). Add the "How your tree grows" page and its route (PIN-16). Keep the `nav.dart` adopted-files row true.
- Done when: `/c/src/flutter/bin/flutter test test/one_screen_start_test.dart test/onboarding_flow_test.dart test/onboarding_gate_test.dart test/onboarding_goal_steps_test.dart test/onboarding_first_day_test.dart test/nav_register_onboarding_steps_test.dart test/sheet_upload_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 14: Tree words and "i" notes on Today and Your tree
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/tree_term_info.dart`, `GLOSSARY.md`, `test/tree_terms_info_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/your_tree_test.dart`
- Plan slice: Today's practice card reads "N to water" and "M to plant", each with its plain word beside it (PIN-8). Each tree term on Today and Your tree, water, plant and the stage names, has an "i" that opens a short note with a link to How your tree grows (PIN-16). Today asks for the study habit once, as the prototype's "when" card does. One first-run tip shows once on Today. Keep plan 2's D21 stage names as `stageName()` shows them (Seed, Sapling, Young tree, Fruit, Full tree). `ItemStage` keeps bud, petals and blossom as stored names. Add water and plant to `GLOSSARY.md` and leave its stage rows for the terminology update before plan 4.
- Done when: `/c/src/flutter/bin/flutter test test/tree_terms_info_test.dart test/quiet_room_today_tonight_test.dart test/your_tree_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: [13]
- target repo: superproject

## Phase 10 — Ship

### Task 15: The journey walk test
- Files: `test/journey_taps_test.dart`
- Plan slice: one widget test walks ranks 1 to 15 from signed-in Today and asserts each path's tap count is at most its target.
- Done when: `/c/src/flutter/bin/flutter test test/journey_taps_test.dart`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

### Task 16: Docs, version and release notes
- Files: `docs/architecture/03-navigation.md`, `docs/architecture/02-module-map.md`, `docs/architecture/README.md`, `docs/testing/journeys.md`, `docs/japanese-lessons.md`, `pubspec.yaml`
- Plan slice: rewrite the navigation docs for the new shell. They name no route or page count, including the `requireAuth` line in `03-navigation.md` and the counts in `README.md`, and point at `lib/flutter_flow/nav/nav.dart` instead. Other counts in `02-module-map.md` (files, functions) are out of scope and may stay stale. The what-is-new section names no version number. Bump to the next free patch above the live base, keeping the pre-release tag form and raising the build number. Add a short what-is-new section to `docs/japanese-lessons.md`.
- Done when: `/c/src/flutter/bin/flutter test test/library_tree_test.dart test/home_cards_doc_test.dart test/core_skills_test.dart test/fill_card_cue_test.dart && git grep -niE "[0-9]+ (routes|pages)|(routes|pages)[^a-z]{0,3}[0-9]+" -- docs/architecture/03-navigation.md docs/architecture/02-module-map.md docs/architecture/README.md; test $? -eq 1 && echo NO-ROUTE-COUNT`
- requiresTest: true
- requiresPackaging: true
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- Mark's account loads on the phone and on the web after each phase, and after Phase 1 its sheet lessons show the new cut (stale done marks accepted, D17) · why deferred: needs his real data · runner: Mark, after each phase lands.
- A phone walk of ranks 1 to 15 matches the target column · why deferred: needs a device · runner: Mark, after Phase 10.

## Notes / conscious deviations

- Phases split on shared files: `nav.dart` (Tasks 3, 4, 6, 13), `quiet_room_library_widget.dart` (Tasks 1, 5, 10), `tonight_card.dart` (Tasks 17, 3, 5, 9, 12, 14) and several tests. Each sits in one task per phase.
- Task 8 edits `sheet_lesson_page.dart`, which Task 4 creates in an earlier phase.
- Task 9 carries `deps: [10]`, so the drills and the Discuss list reach Library before Today drops them.
- Task 14 reads the guide page route that Task 13 adds, so it carries `deps: [13]`.
- Task 16 de-mirrors the route count: the docs point at `nav.dart`, and its check asserts no count remains.
- Files were measured at `58fc7c1` and re-surveyed at `c7c3c20`, after plan 2 landed (A2). The re-survey added `library_week_rows_test.dart` (T1), `seed_confirm_widget.dart`, `seed_confirm_test.dart` and `own_sheet_items_test.dart` (T3), `goal_source.dart` (T6), `item_page_board_test.dart` (T12), and `material_step.dart` and `sheet_upload_test.dart` (T13).

## Open decisions

- **Design gaps join this plan (Mark, 2026-12-23).** The phone test of build 1.4.2-sheets found them:
  - #559: Community still uses the old design style, and the new design has no Community entry.
  - #560: the app gives no way to delete a lesson, a study sheet or a course.
  - #562: the sheet upload waiting page has no animation.
  - #563: the sheet review rows on Your tree do not name their sheet.
  - #569: the upload flow has no step strip and no Crop step (board AddMaterial).
  - #570: the sheet review is a flat list, not by page region with the page photo (board AddMaterial).
  - #571: the sheet review shows no failed page inline (board AddMaterial).
  - #572: Your tree drops Add a sheet after the first sheet (board LTSheets).
  - #573: sheet branches do not name their source and date (board LTSheets).

  Mark ruled the order: update the target design first, then the prototype, then implement. So no design gap gets a task yet. After the design and prototype updates, add their tasks here, then run the Files re-survey (A2) and `/red-team` before `/war`.

- **Bugs from the sheet upload test (2026-12-23, build 81): resolved at the re-survey.** Tasks 17 to 21 in Phases 1 and 2 fix them:
  - #564: Home and Library never show uploaded sheets.
  - #565: a failed sheet disappears, so Try again cannot be reached.
  - #566: a deleted course stays on the phone from its saved copy.
  - #567: sheet extraction drops sentences and items silently.
  - #568: sheet lessons miss the 10 to 15 minute size.

- **Tree words against plan 2's stages: resolved (Mark, 2026-12-23).** Plan 2's stage names stay for now (Seed, Sapling, Young tree, Fruit, Full tree on screen, `ItemStage` bud, petals and blossom in code), so Task 14 keeps them. The design is moving toward a tree and branch picture, so the target design's terms get updated before plan 4.

- **Red team rulings (Mark, 2026-12-23).** The whole plan runs with `/war` now, and the design gap tasks rework Library, Your tree and the upload flow later. Task 21's stale done marks are accepted. Task 20 uses a second, count-only model call. Library keeps Resources as a fourth chip. The Purpose is scoped to the Ranked paths targets and to the Japanese study screens, and Community is a non-goal.
