# Two trees and design gaps: one tree design, skills that hold lessons, Delete, and a TestFlight release

budget-check: not asked (no usage surface)

**Evidence consumed** (one row per linked artifact):
- `docs/design/lessons-and-learning-tree.md` at `49ead3e` · read in full
- `docs/opm-sheet-extraction.md` SD4 Skill Mapping and Lesson Splitting at `49ead3e` · read
- issues #626, #493, #559, #560, #609, #638, #639, #640, #641, #642, #572, #573 (2026-12-26) · read in full
- issues #562, #569, #570, #571 (2026-12-26) · read in full, moved to the upload-flow plan
- `.github/workflows/ios-compile.yml` at `49ead3e` · read
- `lib/quiet_room/lessons/lesson_model.dart`, `lib/quiet_room/lessons/lesson_builder.dart` at `49ead3e` · read in part
- `test/navigation_docs_test.dart`, `test/opm_goals_sync_test.dart` at `49ead3e` · read in part
- GitHub milestone 1 "Next plan: two trees and design gaps" · read

**Trials run**:
- None — no fork qualified. Every fork was a preference the operator ruled, and the code facts came from reads at `49ead3e`.

## Context — the gap / problem

The app draws a tree in four widgets with four copies of trunk code (verified: `git grep -i trunk lib/` gives 53 hits across `goal_tree_widget.dart`, `north_star_tree_widget.dart`, `starter_tree_widget.dart` and `your_tree_widget.dart` at `49ead3e`). The design now names two trees: the big picture tree (goals as branches) and the goal tree (skills as branches, each skill holding its lessons) (verified: `docs/design/lessons-and-learning-tree.md` "Two trees, one design" at `49ead3e`).

A lesson holds no skill today, so the goal tree cannot place a lesson inside its skill (verified: `lesson_model.dart` at `49ead3e` has no skill field). Lessons are built on the device from the course files by `lesson_builder.dart` (verified: `lesson_builder.dart` header at `49ead3e`).

Milestone 1 holds 16 design gaps (verified: GitHub milestone 1 (2026-12-26)). This plan takes 12 of them. The 4 upload-flow gaps (#562, #569, #570, #571) go to a second plan that runs after this one (user).

The release ends with an Android phone build, the web deploy and a signed iOS build uploaded to TestFlight (user). The repo builds iOS only without signing today (verified: `.github/workflows/ios-compile.yml` at `49ead3e`). The operator holds an Apple developer account and the old HabitCrafts app record (user).

## Pivotal constraints

- The stored `ItemStage` names stay. The screens use Seed, Sapling, Young tree, Fruit and Full tree (user, ruling of 2026-12-26).
- The app is not live and the operator is its only user, so the plan carries no data migration (user, memory note of 2026-12-19).
- Signing keys for iOS live only in GitHub secrets (user).
- No phone install before CI is green (user, standing rule).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Plan scope | Two plans. This plan takes the two trees and navigation gaps. The upload flow (#562, #569, #570, #571) is the next plan. | (user) Q1 | PIN-1→guardrail |
| D2 | How a lesson knows its skill | A skill field on the lesson. The lesson builder sets it for every lesson it builds, old sheets included. | (user) Q2 | PIN-2→slice (T2.1) |
| D3 | How an item gets its skill | Code only, no AI call. Order: the skill whose item list holds the item, then a topic match, then a new skill named after the sheet topic. | (user) Q3 · (verified: OPM SD4 at `49ead3e`) | PIN-3→slice (T2.1) ‡ |
| D4 | Progress order (#641) | The app changes: Core skills first, then Quests. | (user) Q4 | PIN-4→slice (T2.3) |
| D5 | Community (#559) | A guard test fails if any tab or row links to Community. | (user) Q5 | PIN-5→slice (T1.4) |
| D6 | Release | A last phase: Android phone build, web deploy and a TestFlight upload. | (user) Q6, Q7 | PIN-6→slice (T5.1) |
| D7 | iOS app record | TestFlight uploads go to the old HabitCrafts record, bundle id `com.reddevinc.habitcrafts`. The public launch choice is issue #643. | (user) Q8 | PIN-7→guardrail |
| D8 | Failure signs | Trunk drawing outside the shared file, a lesson with no skill branch, an old tree page still reachable, a sign-out that skips the sync wipe. | (user) Q9 | PIN-8→end-state |
| D9 | Builder's choice and floor | As listed under Mechanism latitude and Binding guardrails. | (user) Q10 | PIN-9→guardrail |
| D10 | Shared trunk scope | The two kept tree widgets use the shared trunk file. The two retiring widgets are deleted in Phase 3 rather than moved first. | [assumed: moving code that Phase 3 deletes is waste — if wrong: #626 Done-when names all four widgets, and the End state 1 test runs after Phase 3] | PIN-10→slice (T1.1) |
| D11 | Starter tree data | `starter_tree.dart` (the template data) stays, because the goals OPM sync test reads it. Only the StarterTree screen and its route retire. | (verified: `test/opm_goals_sync_test.dart` imports it at `49ead3e`) | PIN-11→slice (T3.1) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Every lesson passes through `lesson_builder.dart`, so setting the skill there covers old sheets too | `lesson_builder.dart` header at `49ead3e` | A lesson built elsewhere shows with no skill | End state 2's test |
| A2 | A deleted item's progress does not come back through sync from another device or the server | [assumed: Delete writes tombstone events the sync already honors — if wrong: deleted progress returns on the next pull] | Nothing-comes-back rule broken | End state 6's test, and T4.1 confirms the sync path first |
| A3 | The old app record accepts a new build under `com.reddevinc.habitcrafts` | (user) the record exists | TestFlight upload refused | backstop row 1 |
| A4 | GitHub macOS runner minutes cover one or two TestFlight builds a month | `ios-compile.yml` header: about 150 minutes a run against 2,000 a month | A blocked upload | backstop row 1 |

## Non-goals / deferred

- The upload flow: #562 (wait page), #569 (step strip and Crop), #570 (review by page region), #571 (failed page inline). These go to the next plan.
- The public iOS launch choice, old record or new record (#643).
- Community screens stay as they are, reachable only by app link.
- An AI call for skill mapping.

## New domain terms · Recommended ADRs

- **Big picture tree:** the north star trunk with goals as branches, on the Goals tab.
- **Goal tree:** one goal trunk with skills as branches, each skill holding its lessons.
- **Lesson pill:** one lesson inside a skill branch, in one of four states with a legend.

Recommended ADR: none.

## Commander's Intent

- **Purpose:** the learner sees one tree design at two zoom levels, each skill holds its lessons, and the milestone 1 tree and navigation gaps close.
- **Method:** build one shared trunk file first. Then give every lesson a skill in code. Then retire the old tree pages and move sheet management to Library > Lessons. Then add Delete. Then release to the phone, the web and TestFlight.
- **Mechanism latitude:** the code shape of the shared trunk file and its painter, where the skill match code lives, the golden test fixtures (saved reference images for screen tests), and the TestFlight upload tool (fastlane, Xcode command line tools or a GitHub action) are implementer's choice; substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:**
  - The stored `ItemStage` names stay. The screens use Seed, Sapling, Young tree, Fruit and Full tree.
  - Constants stay named in docs, never given as values.
  - Every sign-out goes through `JpSyncHost.signOut`.
  - A hand edit to a generated file gets a row in `docs/architecture/adopted-files.md`.
  - Signing keys live only in GitHub secrets, never in the repo.
  - No phone install before CI is green.
  - TestFlight uploads go to the old app record (PIN-7).
  - This plan holds the two trees and navigation gaps only. The upload flow waits for the next plan (PIN-1).
  - The builder's choice list and this floor stand as ruled (PIN-9).
- **End state** (End states 1, 2, 3 and 4 carry the failure signs, PIN-8):
  1. Trunk drawing lives only in the shared tree file, with no exempt file left · check: `flutter test test/tree_trunk_test.dart`.
  2. Every lesson on the goal tree sits inside a skill branch, and the four pill states show with a legend · check: `flutter test test/skill_mapping_test.dart test/goal_tree_test.dart`.
  3. The StarterTree and YourTree (LTSheets) pages and routes are gone · check: `flutter test test/navigation_docs_test.dart test/old_trees_retired_test.dart`.
  4. Every `authManager.signOut(` call in `lib/` goes through `JpSyncHost.signOut` · check: `flutter test test/sign_out_guard_test.dart`.
  5. No tab or row links to Community · check: `flutter test test/community_hidden_test.dart`.
  6. Delete removes a lesson, a sheet or the course with their progress, keeps items a kept lesson teaches, and nothing deleted comes back · check: `flutter test test/course_delete_test.dart test/delete_flow_test.dart`.
  7. Goals shows the big picture tree titled "Your goals" with "+ Add a goal or a skill", and Progress lists Core skills before Quests · check: `flutter test test/north_star_tree_test.dart test/all_goals_order_test.dart`.
  8. Today shows Conjugation, Verb pairs, Numbers and counters and Discuss with Mari, and Library shows no Practice tools block · check: `flutter test test/library_practice_tools_test.dart test/today_practice_tools_test.dart`.
  9. A tree icon replaces `Icons.flag_outlined` in the nav bar · check: `flutter test test/quiet_room_nav_test.dart`.
  10. Add a sheet asks which goal first, and a goal gap skips the picker · check: `flutter test test/sheet_goal_picker_test.dart`.
  11. Library > Lessons lists each sheet with its lessons, a Studied switch and a menu · check: `flutter test test/library_lessons_test.dart`.
  12. The full suite and CI pass on the working branch · gate: CI.
  13. A signed build reaches TestFlight under the old app record · backstop: row 1.

## Build order (for /war)

Phase 1 (shared trunk and small guards) → Phase 2 (skills hold lessons) → Phase 3 (one tree everywhere) → Phase 4 (Delete) → Phase 5 (release).

## Phase 1 — Shared trunk and small guards

### Task 1.1: One shared trunk file (#626)
- Files: `lib/quiet_room/tree/tree_trunk.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/north_star_tree_widget.dart`, `test/tree_trunk_test.dart`
- Plan slice: move the trunk layout and painting out of the two kept tree widgets into one shared file under `lib/quiet_room/tree/`. Both widgets call it. Add a golden test for the trunk at the phone and wide sizes (`kWideLayoutBreakpoint` by name). The test also scans `lib/` and fails when a file other than the shared file declares a trunk painter or trunk layout. The two retiring widgets stay untouched until Phase 3, and the scan exempts them by name (PIN-10).
- Done when: `flutter test test/tree_trunk_test.dart test/goal_tree_test.dart test/north_star_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.2: Tree icon in the nav bar (#642)
- Files: `lib/quiet_room/quiet_room_nav_bar.dart`, `test/quiet_room_nav_test.dart`
- Plan slice: replace `Icons.flag_outlined` on the Goals tab with a tree icon. The test asserts the tree icon is present and `Icons.flag_outlined` is absent.
- Done when: `flutter test test/quiet_room_nav_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.3: Sign-out guard (#609)
- Files: `test/sign_out_guard_test.dart`
- Plan slice: a test reads every Dart file under `lib/` and fails when an `authManager.signOut(` call sits outside a path that runs `JpSyncHost.signOut` first. The files under `lib/auth/` that define sign-out are exempt by name. It scans all of `lib/`, so a regenerated profile page that brings back Log Out fails it.
- Done when: `flutter test test/sign_out_guard_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.4: Community stays hidden (#559)
- Files: `test/community_hidden_test.dart`
- Plan slice: a test pumps the nav bar and the You page and fails when any tab or row opens a Community route. The routes stay registered for app links (PIN-5).
- Done when: `flutter test test/community_hidden_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 1.5: TestFlight workflow
- Files: `.github/workflows/ios-testflight.yml`, `ios/ExportOptions.plist`, `docs/runbooks/ios-testflight.md`
- Plan slice: a manual-dispatch workflow on a macOS runner builds a signed release and uploads it to TestFlight under bundle id `com.reddevinc.habitcrafts` (PIN-7). It reads the signing certificate, profile and App Store Connect API key from GitHub secrets only. It reads the highest version and build number from App Store Connect and uses higher ones. The runbook lists the operator's hand steps: create the API key, export the certificate, and add the secret names the workflow reads. The workflow never runs on push.
- Done when: None — a workflow file with no Dart surface; its first real run is backstop row 1.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Skills hold lessons

### Task 2.1: A skill on every lesson (OPM SD4)
- Files: `lib/quiet_room/lessons/lesson_model.dart`, `lib/quiet_room/lessons/lesson_builder.dart`, `lib/quiet_room/lessons/skill_mapping.dart`, `lib/quiet_room/goals/goal_store.dart`, `test/skill_mapping_test.dart`
- Plan slice: add a skill id to the lesson. A new skill-mapping step picks each item's skill in code only (PIN-3): first the small goal whose `itemIds` holds the item, then a topic match, then a new small goal named after the sheet topic, saved through the goal store. Lesson Splitting keeps each lesson within one skill. The lesson builder sets the skill for every lesson, old sheets included (PIN-2). Tests cover each of the three match steps and a lesson that never mixes two skills.
- Done when: `flutter test test/skill_mapping_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2.2: Lesson pills inside skill branches (#493)
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/tree/lesson_pill.dart`, `test/goal_tree_test.dart`
- Plan slice: the goal tree draws each skill as a branch with its lessons inside as pills. Carry over the four pill states, the legend and the just-done ring from LTSheets. Golden tests per state. A test fails if a lesson draws outside a skill branch.
- Done when: `flutter test test/goal_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [2.1]
- target repo: superproject

### Task 2.3: Big picture tree and Progress order (#639, #641)
- Files: `lib/quiet_room/goals/north_star_tree_widget.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `test/north_star_tree_test.dart`, `test/all_goals_order_test.dart`
- Plan slice: Goals shows the big picture tree with the title "Your goals" and "+ Add a goal or a skill" in every case. Replace the old title value in `kNorthStarTitle` and assert the old text absent. Progress lists Core skills first, then Quests (PIN-4).
- Done when: `flutter test test/north_star_tree_test.dart test/all_goals_order_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — One tree everywhere

### Task 3.1: Retire the old tree pages and add the goal picker (#638)
- Files: `lib/flutter_flow/nav/nav.dart`, `lib/quiet_room/goals/starter_tree_widget.dart`, `lib/quiet_room/tree/your_tree_widget.dart`, `lib/quiet_room/tree/learning_tree.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, `lib/quiet_room/goals/goal_setup_widget.dart`, `lib/quiet_room/onboarding/onboarding_widget.dart`, `lib/quiet_room/lessons/lesson_session_page.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/quiet_room/sheets/sheet_job_widget.dart`, `lib/quiet_room/sheets/sheet_upload.dart`, `docs/architecture/adopted-files.md`, `test/tree_trunk_test.dart`, `test/starter_tree_screen_test.dart`, `test/your_tree_test.dart`, `test/nav_register_starter_tree_test.dart`, `test/tree_board_test.dart`, `test/old_trees_retired_test.dart`, `test/sheet_goal_picker_test.dart`
- Plan slice: delete the StarterTree and YourTree widgets and their routes. Every link that opened them opens the goal tree instead. Onboarding shows the goal tree empty, with a dashed gap and Add a sheet. `starter_tree.dart` stays (PIN-11). Add a sheet asks which goal first, and a goal gap skips the picker. `old_trees_retired_test.dart` asserts both route paths and both widget names absent from `lib/` and from `docs/architecture/`. Update the `adopted-files.md` rows that name the retired files. Remove the two exemptions from `tree_trunk_test.dart`, and assert no exemption is left.
- Done when: `flutter test test/old_trees_retired_test.dart test/sheet_goal_picker_test.dart test/navigation_docs_test.dart test/goal_tree_test.dart test/tree_trunk_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3.2: Library > Lessons and practice tools on Today (#572, #573, #640)
- Files: `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/quiet_room/sheets/sheet_list_widget.dart`, `test/library_lessons_test.dart`, `test/library_practice_tools_test.dart`, `test/library_tree_test.dart`, `test/today_practice_tools_test.dart`
- Plan slice: Library > Lessons lists each sheet with its lessons, a Studied switch and a menu, and links to the goal tree. Remove the Practice tools block from Library. Today shows Conjugation, Verb pairs, Numbers and counters and Discuss with Mari.
- Done when: `flutter test test/library_lessons_test.dart test/library_practice_tools_test.dart test/today_practice_tools_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 4 — Delete

### Task 4.1: Delete a lesson, a sheet or the course (#560)
- Files: `lib/quiet_room/course_delete.dart`, `test/course_delete_test.dart`
- Plan slice: one service deletes a lesson, a sheet or the course with their progress. An item that a kept lesson also teaches stays. First confirm how sync treats a deleted item, then make sure no pull brings deleted progress back (A2).
- Done when: `flutter test test/course_delete_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4.2: Delete in the menus
- Files: `lib/quiet_room/sheets/sheet_list_widget.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `test/delete_flow_test.dart`
- Plan slice: every lesson menu and sheet menu in Library > Lessons has Delete, and Library has Delete course. Each confirm uses the wording in the design doc Delete table, with live counts.
- Done when: `flutter test test/delete_flow_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [4.1]
- target repo: superproject

## Phase 5 — Release

### Task 5.1: Phone build, web deploy and TestFlight
- Files: `pubspec.yaml`
- Plan slice: set the version to the next free patch above the live base. After CI is green on the working branch, build the Android phone app with the quietroom app id and a higher build number, run the web deploy, and run the TestFlight workflow (PIN-6).
- Done when: None — a release-only task; CI and backstop row 1 cover it.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

- A signed build reaches TestFlight under the old app record · why deferred: it needs the operator's App Store Connect API key and signing secrets, which no run can create · runner: the operator, after the runbook hand steps, runs `.github/workflows/ios-testflight.yml` in Phase 5.
- The phone build installs and opens on the operator's Android phone · why deferred: a phone install needs the operator's device · runner: the operator, after CI is green, in Phase 5.

## Notes / conscious deviations

- #626 names all four tree widgets. This plan moves only the two kept widgets to the shared trunk file and deletes the other two in Phase 3 (PIN-10). End state 1 checks the result after Phase 3.
- #572 and #573 named LTSheets. They now target Library > Lessons, per the design doc.

## Open decisions

None.
