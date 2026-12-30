# Two trees and design gaps: one tree design, skills that hold lessons, and a TestFlight release

budget-check: not asked (no usage surface)

**Evidence consumed** (one row per linked artifact):
- `docs/design/lessons-and-learning-tree.md` at `49ead3e` · read in full
- `docs/opm-sheet-extraction.md` SD4 Skill Mapping and Lesson Splitting at `49ead3e` · read
- issues #626, #493, #559, #609, #638, #639, #640, #641, #642, #572, #573 (2026-12-26) · read in full
- issue #560 (2026-12-26) · read in full, moved to its own Delete plan by red-team ruling
- #609 Evidence artifacts: the security-seat audit finding at `ebb5a1c` and the landing commit `d5b65bf` · unread — #609's body quotes the finding in full, and the plan builds only the guard test #609 asks for
- issues #643, #645 and #646 (2026-12-27) · read, filed during this plan's interview and red-team
- red-team report `docs/red-team/2026-12-27-two-trees-and-design-gaps.md` · read (rounds 1 to 3 drove the patches and the round 3 rulings)
- issues #562, #569, #570, #571 (2026-12-26) · read in full, moved to the upload-flow plan
- `.github/workflows/ios-compile.yml` at `49ead3e` · read
- `lib/quiet_room/lessons/lesson_model.dart`, `lib/quiet_room/lessons/lesson_builder.dart` at `49ead3e` · read in part
- `test/navigation_docs_test.dart`, `test/opm_goals_sync_test.dart`, `test/quest_log_test.dart` at `49ead3e` · read in part
- `ios/Runner.xcodeproj/project.pbxproj`, `pipeline/jp/build_qr_apk.sh`, `lib/quiet_room/materials.dart` at `49ead3e` · read in part
- `lib/quiet_room/goals/goal_model.dart` (`CoreSkill`, `SmallGoal`), `lib/quiet_room/sheets/goal_linking_widget.dart`, `firebase/firestore.rules` (`jp_materials`) at `49ead3e` · read in part
- `lib/quiet_room/course_source_firebase.dart` (`ReadySheets.sheets`), `lib/components/pages/quiet_room_mastery/core_skills.dart` (`coreSkillsOf`), and every `lib/` file holding "Your tree" (`git grep`) at `49ead3e` · read in part
- GitHub milestone 1 "Next plan: two trees and design gaps" · read

**Trials run**:
- None — no fork qualified. Every fork was a preference the operator ruled, and the code facts came from reads at `49ead3e`.

## Context — the gap / problem

The app draws a tree in four widgets with four copies of trunk code (verified: `git grep -i trunk lib/` gives 53 hits across `goal_tree_widget.dart`, `north_star_tree_widget.dart`, `starter_tree_widget.dart` and `your_tree_widget.dart` at `49ead3e`). The design now names two trees: the Big tree (goals as branches) and the Little tree (skills as branches, each skill holding its lessons) (verified: `docs/design/lessons-and-learning-tree.md` "Two trees, one design" at `49ead3e`).

A lesson holds no skill today, so the Little tree cannot place a lesson inside its skill (verified: `lesson_model.dart` at `49ead3e` has no skill field). Lessons are built on the device from the course files by `lesson_builder.dart` (verified: `lesson_builder.dart` header at `49ead3e`).

Milestone 1 holds 16 design gaps (verified: GitHub milestone 1 (2026-12-26)). This plan takes 11 of them. The 4 upload-flow gaps (#562, #569, #570, #571) go to a second plan that runs after this one, and Delete (#560) goes to its own plan (user).

The lesson builder is pure. Its loaders `loadLessonSheets`, `courseLessonSheets` and `withReadySheets` are async, and seven screens call them (verified: `lesson_builder.dart` at `49ead3e`). The builder's loaders receive only `LeanSheet`s: the material records are read in `ReadySheets.sheets()`, which keeps only the ready sheet ids (verified: `withReadySheets` in `lesson_builder.dart` and `ReadySheets.sheets` in `course_source_firebase.dart` at `49ead3e`). An uploaded sheet's item ids come from the sheet id, so they never match the course ids in `SmallGoal.itemIds` (verified: `lesson_builder.dart` and `goal_model.dart` at `49ead3e`). The Big tree has five fixed core skills, but `coreSkillsOf` counts an own-sheet item only toward Listening, and Kanji counts no own-sheet item (verified: `CoreSkill` in `goal_model.dart` and `coreSkillsOf` in `core_skills.dart` at `49ead3e`, red-team round 3). The name "Your tree" sits in 20 `lib/` files and 8 current docs, and does not say which tree it means (verified: `git grep "Your tree"` at `49ead3e`). Sheets and skills carry no topic field (verified: `LeanSheet` and `SmallGoal` at `49ead3e`). Extraction assumes every sheet is Japanese and records no subject (verified: `firebase/sheet_functions/prompt.md` at `49ead3e`). Skill trees exist only for vetted subjects, and only Japanese is vetted now (user, ruling of 2026-12-27).

The release ends with an Android phone build, the web deploy and a signed iOS build uploaded to TestFlight (user). The repo builds iOS only without signing today (verified: `.github/workflows/ios-compile.yml` at `49ead3e`). The iOS project holds two signed targets: the app and the ImageNotification extension, each with its own bundle id (verified: `project.pbxproj` at `49ead3e`). The operator holds an Apple developer account and the old HabitCrafts app record (user).

## Pivotal constraints

- The stored `ItemStage` names stay. The screens use Seed, Sapling, Young tree, Fruit and Full tree (user, ruling of 2026-12-26).
- The app is not live and the operator is its only user, so the plan carries no data migration (user, memory note of 2026-12-19).
- Signing keys for iOS live only in GitHub secrets (user).
- No phone install before CI is green (user, standing rule).
- Uploads are never blocked. A sheet in an unvetted subject uploads, and its skill tree waits for the subject (user, ruling of 2026-12-27).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Plan scope | Two plans. This plan takes the two trees and navigation gaps. The upload flow (#562, #569, #570, #571) is the next plan. | (user) Q1 | PIN-1→guardrail |
| D2 | How a lesson knows its skill | A nullable skill field on the lesson. `buildLeanSheets` takes an optional item-to-skill map, empty by default, so its callers still compile. `ReadySheets.sheets()` returns a `ReadySheet` that pairs each `LeanSheet` with its `skillOf` map and subject, read from the same material record. `withReadySheets` takes a `ReadySheet` reader and passes the map on. `courseLessonSheets`, `replayLookup` and `relaunch.dart` pass a `ReadySheet` reader. `readySheetLean` and `readySheetLeanStrict` stay as shims that return only the `LeanSheet`s. A missing or bad field gives an empty map. A lesson gets the skill most of its items share. A tie goes to the tied skill that comes first in the lesson's item order, and the sheet skill votes like any skill. The #568 cut rules stay. | (user) Q2, amended by red-team rulings 2 and 5, and rounds 3 and 4 (2026-12-27) | PIN-2→slice (T2.1) |
| D3 | How an item gets its Little tree skill | An AI sort, Japanese only. When the learner taps Link in the goal offer, a cloud function sends the linked goals' small goals and the sheet's items to the AI model. The model names a small goal for each item, or none. The app saves the result as `skillOf` on the material record, beside `goalIds`. Items with none go to the sheet skill. An upload has one sheet skill per sheet theme, named after the upload's title, and all its pages share it. Inside the sheet skill, words and kanji group under Vocabulary, and patterns, sentences and table rows group under Grammar. A failed or slow call puts every item in the sheet skill, so a link never fails. Not now saves no map. A goal picked at Add a sheet pre-selects the offer, so Link and the sort still run. No relink action is built: the operator is the only user, and backstop row 7 links the operator's sheets after the merge. A course item matches by its catalog id in `SmallGoal.itemIds`, and an item in two small goals takes the first in goal order. An unmatched course item aligns with its subject's Big tree only: it goes to no sheet skill and does not vote. A course lesson with no matched item shows on no Little tree. The sheet skill shows on every linked goal's Little tree. The Little tree reads the goals and builds the course map with a pure function. The builder saves nothing. | (user) Q3, amended by red-team rulings 2 and 5, and round 3 and 4 rulings (2026-12-27) | PIN-3→slice (T2.1) ‡ |
| D4 | Progress order (#641) | Progress moves Core skills above the goal sections. The headings stay. The board's two headings change to match the app. | (user) Q4, red-team ruling 3 (2026-12-27) | PIN-4→slice (T2.2) |
| D5 | Community (#559) | A guard test fails if the Quiet Room nav bar or the You page links to Community. The legacy `/progressPage` route is out of scope. | (user) Q5 · [assumed: the legacy page is unreachable from the Quiet Room — if wrong: a Community tab stays reachable through it] | PIN-5→slice (T1.4) |
| D6 | Release | A last phase: Android phone build, web deploy and a TestFlight upload. | (user) Q6, Q7 | PIN-6→slice (T6.1) |
| D7 | iOS app record | TestFlight uploads go to the old HabitCrafts record, bundle id `com.reddevinc.habitcrafts`. The public launch choice is issue #643. | (user) Q8 | PIN-7→guardrail |
| D8 | Failure signs | Trunk drawing outside the shared file, a lesson with no skill branch, an old tree page still reachable, a sign-out that skips the sync wipe. | (user) Q9 | PIN-8→end-state |
| D9 | Builder's choice and floor | As listed under Mechanism latitude and Binding guardrails. | (user) Q10 | PIN-9→guardrail |
| D10 | Shared trunk scope | The two kept tree widgets use the shared trunk file. The two retiring widgets are deleted in Phase 3 rather than moved first. | [assumed: moving code that Phase 3 deletes is waste — if wrong: #626 Done-when names all four widgets, and the End state 1 test runs after Phase 3] | PIN-10→slice (T1.1) |
| D12 | Delete (#560) | Moves to its own plan, with a sync design for deletes. | (user) red-team ruling 1 (2026-12-27) | PIN-12→guardrail |
| D13 | Subjects | Each skill belongs to one subject. Each sheet record gets a subject field, read as Japanese when absent. A Little tree for a sheet in an unvetted subject shows "Not yet available for this subject" and a Request button. A request saves a record under the account. A skill's subject comes from its sheet and is not stored. Course sheets read as Japanese. Every subject will ship its own Big tree, and onboarding will later recommend big goals per subject; this plan builds Japanese only. Subject detection goes to the upload-flow plan. The vetted subjects list is #645. | (user) red-team ruling 2 (2026-12-27) | PIN-13→slice (T2.1, T2.2, T2.3) ‡ |
| D14 | #572 and #573 | Library > Lessons always shows Add a sheet at the top, and each sheet row shows its source file and date. | (user) red-team ruling 4 (2026-12-27) | PIN-14→slice (T4.1) |
| D15 | Retired file helpers | `sheetBranchTitle`, `treeGoalsOf` and `kYourTreeTitle` move to a kept file, `lib/quiet_room/tree/tree_labels.dart`. `learning_tree.dart` (the tree model) stays. Task 3.1 keeps their values, and Task 5.1 renames them (PIN-20). | AI-declared, red-team rounds 1 and 2 | PIN-15→slice (T3.1) |
| D20 | Tree names | The two trees are named Big tree (the subject tree: goals as branches, fixed core skills) and Little tree (one goal's tree: skills as branches, lessons inside). Every "Your tree" in `lib/` and the current docs becomes one of the two. The Home card, the lesson session's tree button and panel, and See your tree name the Little tree. "How your tree grows" stays, because it covers both trees. | (user) red-team round 3 ruling (2026-12-27) | PIN-20→slice (T5.1) ‡ |
| D16 | iOS version | The TestFlight workflow passes a numeric build name: the higher of the pubspec `x.y.z` and the next patch above the App Store Connect highest version. The build number is the App Store Connect highest build plus one. Any `-suffix` is dropped. The lookup uses fastlane or the App Store Connect API. | AI-declared, red-team round 1 | PIN-16→slice (T1.5) |
| D17 | North star link | `kUpToNorthStarLine` changes from "Up to your north star" to "Up to your goals", to match the new page title. | AI-declared, red-team round 1 | PIN-17→slice (T2.2) |
| D18 | Big tree skills | The Big tree keeps its five fixed core skills: Words, Kanji, Grammar, Listening and Conversation. An item joins one by its kind. `coreSkillsOf` counts own-sheet items by kind: a word to Words, a kanji to Kanji, a grammar pattern, sentence or table row to Grammar. `ownSheetItems` keeps the kanji kind on each own-sheet item, so the count can tell a kanji from a word. Listening keeps its hear-card rule. This plan adds no Big tree skill. | (user) red-team ruling 5 and round 3 ruling (2026-12-27) | PIN-18→guardrail, slice (T3.3) |
| D19 | Skill mapping view | A view to see and remove the AI sort is a far roadmap item, #646. | (user) red-team ruling 5 (2026-12-27) | PIN-19→guardrail |
| D11 | Starter tree data | `starter_tree.dart` (the template data) stays, because the goals OPM sync test reads it. Only the StarterTree screen and its route retire. | (verified: `test/opm_goals_sync_test.dart` imports it at `49ead3e`) | PIN-11→slice (T3.1) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Every lesson on the Little tree passes through `lesson_builder.dart`, so the skill map input covers old sheets too | `lesson_builder.dart` and its seven callers at `49ead3e` | A lesson built elsewhere shows with no skill | End state 2's test |
| A2 | Every sheet uploaded so far is Japanese, so a missing subject field reads as Japanese | (user) only Japanese is vetted, and extraction assumes Japanese | A non-Japanese sheet shows a Japanese tree until subject detection lands | the upload-flow plan's subject detection |
| A3 | The old app record accepts a new build under `com.reddevinc.habitcrafts`, and the extension App ID `com.reddevinc.habitcrafts.ImageNotification` registers under the same team | (user) the record exists | TestFlight upload refused | backstop row 1 |
| A4 | GitHub macOS runner minutes cover one or two TestFlight builds a month | `ios-compile.yml` header: about 150 minutes a run against 2,000 a month | A blocked upload | backstop row 1 |
| A5 | The AI model sorts a sheet's words and grammar into the right goal skills most of the time | the extraction step already uses the same model for Japanese | Lessons sit under the wrong skill until #646 lets the learner fix them | backstop rows 6 and 7 |

## Non-goals / deferred

- The upload flow: #562 (wait page), #569 (step strip and Crop), #570 (review by page region), #571 (failed page inline). These go to the next plan.
- The public iOS launch choice, old record or new record (#643).
- Delete of a lesson, a sheet or the course (#560): its own plan, with a sync design for deletes.
- Subject detection at extraction: the upload-flow plan.
- The vetted subjects list and its checks (#645).
- The legacy `/progressPage` route and its old Community tab.
- Community screens stay as they are, reachable only by app link.
- A view to see and remove the AI sort (#646), a far roadmap item.
- A relink action for old sheets. Backstop row 7 links the operator's sheets once.
- Big trees for other subjects, and recommended big goals at onboarding.

## New domain terms · Recommended ADRs

- **Big tree:** the subject's tree, with the north star trunk and goals as branches, on the Goals tab. Its core skills are fixed.
- **Little tree:** one goal's tree, with skills as branches, each skill holding its lessons.
- **Lesson pill:** one lesson inside a skill branch, in one of four states with a legend.
- **Subject:** the field of study a sheet and its skills belong to, such as Japanese. A vetted subject has a skill tree.
- **Skill map:** the item-to-skill table (`skillOf`) saved on a sheet's material record at goal linking, which the builder takes as input.
- **Sheet skill:** the Little tree skill named after a sheet, which holds the sheet's items the AI sort placed nowhere.

Recommended ADR: none.

## Commander's Intent

- **Purpose:** the learner sees one tree design at two zoom levels, each skill holds its lessons, a sheet in an unvetted subject says so, and the milestone 1 tree and navigation gaps close.
- **Method:** build one shared trunk file first. Then give every lesson a skill: the Big tree keeps its fixed core skills and counts own-sheet items by kind, and an AI sort places Little tree skills at goal linking, for Japanese only. Then retire the old tree pages. Then move sheet management to Library > Lessons. Then rename every "Your tree" to Big tree or Little tree. Then release to the phone, the web and TestFlight.
- **Mechanism latitude:** the code shape of the shared trunk file and its painter, where the skill match code lives, the golden test fixtures (saved reference images for screen tests), and the TestFlight upload tool (fastlane or the App Store Connect API), and the AI sort's prompt wording are implementer's choice; substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:**
  - The stored `ItemStage` names stay. The screens use Seed, Sapling, Young tree, Fruit and Full tree.
  - Constants stay named in docs, never given as values. The one exception is user-facing text that a test pins to its constant.
  - Every sign-out goes through `JpSyncHost.signOut`.
  - A hand edit to a generated file gets a row in `docs/architecture/adopted-files.md`.
  - Signing keys live only in GitHub secrets, never in the repo.
  - No phone install before CI is green.
  - TestFlight uploads go to the old app record (PIN-7).
  - This plan holds the two trees and navigation gaps only. The upload flow waits for the next plan (PIN-1).
  - The builder's choice list and this floor stand as ruled (PIN-9).
  - Delete stays out of this plan (PIN-12).
  - The skill mapping view (#646) stays out of this plan (PIN-19).
  - The lesson builder stays pure: it saves nothing.
  - Skill mapping runs only for a vetted subject, and only Japanese is vetted (PIN-13).
  - The Big tree skills stay fixed (PIN-18).
  - A failed AI sort never blocks a link: the items go to the sheet skill.
  - The two trees are named Big tree and Little tree (PIN-20).
- **End state** (End states 1, 2, 3 and 4 carry the failure signs, PIN-8):
  1. Trunk drawing lives only in the shared tree file, with no exempt file left · check: `flutter test test/tree_trunk_test.dart`.
  2. Every lesson on the Little tree sits inside a skill branch, the four pill states show with a legend, and a sheet in an unvetted subject shows "Not yet available for this subject" with a Request button · check: `flutter test test/skill_mapping_test.dart test/goal_tree_test.dart`.
  3. The StarterTree and YourTree (LTSheets) pages and routes are gone · check: `flutter test test/navigation_docs_test.dart test/old_trees_retired_test.dart`.
  4. Outside `lib/auth/`, only `lib/quiet_room/you_widget.dart` calls `authManager.signOut(`, and that file calls `JpSyncHost.instance.signOut` · check: `flutter test test/sign_out_guard_test.dart`.
  5. The Quiet Room nav bar and the You page link to no Community page · check: `flutter test test/community_hidden_test.dart`.
  6. A subject request saves a record under the signed-in account, and the rules refuse every other account · check: `npm --prefix firebase/rules-tests test`.
  7. Goals shows the Big tree titled "Your goals" with "+ Add a goal or a skill", the old title is gone, and Progress shows Core skills above the goal sections · check: `flutter test test/north_star_tree_test.dart test/quest_log_test.dart test/goal_tree_test.dart test/main_quest_short_term_test.dart`.
  8. Today shows Conjugation, Verb pairs, Numbers and counters and Discuss with Mari, and Library shows no Practice tools block · check: `flutter test test/library_practice_tools_test.dart test/today_practice_tools_test.dart test/quiet_room_today_links_test.dart`.
  9. A tree icon replaces `Icons.flag_outlined` in the nav bar · check: `flutter test test/quiet_room_nav_test.dart`.
  10. Add a sheet asks which goal first, and a goal gap skips the picker · check: `flutter test test/sheet_goal_picker_test.dart`.
  11. Library > Lessons lists each sheet with its lessons, a Studied switch and a menu, always shows Add a sheet at the top, and labels each sheet with its source file and date · check: `flutter test test/library_lessons_test.dart`.
  12. The design doc and the OPM doc say a non-Japanese sheet uploads and waits for its subject, the design doc names the Big tree and the Little tree, and the OPM diagram matches its generator · check: `python -m pytest pipeline/jp/tests/test_opm_sync.py` and `flutter test test/design_docs_subject_test.dart`.
  13. The full suite and CI pass on the working branch · gate: CI.
  14. A signed build reaches TestFlight under the old app record · backstop: row 1.
  15. The phone build from the green working branch installs, and after the merge the web deploy, the firestore rules deploy and the sheet functions deploy run from main · backstop: rows 2, 3, 4 and 5.
  16. Linking a sheet to a goal saves a skill per item from the AI sort, and a failed sort puts every item in the sheet skill · check: `flutter test test/skill_mapping_test.dart` and `npm --prefix firebase/sheet_functions test`.
  17. The AI sort places the operator's real sheets under fitting goal skills · backstop: rows 6 and 7.
  18. Own-sheet items count toward Words, Kanji and Grammar by kind · check: `flutter test test/core_skills_test.dart`.
  19. "Your tree" is gone from `lib/` and the current docs, and the Little tree labels show · check: `flutter test test/tree_names_test.dart`.

## Build order (for /war)

Phase 1 (shared trunk, guards, TestFlight workflow, design docs) → Phase 2 (skills hold lessons) → Phase 3 (one tree everywhere, counts by kind) → Phase 4 (Library > Lessons) → Phase 5 (tree names) → Phase 6 (release).

## Phase 1 — Shared trunk, guards, TestFlight workflow and design docs

### Task 1.1: One shared trunk file (#626)
- Files: `lib/quiet_room/tree/tree_trunk.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/north_star_tree_widget.dart`, `test/tree_trunk_test.dart`
- Plan slice: move the trunk layout and painting out of the two kept tree widgets into one shared file under `lib/quiet_room/tree/`. Both widgets call it. Add a golden test for the trunk at the phone and wide sizes (`kWideLayoutBreakpoint` by name). The test also scans `lib/` and fails when a file other than the shared file declares a trunk painter or trunk layout class. The two retiring widgets stay untouched until Phase 3, and the scan exempts them by name (PIN-10).
- Done when: `/c/src/flutter/bin/flutter test test/tree_trunk_test.dart test/goal_tree_test.dart test/north_star_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.2: Tree icon in the nav bar (#642)
- Files: `lib/quiet_room/quiet_room_nav_bar.dart`, `test/quiet_room_nav_test.dart`
- Plan slice: replace `Icons.flag_outlined` on the Goals tab with a tree icon. The test asserts the tree icon is present and `Icons.flag_outlined` is absent from `lib/`.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_nav_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.3: Sign-out guard (#609)
- Files: `test/sign_out_guard_test.dart`
- Plan slice: a test reads every Dart file under `lib/` outside `lib/auth/`. It fails when a file other than `lib/quiet_room/you_widget.dart` contains `authManager.signOut(`. It also fails when `you_widget.dart` stops calling `JpSyncHost.instance.signOut`. It scans all of `lib/`, so a regenerated profile page that brings back Log Out fails it.
- Done when: `/c/src/flutter/bin/flutter test test/sign_out_guard_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.4: Community stays hidden (#559)
- Files: `test/community_hidden_test.dart`
- Plan slice: a test pumps the Quiet Room nav bar and the You page and fails when any tab or row there opens a Community page (`GroupsPageWidget` or a chat route). The routes stay registered for app links (PIN-5).
- Done when: `/c/src/flutter/bin/flutter test test/community_hidden_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.5: TestFlight workflow
- Files: `.github/workflows/ios-testflight.yml`, `ios/ExportOptions.plist`, `docs/runbooks/ios-testflight.md`, `test/ios_testflight_runbook_test.dart`
- Plan slice: a manual-dispatch workflow on a macOS runner builds a signed release and uploads it to TestFlight under bundle id `com.reddevinc.habitcrafts` (PIN-7). It signs two targets, the app and the ImageNotification extension, each with its own App Store profile, and sets the team id at build time. It reads the certificate, both profiles, the team id and the App Store Connect API key from GitHub secrets only. It sets the build name and build number per PIN-16. Before the build, the workflow writes the same build name and build number into `ios/ImageNotification/Info.plist` with PlistBuddy, so App Store Connect sees one version. The workflow runs only from main. The runbook lists the operator's hand steps (create the API key, register the extension App ID, export the certificate and both profiles, add the secrets). It points at the workflow file for the secret names and at `project.pbxproj` for the bundle ids, and restates neither. The test fails when the runbook's pointer section does not name `.github/workflows/ios-testflight.yml`, when any NAME it extracts from a `secrets.NAME` token in the workflow appears bare in the runbook, or when the runbook contains `com.reddevinc.`. It also fails when the workflow lacks the PlistBuddy step for the extension. The workflow never runs on push.
- Done when: `/c/src/flutter/bin/flutter test test/ios_testflight_runbook_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.6: Design docs for subjects and the moved Delete
- Files: `docs/design/lessons-and-learning-tree.md`, `docs/opm-sheet-extraction.md`, `docs/opm-sheet-extraction.gen.js`, `docs/opm-sheet-extraction.drawio`, `test/design_docs_subject_test.dart`
- Plan slice: the design doc gains the subject rule (PIN-13): skills belong to one subject, only Japanese is vetted, a sheet in another subject uploads and its tree shows "Not yet available for this subject" with a Request button. Its Delete section points at #560. Its "Your tree as it ships today" section goes, because this plan builds the Little tree. The design doc names the two trees Big tree and Little tree (PIN-20), and holds no "Your tree". The OPM doc drops "Not Japanese stops the job" and the line that changes **Sheet Job** to *not Japanese*: the job continues and the sheet waits for its subject. In the generator, rewrite the `not Japanese: stop` edge to the Sheet Job, and remove the Sheet Job's *not Japanese* state on SD1 (JB3) and on the SD page (the state node J7). In the OPM doc, drop *not Japanese* from the Sheet Job's state list. The Sheet Profile keeps its *not Japanese* state. SD4 Skill Mapping drops the topic step, the "No AI model runs here" header and the one-skill-per-lesson rule. It shows the two rules: fixed core skills on the Big tree (PIN-18), and the AI sort at goal linking with the sheet skill (PIN-3) and D2's majority rule. SD2's Skill Proposing line and its SD4 invocation change to the sheet skill. The design doc states the same two rules. Regenerate the diagram from the generator. `design_docs_subject_test.dart` asserts: "stops the job" and "to *not Japanese*" absent from the OPM doc; "not Japanese: stop" and the JB3 state absent from the drawio and the generator; "Not yet available for this subject" present in both docs; "topic", "No AI model runs here" and "Skill Proposing" absent from the SD4 section; "Your tree" absent from the design doc; "Big tree" and "Little tree" present in the design doc; and no Sheet Job state named *not Japanese* in the generator, the drawio or the OPM doc.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_opm_sync.py` and `/c/src/flutter/bin/flutter test test/design_docs_subject_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Skills hold lessons

### Task 2.1: The skill map and the subject field (OPM SD4)
- Files: `lib/quiet_room/lessons/lesson_model.dart`, `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/skill_mapping.dart`, `lib/quiet_room/course_source_firebase.dart`, `lib/quiet_room/materials.dart`, `lib/quiet_room/sheets/goal_linking_widget.dart`, `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/components/pages/quiet_room_mastery/relaunch.dart`, `firebase/sheet_functions/skills.js`, `firebase/sheet_functions/skills.test.js`, `firebase/sheet_functions/index.js`, `firebase/sheet_functions/config.js`, `test/skill_mapping_test.dart`, `test/goal_linking_test.dart`, `test/sheet_review_test.dart`, `test/home_sheets_only_test.dart`, `test/library_hub_test.dart`, `test/own_sheet_items_test.dart`
- Plan slice: add a nullable skill id to the lesson, so existing `Lesson(...)` calls still compile. `buildLeanSheets` takes an optional `skillOf` map, empty by default. `ReadySheets.sheets()` returns `ReadySheet`s (a `LeanSheet` with its `skillOf` and subject from the same material record), and `withReadySheets` takes a `ReadySheet` reader and passes each map to the builder (PIN-2). `courseLessonSheets`, `replayLookup` and `relaunch.dart` pass a `ReadySheet` reader. `readySheetLean` and `readySheetLeanStrict` stay as shims that return only the `LeanSheet`s. Update `debugReadySheetLeanOverride` and the listed tests that set it. A lesson gets the skill most of its items share. A tie goes to the tied skill first in the lesson's item order, and the sheet skill votes. An own-sheet item missing from the map gets the sheet skill: one per sheet theme, named after the upload's title, shared by all its pages, with words and kanji under Vocabulary and patterns, sentences and table rows under Grammar (PIN-3). In `skill_mapping.dart`, a pure function builds the course map from the goals: a course item matches by catalog id in `SmallGoal.itemIds`, an item in two small goals takes the first in goal order, and an unmatched course item gets no Little tree skill and does not vote (PIN-3). The material record gains a subject field, read as Japanese when absent (PIN-13, A2). A new callable in `firebase/sheet_functions/skills.js` takes the linked small goals (id, can-do line, key phrase) and the sheet's items (surface, meaning, kind). It accepts only the signed-in caller, caps the item count, and counts each sort against a monthly cap in `config.js` on `jp_usage`. A reached cap replies like a failed sort. `skills.js` joins `TRIGGER_MODULES` and builds its callable inside a lazy getter, as the other sheet functions do. It returns a small goal id or none per item, and drops any id it was not sent. The sheet review passes the sheet's items (id, surface, meaning, kind) and its subject to `openGoalOffer`, and the offer takes an injectable sort client. The goal offer's Link path calls it with a timeout and saves `skillOf` beside `goalIds` in one material update. A failed or slow call saves an empty map. The sort runs only for a vetted subject, and the vetted list holds Japanese alone. Tests cover a sorted item, an unsorted item in the sheet skill, a failed call, a tie in the `[a, b, b, c, c]` shape, an unvetted subject getting no call, a course item matched by catalog id, a course item in two small goals, an unmatched course item on no Little tree, a course sheet read as Japanese, a missing `skillOf` field read as empty, a bad `skillOf` field read as empty, a two-page upload sharing one sheet skill, and a build that writes nothing. `goal_linking_test.dart` and `sheet_review_test.dart` cover the offer receiving the items and the Link path saving `skillOf`. The function test covers the caller check, the item cap, the monthly cap and a dropped unknown id, with the model call stubbed.
- Done when: `/c/src/flutter/bin/flutter test test/skill_mapping_test.dart test/goal_linking_test.dart test/sheet_review_test.dart` and `npm --prefix firebase/sheet_functions test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2.2: Lesson pills, the not-yet-available state, the Big tree on Goals and the Progress order (#493, #639, #641)
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/tree/lesson_pill.dart`, `lib/quiet_room/goals/north_star_tree_widget.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `docs/architecture/03-navigation.md`, `test/goal_tree_test.dart`, `test/north_star_tree_test.dart`, `test/quest_log_test.dart`, `test/navigation_docs_test.dart`, `test/main_quest_short_term_test.dart`
- Plan slice: the Little tree draws each skill as a branch with its lessons inside as pills. Carry over the four pill states, the legend and the just-done ring from LTSheets. Golden tests per state. A test fails if a lesson draws outside a skill branch. A sheet in an unvetted subject shows `kNotYetAvailableLine` ("Not yet available for this subject") and a Request button, which saves through the request store and then reads "Requested" (PIN-13). A test asserts the constant's value appears in `docs/design/lessons-and-learning-tree.md`, and that each member of the vetted subjects list appears in that doc's subject rule. The sheet skill branch carries the upload's title, with Vocabulary and Grammar groups inside. A test asserts a sheet linked to two goals shows its sheet skill on both goals' Little trees. Change `kUpToNorthStarLine` to "Up to your goals", update the comment that quotes it, and assert "Up to your north star" absent from `lib/` by a case-sensitive file scan (PIN-17). Goals shows the Big tree with the title "Your goals" and "+ Add a goal or a skill" in every case, so the hand-off to the main goal's tree goes. Rewrite the hand-off tests in `goal_tree_test.dart` and `main_quest_short_term_test.dart` to expect `NorthStarTreeWidget` titled `kNorthStarTitle`. Change the value of `kNorthStarTitle` and assert "Your north star" absent from `lib/` by a case-sensitive file scan. Progress shows Core skills above Main goal and the other goal sections, with the headings unchanged (PIN-4). Flip the order assertion in `quest_log_test.dart`. Update the Goals row in `03-navigation.md`, and add a `navigation_docs_test.dart` assertion that the row names the Big tree and no longer says "or the main goal's tree".
- Done when: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart test/north_star_tree_test.dart test/quest_log_test.dart test/navigation_docs_test.dart test/main_quest_short_term_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [2.1, 2.3]
- target repo: superproject

### Task 2.3: Subject request store and rules
- Files: `lib/quiet_room/goals/subject_request_store.dart`, `firebase/firestore.rules`, `firebase/rules-tests/subject_requests.test.js`, `test/subject_request_store_test.dart`
- Plan slice: a request saves a record under `users/{uid}/subject_requests/{subject}` with the subject and the time. The rules let only the owner create and read it, through the `jpOwner(uid)` helper, and refuse every update. A second request for the same subject changes nothing: the store reads first and skips an existing record. The rules test asserts the owner's create, a refused second write that leaves the record unchanged, a refused write by another account, and a refused write after account delete (PIN-13).
- Done when: `/c/src/flutter/bin/flutter test test/subject_request_store_test.dart` and `npm --prefix firebase/rules-tests test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — One tree everywhere

### Task 3.1: Retire the old tree pages and add the goal picker (#638)
- Files: `lib/flutter_flow/nav/nav.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/tree_labels.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `lib/quiet_room/goals/goal_source.dart`, `lib/quiet_room/onboarding/onboarding_widget.dart`, `test/one_screen_start_test.dart`, `test/onboarding_flow_test.dart`, `lib/quiet_room/lessons/lesson_session_page.dart`, `lib/quiet_room/lessons/sheet_lesson_page.dart`, `lib/quiet_room/lessons/lesson_end_widget.dart`, `lib/quiet_room/sheets/goal_linking_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/quiet_room/sheets/sheet_job_widget.dart`, `lib/quiet_room/sheets/sheet_upload.dart`, `docs/architecture/adopted-files.md`, `docs/architecture/03-navigation.md`, `docs/japanese-lessons.md`, `test/tree_trunk_test.dart`, `test/starter_tree_screen_test.dart`, `test/your_tree_test.dart`, `test/nav_register_starter_tree_test.dart`, `test/tree_board_test.dart`, `test/library_tree_test.dart`, `test/goal_linking_test.dart`, `test/item_label_test.dart`, `test/journey_taps_test.dart`, `test/lesson_launch_test.dart`, `test/lesson_rows_open_page_test.dart`, `test/library_hub_test.dart`, `test/own_sheet_items_test.dart`, `test/sheet_failed_row_test.dart`, `test/sheet_review_test.dart`, `test/tree_terms_info_test.dart`, `test/web_routes_smoke_test.dart`, `test/library_lessons_open_test.dart`, `test/studied_test.dart`, `test/library_practice_tools_test.dart`, `GLOSSARY.md`, `docs/runbooks/course-material-upload.md`, `docs/testing/journeys.md`, `docs/testing/learning-mastery-test-plan.md`, `test/old_trees_retired_test.dart`, `test/sheet_goal_picker_test.dart`, `docs/opm-goals.md`, `docs/opm-goals.gen.js`, `docs/opm-goals.drawio`, `test/opm_goals_sync_test.dart`
- Plan slice: move `sheetBranchTitle`, `treeGoalsOf` and `kYourTreeTitle` into `tree_labels.dart` (PIN-15), then delete the StarterTree and YourTree widgets and their routes. `learning_tree.dart` stays. Every link that opened them opens `GoalTreeWidget` with the main goal's id (`mainGoalOf`), so it shows the main goal's Little tree. The Library drops its Your tree view, and Lessons becomes its first view. Each onboarding link that opened the StarterTree does the same. An account with no goal lands on the Goals tab, where the Big tree offers "+ Add a goal or a skill". `starter_tree.dart` stays (PIN-11). Rewrite SD1 of `docs/opm-goals.md` to describe `starter_tree.dart` as template data with no review screen, regenerate the drawio from `opm-goals.gen.js`, and keep `opm_goals_sync_test.dart` green. Add a sheet asks which goal first, and a goal gap skips the picker. The picked goal pre-selects the goal offer after review (PIN-3). Rewrite or delete each listed test against the Little tree or the moved helpers. `old_trees_retired_test.dart` asserts the whole identifiers `YourTreeWidget` and `StarterTreeWidget` and the paths `/quietRoomYourTree` and `/quietRoomStarterTree` absent from `lib/`, `docs/architecture/`, `docs/japanese-lessons.md`, `GLOSSARY.md`, `docs/runbooks/` and `docs/testing/`. It also asserts the phrases "Your tree chip", "Library → Your tree", "opens on Your tree" and "Library screen with one branch per sheet" absent from `docs/architecture/03-navigation.md`, `docs/japanese-lessons.md`, `GLOSSARY.md`, `docs/runbooks/` and `docs/testing/`, the mermaid edge from LIB included. Rewrite those docs where they describe the retired Library view. Task 5.1 renames the remaining "Your tree" text. Update every comment in the listed files that names a retired page. In `library_practice_tools_test.dart`, change only the import and the tree-chip uses. Update the `adopted-files.md` rows that name the retired files. Remove the two exemptions from `tree_trunk_test.dart`, and assert no exemption is left.
- Done when: `/c/src/flutter/bin/flutter test test/old_trees_retired_test.dart test/sheet_goal_picker_test.dart test/navigation_docs_test.dart test/goal_tree_test.dart test/tree_trunk_test.dart test/one_screen_start_test.dart test/onboarding_flow_test.dart test/opm_goals_sync_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.2: Practice tools on Today (#640)
- Files: `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `test/today_practice_tools_test.dart`, `test/quiet_room_today_links_test.dart`, `test/quiet_room_today_tonight_test.dart`
- Plan slice: Today shows Conjugation, Verb pairs, Numbers and counters and Discuss with Mari in one tools row. The practice card keeps its own Discuss rule. In `quiet_room_today_links_test.dart`, flip the retired-link and `QuietRoomDrillsWidget` assertions to expect the tools row. In `quiet_room_today_tonight_test.dart`, scope the Discuss-at-zero check to the practice card, scope the one-Discuss-link count of the 2-mark test to the lesson card, drop the quiet-link label loop of the at-zero test, and scope the Welcome back at-zero check to the Welcome back card. In `quiet_room_today_links_test.dart`, rewrite "nothing sits under the Daily practice card" to pin the tools row under it. Library keeps its block until Task 4.1 removes it.
- Done when: `/c/src/flutter/bin/flutter test test/today_practice_tools_test.dart test/quiet_room_today_links_test.dart test/quiet_room_today_tonight_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.3: Own-sheet items count by kind on the Big tree
- Files: `lib/quiet_room/lessons/lesson_builder.dart`, `lib/components/pages/quiet_room_mastery/item_catalog.dart`, `lib/components/pages/quiet_room_mastery/core_skills.dart`, `test/core_skills_test.dart`
- Plan slice: `ItemDef` gains an optional kanji flag, false by default, so existing calls compile. `ownSheetItems` sets it from the lean kind. `coreSkillsOf` counts an own-sheet item (one with a `sheetId`) by its kind: a word toward Words, a kanji toward Kanji, a grammar pattern, sentence or table row toward Grammar (PIN-18). Listening keeps its hear-card rule, and Conversation keeps its can-do rule. Tests build the own-sheet items through `ownSheetItems` from a lean sheet, with one item of each kind and a mixed sheet.
- Done when: `/c/src/flutter/bin/flutter test test/core_skills_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 4 — Library > Lessons

### Task 4.1: Library > Lessons manages sheets (#572, #573, #640)
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/quiet_room/sheets/sheet_list_widget.dart`, `lib/components/pages/quiet_room_mastery/discuss_list_widget.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/flutter_flow/nav/nav.dart`, `docs/architecture/03-navigation.md`, `docs/japanese-lessons.md`, `test/library_lessons_test.dart`, `test/library_practice_tools_test.dart`, `test/navigation_docs_test.dart`, `test/journey_taps_test.dart`
- Plan slice: Library > Lessons lists each sheet with its lessons, a Studied switch and a menu, and links to the Goals tab. Add a sheet always sits at the top. Each sheet row shows its source file and date, such as "number.pdf · today" (PIN-14). Remove the Practice tools block from Library. Assert "Practice tools" absent from the Library widget, "Library's Practice tools" absent from `lib/`, `03-navigation.md` and `japanese-lessons.md`, no LIB edge labeled "Practice tools" in the `03-navigation.md` mermaid, and "Practice tools in Library" and "Practice tools section" absent from `japanese-lessons.md`. Point every comment in the listed files that says so at Today's tools row. `navigation_docs_test.dart` changes its expectation from the Library's Practice tools to Today's tools row. Change the `journey_taps_test.dart` drill path to Today.
- Done when: `/c/src/flutter/bin/flutter test test/library_lessons_test.dart test/library_practice_tools_test.dart test/navigation_docs_test.dart test/journey_taps_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 5 — Tree names

### Task 5.1: Big tree and Little tree replace Your tree
- Files: `lib/quiet_room/tree/tree_labels.dart`, `lib/quiet_room/tree/session_layout.dart`, `lib/quiet_room/tree/tree_panel_widget.dart`, `lib/quiet_room/tree/learning_tree.dart`, `lib/quiet_room/tree/tree_term_info.dart`, `lib/quiet_room/lessons/lesson_end_widget.dart`, `lib/quiet_room/lessons/lesson_session_page.dart`, `lib/quiet_room/sheets/goal_linking_widget.dart`, `lib/quiet_room/sheets/sheet_review_widget.dart`, `lib/quiet_room/materials.dart`, `lib/quiet_room/onboarding/material_step.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `lib/quiet_room/goals/goal_source.dart`, `lib/quiet_room/course_source_firebase.dart`, `lib/flutter_flow/nav/nav.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_mastery/core_skills.dart`, `lib/components/pages/quiet_room_mastery/studied_toggle.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `GLOSSARY.md`, `docs/architecture/03-navigation.md`, `docs/architecture/adopted-files.md`, `docs/japanese-lessons.md`, `docs/runbooks/course-material-upload.md`, `docs/testing/journeys.md`, `docs/testing/learning-mastery-test-plan.md`, `test/tree_names_test.dart`, `test/home_board_test.dart`, `test/home_cards_doc_test.dart`, `test/quiet_room_today_tonight_test.dart`, `test/sheet_review_test.dart`, `test/goal_linking_test.dart`, `test/lesson_launch_test.dart`, `test/library_hub_test.dart`, `test/tree_terms_info_test.dart`, `test/journey_taps_test.dart`
- Plan slice: rename every "Your tree" to the tree it means (PIN-20). `kYourTreeTitle` becomes `kLittleTreeTitle` with the value "Little tree", for the Home card. The lesson session's tree button and panel title read "Little tree". `kSeeYourTree` reads "See your Little tree". The sheet review's no-longer-waiting line sends the learner to Library > Lessons. The goal offer's line says the goal's Little tree shows the sheet. The Home no-sheet line says to add a sheet on the Little tree. Comments and docs name the Big tree or the Little tree. "How your tree grows" stays. `GLOSSARY.md` defines both trees. Update each listed test that pumps or quotes the old text. `tree_names_test.dart` asserts "Your tree" (case-sensitive) absent from `lib/`, `GLOSSARY.md`, `docs/architecture/`, `docs/japanese-lessons.md`, `docs/runbooks/` and `docs/testing/`, and the Little tree labels present by constant. Test files may still quote "Your tree" in comments, since the scan reads only `lib/` and those docs.
- Done when: `/c/src/flutter/bin/flutter test test/tree_names_test.dart test/home_board_test.dart test/home_cards_doc_test.dart test/quiet_room_today_tonight_test.dart test/sheet_review_test.dart test/goal_linking_test.dart test/lesson_launch_test.dart test/library_hub_test.dart test/tree_terms_info_test.dart test/journey_taps_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 6 — Release

### Task 6.1: Version bump and phone build
- Files: `pubspec.yaml`
- Plan slice: set the pubspec version to the next patch above its current numeric version, with a `-trees` suffix and the build number plus one. After CI is green on the working branch, build the phone app with `pipeline/jp/build_qr_apk.sh` (the quietroom app id and this machine's debug key) and install it. The web deploy, the firestore rules deploy, the sheet functions deploy, the TestFlight upload and the sheet linking run after the pull request merges to main: backstop rows 1 and 3 to 7 (PIN-6).
- Done when: None — a release-only task; CI and backstop rows 1 to 7 cover it.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- A signed build reaches TestFlight under the old app record · why deferred: it needs the operator's App Store Connect API key, extension App ID and signing secrets, which no run can create · runner: the operator, after the runbook hand steps and the merge to main, runs `.github/workflows/ios-testflight.yml` from main.
- The phone build installs and opens on the operator's Android phone · why deferred: a phone install needs the operator's device · runner: the operator, after CI is green, in Phase 6.
- The web deploy serves the landed code · why deferred: `deploy-web.yml` runs after CI passes on the push to main that the merge makes, and a manual run works only from main · runner: that workflow, checked by the operator.
- The subject request rules run in production · why deferred: the web deploy ships hosting only, so the firestore rules need a manual deploy after the merge · runner: the operator, from main, runs `cd firebase && firebase deploy --only firestore:rules --project tiny-habits-jf61nl`, before row 5.
- The new skills callable runs in production · why deferred: the sheet functions need a manual deploy after the merge · runner: the operator, from main, runs `cd firebase`, `npm install --prefix sheet_functions --no-audit --no-fund`, then `firebase deploy --only functions:sheet_functions --project tiny-habits-jf61nl`.
- The AI sort places a real sheet's items under fitting goal skills · why deferred: it judges the model's output on real data · runner: the operator links one real sheet to Coffee with Takako-san after rows 2, 4 and 5, and reads the Little tree.
- The operator's uploaded sheets sit under Coffee with Takako-san · why deferred: no relink action is built, and the sort needs the production callable · runner: Claude, after row 6, links each of the operator's ready sheets to Coffee with Takako-san in the app, so the AI sort runs on each, and the operator reads the Little tree.

## Notes / conscious deviations

- #626 names all four tree widgets. This plan moves only the two kept widgets to the shared trunk file and deletes the other two in Phase 3 (PIN-10). End state 1 checks the result after Phase 3.
- #572 and #573 named LTSheets. They now target Library > Lessons, per the design doc and red-team ruling 4.
- Red-team round 1 moved Delete (#560) out, replaced the topic match, and moved Library > Lessons to Phase 4 so it no longer shares the Library widget with Task 3.1.
- Between Phase 3 and Phase 4, both Today and Library show the practice tools.
- Red-team round 2 replaced the item-list match with the AI sort at goal linking (ruling 5), narrowed the "Your tree" ban to the retired pages, and moved the web deploy, the functions deploy and TestFlight after the merge.
- Red-team round 3 ruled the course item rule, no relink action (backstop row 7), own-sheet counts by kind (now Task 3.3) and the Big tree and Little tree names (Phase 5). It merged the Goals tab change into Task 2.2, because both edit `goal_tree_test.dart`.
- Red-team round 4 (final, budget spent) fixed the ready-sheet seam, moved the count by kind to Task 3.3 so it owns `lesson_builder.dart` after Phase 2, ruled one sheet skill per sheet theme, pointed old tree links at the main goal's Little tree, added the goals OPM rewrite to Task 3.1, split End state 15, and allowed user-facing text pinned by a test in docs. These patches are adjudicated, not re-verified.
- D4's board edit is done: the Target Design board's Progress headings changed on 2026-12-27, outside this plan. #641 closes on the app change.

## Open decisions

None.
