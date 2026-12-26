# Standards enforcement: make every rule reach the agent that writes the code, and make the mechanical ones fail CI

Status: draft, 2026-12-23. Red-team rounds 1 and 2 patched (`docs/red-team/2026-12-23-standards-enforcement.md`). Converted to the WAR merged shape by `/war-strategy` on 2026-12-23; task numbers changed, see Notes. Not approved.

**Evidence consumed**:
- `docs/standards.md` (S1..S13) at `f43cc18` · read
- `.claude/skills/cto-review/SKILL.md` at `f43cc18` · read (the S13 clause in the `generated-vs-written` bullet)
- `.github/workflows/ci.yml`, `tool/check_lint_counts.sh`, `tool/fence_positive_control.sh` at `f43cc18` · read
- `lib/custom_code/analysis_options.yaml` (the seam lint file) at `f43cc18` · read
- `pubspec.yaml` `dev_dependencies` at `origin/main` · read (no `test` package, so tool tests run under `flutter test`)
- `.claude/war/config.json` (local WAR run config, not tracked) · read
- WAR plugin 0.21.47 `agents/war-worker.md`, `agents/war-auditor.md`, `skills/war-room/SKILL.md` · read
- The four-reviewer standards sweep of 2026-12-23 (this session), at `f43cc18` · read
- `docs/plans/2026-12-19-navigation-and-journeys.md` (plan 3, WAR run `1896867a`, phase 5 of 10 running on 2026-12-23) · read

**Trials run**:
- None — no fork qualified

## Context — the gap / problem

A standard holds when a lint or a CI step backs it. It drifts when only prose or review backs it. (verified: four-reviewer sweep at `f43cc18`)

| Standard | Backed by today | State at `f43cc18` |
| --- | --- | --- |
| S1 | Lint and CI | Holds. `devices_page/` is hand-written and unfenced. |
| S4 | Lint, in part | About 8 to 13 catch clauses end in none of the three endings, depending on the detector. All pass CI. |
| S6 | Lint, in part | 4 of 45 owned objects are never disposed or closed (verified: sweep at `f43cc18`). |
| S9 | Prose | 8 unreachable items, 4 files with commented-out code. |
| S10 | CI, in part | The refusal on `tiny-habits-jf61nl` that S10 names does not exist. |
| S13 | Prose and one review line | 10 breaks, among them the tree trunk drawn 4 ways (1 painter, 3 box or branch layouts). |

The enforcement gaps, each verified in the sweep at `f43cc18`:

1. **The review skill narrows S13.** Its `generated-vs-written` bullet flags only a second `reportCaught` or `LessonCatalog`. A second trunk, button or loader passes. (verified: `.claude/skills/cto-review/SKILL.md` at `f43cc18`)
2. **No agent prompt names `docs/standards.md`.** `CLAUDE.md` names only `docs/learnings/`. The WAR worker and auditor prompts name neither. (verified: `CLAUDE.md` at `f43cc18`, WAR 0.21.47 agent cards)
3. **The local WAR roster has no duplication lens.** `.claude/war/config.json` swaps the default `simplicity` seat for `security`. (verified: local config, 2026-12-23)
4. **Plans ask for new work without naming what to reuse.** Four tree plans each asked for "a trunk". Plan-faithfulness auditors passed each copy. (verified: sweep)
5. **`empty_catches` passes a catch whose body is only a comment.** Nothing checks the three S4 endings. (verified: sweep)
6. **No lint covers `ValueNotifier`, `TextEditingController`, `AnimationController` or `FocusNode` disposal.** (verified: `lib/custom_code/analysis_options.yaml` at `f43cc18`)
7. **The S13 verify command passes falsely.** It greps `readFile(kCourseLessonsFile)` and misses `readSample(id, kCourseLessonsFile)` in `material_step.dart`. (verified: sweep)
8. **CI never runs `tool/fence_positive_control.sh`.** (verified: `.github/workflows/ci.yml` at `f43cc18`)
9. **Mechanical rules stay prose**, against the doc's own rule "if a standard can be a lint, it must be a lint": screen-folder imports, one loader per asset, the production refusal, dead files. (verified: `docs/standards.md` at `f43cc18`)

## Pivotal constraints

- **No change to WAR itself.** WAR gaps become issues on `Ljferrer/WorkAuditRefine`, filed only after the Lucas conversation. The local `.claude/war/config.json` is this project's run config, so it may change. (user, 2026-12-23)
- **Plan 3 lands first for app-code work.** The by-hand steps below touch no app code and run now. The `/war` run starts only after plan 3 (`2026-12-19-navigation-and-journeys`) lands on `main`. Every ratchet baseline is measured at that landed tip. (user, 2026-12-23)
- **This plan fixes enforcement, not violations.** The one exception: a check that cannot exist without a small code change (the S10 refusal). (user)
- **Ratchet, never a cliff.** A check with live violations records its count and fails on any change, as `tool/check_lint_counts.sh` does. It becomes zero-tolerance only at zero.
- **One new dev dependency, `analyzer`.** The catch and disposal checks parse Dart, because a brace-matching shell pass miscounted (13 misses with false positives against 8 by hand). S11 answer: `analyzer` is the Dart team's own package, which `flutter analyze` already runs on. If it goes unmaintained, delete the two Dart checks and their counts, and S4 and S6 fall back to review. (user, 2026-12-23)
- **Duplicate UI stays a review finding.** No painter or trunk ratchet: a `CustomPainter` count measures charts, not trunks. The widened S13 skill clause and the `simplicity` seat carry it. (user, 2026-12-23)
- `docs/standards.md` stays the one place a rule is stated (its "One rule, one home" section).
- `flutter` and `dart` are not on PATH locally. Scripts default to `/c/src/flutter/bin/`, else PATH, as the existing tools do. (verified: `tool/check_lint_counts.sh` at `f43cc18`)
- The project has no `test` package, so tool tests are `flutter test` files under `test/tool/`, and the WAR gate's `flutter test` runs them. (verified: `pubspec.yaml` at `origin/main`)
- Mark is the only user, so no check needs a migration path. (user, 2026-12-19)

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
| --- | --- | --- | --- | --- |
| D1 | Where the new checks live | One script per check in `tool/`, each with a `.test.sh` or Dart test beside it, all run by one new CI job `standards-checks` (Task 1) | PIN-1 · AI-declared, red-team round 1 | slice (T1) |
| D2 | Ratchet file | `tool/standards_counts.txt`, one `<check> <count>` line each, written by Task 7 at plan 3's landed tip. `tool/check_standards_counts.sh` reads it and fails on any change | PIN-2 · AI-declared, red-team round 1 | slice (T1, T7) |
| D3 | S13 placement baseline | `lib/quiet_room/**` importing from `lib/components/pages/quiet_room_*` starts as a ratchet at Task 7's measured count, not a ban | PIN-3 · AI-declared | slice (T4) |
| D4 | S5 placement map | Rewrite S5 to name `lib/quiet_room/` as the home for shared logic, matching S13 and the code. `custom_functions.dart` and `actions.dart` stay the home for generated-side logic only | PIN-4 · operator-ratified (2026-12-23) | slice (T9) |
| D5 | S3 partial cuts | A commit that deletes lines inside a kept generated file is an adoption and needs a register row | PIN-5 · operator-ratified (2026-12-23) | slice (T9, T10) |
| D6 | WAR roster | Five seats: correctness, cascading-impact, plan-faithfulness, security, simplicity | PIN-6 · operator-ratified (2026-12-23) | by hand (step H3) |
| D7 | Plan reuse line | Every plan task that draws, loads, opens or counts something names the existing helper it reuses, or says "none exists" | PIN-7 · AI-declared | by hand (step H1) |
| D8 | `devices_page` | Fence it: add the folder's `analysis_options.yaml` include, list it in both fence scripts and in the register's "Hand-written folders" | PIN-8 · AI-declared | slice (T1) |
| D9 | Asset decode detector | A call to `readFile`, `readSample` or `rootBundle.loadString` with a lesson, grammar or lean file constant, outside `lib/quiet_room/lesson_catalog.dart` and the one lean parser, counted by the Dart checker | PIN-9 · AI-declared | slice (T4) |
| D10 | Reach work before the run | `CLAUDE.md`, the review skill and the roster change by hand now, outside WAR, because `/war` cannot run one phase and then wait for plan 3 | PIN-10 · operator-ratified (2026-12-23) | note |
| D11 | Roster and WAR issues | Not WAR tasks: the roster file is untracked, and the issues wait on the Lucas conversation | PIN-11 · operator-ratified (2026-12-23) | note |
| D12 | Lint promotion placement | Phase 2, after Task 1 lands, because Task 1 also edits `tool/check_lint_counts.sh` | PIN-12 · operator-ratified (2026-12-23) | slice (T8) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
| --- | --- | --- | --- | --- |
| A1 | `analyzer` resolves against the pinned Flutter SDK with no version conflict | `flutter analyze` ships an analyzer, so a compatible version exists | Task 1 cannot add the dependency, and Tasks 2 and 3 fall back to review | Task 1's `flutter pub get` in its gate |
| A2 | The counters print the same count on Windows and on Linux CI | All counters read files, not tool output, so no separator differs | `standards-checks` fails on CI at a count measured locally | The first CI run after Phase 1 lands |
| A3 | One lean-file parser exists for D9's exclusion list | The sweep found one at `f43cc18` | The asset-decode count includes the parser itself | Task 4's fixture test and its count review in Task 7 |
| A4 | Plan 3 does not touch `CLAUDE.md` or `.claude/skills/cto-review/` | Plan 3's task `Files:` lists at 2026-12-23 | The by-hand steps conflict with plan 3 at merge | `grep -n -e CLAUDE.md -e cto-review docs/plans/2026-12-19-navigation-and-journeys.md` prints nothing |

## Non-goals / deferred

- Fixing the existing S13, S4, S6 and S9 breaks. A follow-up plan does that once Task 7 gives each a count.
- Any change to WAR's code or prompts.
- Production project references in operator scripts that are not tests.

## New domain terms · Recommended ADRs

None.

## Before the WAR run (by hand, now)

These three steps are not WAR tasks (PIN-10, PIN-11). They run now, beside plan 3, on a small branch and PR. Steps H1 and H2 touch no file plan 3 names (A4). Step H3 is a local file with no commit.

### Step H1: `CLAUDE.md` names the standards
- Files: `CLAUDE.md`
- Add one line: hand-written code follows `docs/standards.md`, and a second way to do one thing is a finding (S13).
- Add D7's reuse line for plans (PIN-7).
- Check: `grep -n "docs/standards.md" CLAUDE.md && grep -niE "names the (existing )?helper it reuses" CLAUDE.md` prints two lines.

### Step H2: The review skill covers all of S13
- Files: `.claude/skills/cto-review/SKILL.md`, `.claude/skills/cto-review/references/dart-client.md`
- Delete the narrow S13 sentence in the `generated-vs-written` bullet.
- Add a `one-way` category: any second implementation of a concern the code already has is a finding (S13). Name the shared kit files to compare against (`lib/quiet_room/quiet_room_controls.dart`, `lesson_catalog.dart`, `report_caught.dart`, `local_day.dart`).
- Give detection recipes in `references/dart-client.md`: `json.decode` outside the catalog, `Navigator.push` beside a named route, a `class _\w*Button` beside `QrPrimaryButton`, and a second date-to-day helper.
- Cite S5 and S8 in the categories that cover them.
- Check (old absent, new present). Join lines first, so a wrap cannot hide the old clause: `! tr '\n' ' ' < .claude/skills/cto-review/SKILL.md | grep -iqE "second way to +do what .?reportCaught.? or .?LessonCatalog" && grep -n "one-way" .claude/skills/cto-review/SKILL.md && grep -nE "\bS5\b" .claude/skills/cto-review/SKILL.md && grep -nE "\bS8\b" .claude/skills/cto-review/SKILL.md && for r in 'json.decode' 'Navigator.push' 'QrPrimaryButton' 'local_day'; do grep -qF "$r" .claude/skills/cto-review/references/dart-client.md || exit 1; done && echo SKILL_OK` prints `SKILL_OK`.

### Step H3: Local WAR roster (D6)
- Files: `.claude/war/config.json` (untracked, local only, no commit)
- Set the roster to the five D6 seats (PIN-6).
- Check: `node -e 'const c=require("./.claude/war/config.json");const l=c.audit.roster.map(s=>s.lens).sort().join(",");if(l!=="cascading-impact,correctness,plan-faithfulness,security,simplicity")process.exit(1);console.log("ROSTER_OK")'` prints `ROSTER_OK`. The `/war` Lead reads this file from the main checkout, so worktrees need no copy.

## Commander's Intent

- **Purpose:** a break of `docs/standards.md` is caught before it lands: by CI where a machine can decide it, and by a review that names the rule where only a person can. (user, 2026-12-23)
- **Method:** point every agent at the standards, widen the review skill, add ratcheted CI checks, and make each rule say what enforces it. Fix enforcement only, not the existing breaks. (user)
- **Mechanism latitude:** script names, the counts file format, the counters' internal structure, and test fixtures are the implementer's choice; substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** no change to WAR's code or prompts · no ratchet baseline is measured before plan 3 lands · `docs/standards.md` stays the one place a rule is stated · the one new package is the `analyzer` dev dependency, with its S11 answer.
- **End state:**
  1. `CLAUDE.md` and the review skill name `docs/standards.md`, and the skill flags any second way · check: Step H1 and Step H2 checks print their lines and `SKILL_OK`.
  2. CI runs a `standards-checks` job that fails on drift in catch endings, disposal, asset decodes, screen-folder imports, dead files, test references to production, and the fence · check: `grep -n "standards-checks" .github/workflows/ci.yml && bash tool/check_standards_counts.test.sh && bash tool/check_standards_counts.sh` prints `STANDARDS_COUNTS_OK`.
  3. No test or rules test can start against `tiny-habits-jf61nl` · check: `node --test firebase/rules-tests/project_guard.test.js tool/migrate_practice_days.test.mjs` passes and `grep -c 'tiny-habits-jf61nl' tool/migrate_practice_days.mjs` prints `0`.
  4. Every rule in `docs/standards.md` says what enforces it · check: Task 9's Done when prints `ENFORCED_BY_OK`.

## Build order (for /war)

Launch `/war` only after plan 3 lands on `main`, and only after Steps H1 to H3 are done.

Phase 1 (the counters and the CI job) → Phase 2 (lint promotion and docs).

Inside Phase 1: Task 1 first; Tasks 2 to 6 in a second wave on `deps: [1]`; Task 7 last on `deps: [1, 2, 3, 4, 5, 6]`.
Inside Phase 2: Task 8 first; Task 9 on `deps: [8]`; Task 10 on `deps: [9]`.

## Phase 1 — Mechanical checks

### Task 1: The `standards-checks` job
- Files: `.github/workflows/ci.yml`, `tool/check_standards_counts.sh`, `tool/check_standards_counts.test.sh`, `pubspec.yaml`, `pubspec.lock`, `lib/components/pages/devices_page/analysis_options.yaml`, `tool/fence_positive_control.sh`, `tool/check_lint_counts.sh`, `docs/architecture/adopted-files.md`
- Plan slice: Add a CI job `standards-checks` (PIN-1) that runs `bash tool/fence_positive_control.sh` and `bash tool/check_standards_counts.sh`. The counts script (PIN-2) runs each counter listed in `tool/standards_counts.txt` (defined-but-not-yet-emitted; produced in Task 7), compares with the recorded count, prints `STANDARDS_COUNTS_OK` or one `STANDARDS_COUNTS_DRIFT <check> recorded=<n> actual=<m>` line per change, and exits 1 on drift, on a missing count, or on a counter that fails to run. Add `analyzer` to `dev_dependencies`, with the S11 answer in a `pubspec.yaml` comment and the commit message. Fence `devices_page` per D8 (PIN-8): its folder file, both fence scripts' folder lists, and the register's "Hand-written folders" row.
- Done when: `bash tool/check_standards_counts.test.sh && bash tool/fence_positive_control.sh | tee /dev/stderr | grep -q devices_page && echo FENCE_NAMES_DEVICES` prints `FENCE_CONTROL_OK` and `FENCE_NAMES_DEVICES`. The test feeds the script a fixture counts file with one fake counter: a matching count prints `STANDARDS_COUNTS_OK`, a changed count prints `STANDARDS_COUNTS_DRIFT` and exits 1, and a counter that fails to run exits 1.
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: S4 catch endings
- Files: `tool/standards/catch_endings.dart`, `test/tool/catch_endings_test.dart`
- Plan slice: Parse each Dart file in the hand-written folders with `package:analyzer`. Count each `catch` clause and bare `on Type` clause whose body has no `reportCaught(...)` call, no `rethrow`, no `throw`, and no `// quiet:` comment inside it. Print one `file:line` per miss, then the count. Write no count by hand; Task 7 measures it.
- Done when: `/c/src/flutter/bin/flutter test test/tool/catch_endings_test.dart`. The test feeds fixtures: a comment-only catch counts 1, a `reportCaught` catch counts 0, a `// quiet: reason` catch counts 0, and a `} catch (e, s) {` on one line parses.
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 3: S6 disposal
- Files: `tool/standards/disposal.dart`, `test/tool/disposal_test.dart`
- Plan slice: For each class field of type `ValueNotifier`, `TextEditingController`, `AnimationController`, `FocusNode` or `StreamController`, count one miss when the class has no `.dispose()` or `.close()` call on that field. The five types are the full set: `StreamSubscription` stays with the `cancel_subscriptions` lint.
- Done when: `/c/src/flutter/bin/flutter test test/tool/disposal_test.dart`. Fixtures: an undisposed notifier counts 1, a disposed one counts 0, and an unclosed `StreamController` counts 1.
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 4: S13 one loader, one placement
- Files: `tool/standards/one_way.dart`, `test/tool/one_way_test.dart`, `docs/standards.md`, `docs/learnings/a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff.md`
- Plan slice: Count two things: asset decodes per D9 (PIN-9), and `import` lines in `lib/quiet_room/**` whose target is under `lib/components/pages/quiet_room_*` (D3, PIN-3). In `docs/standards.md`, replace only the S13 verify command with `dart run tool/standards/one_way.dart`; Task 4 owns that block and Task 9 does not edit it. Update the learnings file, which quotes the old command.
- Done when: `/c/src/flutter/bin/flutter test test/tool/one_way_test.dart && ! grep -rniF 'kCourseLessonsFile' docs/standards.md docs/learnings/a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff.md && grep -n "tool/standards/one_way.dart" docs/standards.md`. The test's fixture `readSample(id, kCourseLessonsFile)` outside the catalog counts 1.
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 5: S10 production refusal
- Files: `test/flutter_test_config.dart`, `firebase/rules-tests/_project_guard.js`, `firebase/rules-tests/course_rules.test.js`, `firebase/rules-tests/delete_cascade.test.js`, `firebase/rules-tests/goals_retired_rules.test.js`, `firebase/rules-tests/goals_rules.test.js`, `firebase/rules-tests/jp_rules.test.js`, `firebase/rules-tests/materials.test.js`, `firebase/rules-tests/sheet_rules.test.js`, `firebase/rules-tests/project_guard.test.js`, `tool/migrate_practice_days.mjs`, `tool/migrate_practice_days.test.mjs`, `tool/standards/prod_refs.sh`
- Plan slice: `flutter_test_config.dart` throws if `Firebase.apps` holds an app whose `options.projectId` is `tiny-habits-jf61nl`. New `_project_guard.js` exports the project id and throws if `GCLOUD_PROJECT` is `tiny-habits-jf61nl`; each of the seven rules test files replaces its own `PROJECT_ID` line with an import of it. `migrate_practice_days.mjs` drops `DEFAULT_PROJECT` and exits nonzero without `--project`; rewrite its test to expect that exit. `prod_refs.sh` counts `tiny-habits-jf61nl` hits under `test/`, `firebase/rules-tests/` and `tool/*.test.*`, minus the two refusal lines. Operator scripts such as `firebase/functions/package.json` are not tests and stay out of scope.
- Done when: `node --test firebase/rules-tests/project_guard.test.js tool/migrate_practice_days.test.mjs && test "$(grep -l "_project_guard" firebase/rules-tests/*.test.js | wc -l)" -ge 7 && ! grep -n 'tiny-habits-jf61nl' tool/migrate_practice_days.mjs && echo PROD_REFUSAL_OK` prints `PROD_REFUSAL_OK`. `project_guard.test.js` sets `GCLOUD_PROJECT=tiny-habits-jf61nl`, requires the guard and expects a throw.
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 6: S9 dead files
- Files: `tool/standards/unreachable.dart`, `test/tool/unreachable_test.dart`
- Plan slice: List hand-written Dart files that no `lib/` file imports (tests excluded), minus `main.dart`, conditional-import targets, and the S9 exemption list. Count them.
- Done when: `/c/src/flutter/bin/flutter test test/tool/unreachable_test.dart`. A fixture file imported only by a test counts 1.
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 7: Measure the baselines
- Files: `tool/standards_counts.txt`
- Plan slice: Run each counter from Tasks 2 to 6 at the integration tip (PIN-2) and write one `<check> <count>` line each, with the counter command the script runs. Record the commit SHA in a `#` header line. Re-measure at the task's rebased base; never copy a count from this plan.
- Done when: `bash tool/check_standards_counts.sh && test "$(grep -cvE '^#' tool/standards_counts.txt)" -eq 6 && echo SIX_COUNTS` prints `STANDARDS_COUNTS_OK` and `SIX_COUNTS` (catch endings, disposal, asset decodes, screen-folder imports, test references to production, unreachable files).
- requiresTest: false
- requiresPackaging: false
- deps: [1, 2, 3, 4, 5, 6]
- target repo: superproject

## Phase 2 — Lint promotion and docs

### Task 8: Lint promotion
- Files: `lib/custom_code/analysis_options.yaml`, `tool/check_lint_counts.sh`
- Plan slice: Placed after Task 1 (PIN-12). Move `always_declare_return_types` from the "Style. Kept visible, never fatal." block to the error block, as `error`, and drop its `# count:` comment. Edit `tool/check_lint_counts.sh` only if its parser breaks on a rule with no `# count:`. The linter-rules form `always_declare_return_types: true` is a different key form and stays. Then plant `foo() => 1;` in a scratch copy of a fenced folder and confirm `flutter analyze` on it exits nonzero; delete the scratch copy.
- Done when: `! grep -nE '^\s*always_declare_return_types: warning' lib/custom_code/analysis_options.yaml && test "$(grep -cE '^\s*always_declare_return_types: error\s*$' lib/custom_code/analysis_options.yaml)" -eq 1 && bash tool/check_lint_counts.sh` prints `LINT_COUNTS_OK`. The linter-rules line `always_declare_return_types: true` stays, so the check counts only the `warning` and `error` forms (operator ruling, phase 2 checkpoint, 2026-12-25).
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 9: `docs/standards.md`
- Files: `docs/standards.md`
- Plan slice: Every section except Task 4's S13 verify block. Each rule S1 to S13 gains one `Enforced by:` line that names its real check path, or says "review only"; paths are concrete files, never globs. S5 per D4 (PIN-4), S3 per D5 (PIN-5). S10's guard sentence names Task 5's refusals. De-mirror the measured split: drop the dated line counts and keep only the command that measures them, so no number can go stale.
- Done when: `test "$(grep -c '^Enforced by:' docs/standards.md)" -eq 13 && test "$(grep '^Enforced by:' docs/standards.md | grep -cE '(tool|\.github|lib)/')" -ge 6 && grep '^Enforced by:' docs/standards.md | grep -oE '(tool|lib|test|\.github)/[^ )]+' | while read f; do test -e "$f" || { echo MISSING $f; exit 1; }; done && ! grep -nE '28,603|92,334|26,178|1,820|31%|Measured 2026-11-28' docs/standards.md && echo ENFORCED_BY_OK` prints `ENFORCED_BY_OK`.
- requiresTest: false
- requiresPackaging: false
- deps: [8]
- target repo: superproject

### Task 10: `docs/architecture/adopted-files.md`
- Files: `docs/architecture/adopted-files.md`
- Plan slice: Add the `bca3601` partial-cut rows per D5 (PIN-5), one per file: `lib/backend/backend.dart`, `new_habit_component_widget.dart`, `progress_page_model.dart`, `habit_preview_component_widget.dart`, `goal_habit_list_item_model.dart`, `single_unactive_habit_list_item_model.dart`, `push_notifications_handler.dart`. The first cell of each row names its file.
- Done when: `for f in backend.dart new_habit_component_widget.dart progress_page_model.dart habit_preview_component_widget.dart goal_habit_list_item_model.dart single_unactive_habit_list_item_model.dart push_notifications_handler.dart; do test "$(grep -cE "^\|[^|]*$f[^|]*\|.*bca3601" docs/architecture/adopted-files.md)" -ge 1 || exit 1; done && echo ROWS_OK` prints `ROWS_OK`.
- requiresTest: false
- requiresPackaging: false
- deps: [9]
- target repo: superproject

## Deferred validations (backstops)

- The widened S13 skill clause and the `simplicity` seat catch a duplicate UI piece · why deferred: no duplicate exists to review until a later change adds one · runner: the operator reads the `simplicity` seat's verdicts in the first `/war` run after Step H3.
- The counts match on Linux CI (A2) · why deferred: CI runs only after the PR is pushed · runner: the `standards-checks` job on the plan's landing PR.

## Notes / conscious deviations

- **Task numbers changed at conversion.** Old → new: 4→1, 5→2, 6→3, 7→4, 8→5, 9→6, 9b→7, 10→8, 11→9, 12→10. Old Tasks 1, 2 and 3 are now Steps H1, H2 and H3. Old Task 13 is the follow-up below. The red-team report uses the old numbers.
- **`dart test` became `flutter test`.** The project has no `test` package, so `dart test` cannot run the tool tests. Found at conversion, after red-team round 2.
- **WAR Setup:** the local config's `overrides.workingBranch` still names `dev/2026-11-30-learning-mastery`; pass `--working` or update it at launch. The test-floor pattern `*_test.dart */test_*.py *.test.js` covers every `requiresTest` task here, and the floor always adds `*.test.sh`.
- **Follow-up after the Lucas conversation (calendar reminder 2026-12-28), not a WAR task:** draft five issues, each with `Problem:`, `Evidence:` and `Ask:` lines, and file them on `Ljferrer/WorkAuditRefine` only if Lucas agrees.

| # | Issue | Ask |
| --- | --- | --- |
| W1 | Workers and auditors never load the target repo's standards doc | A config key such as `standardsDoc`, read into every worker and auditor prompt |
| W2 | Plan-faithfulness passes code that follows its plan but breaks a project standard | A `standards` lens, or a standards check inside plan-faithfulness |
| W3 | The plan interview never asks what a task reuses | A reuse question per task in `war-strategy`'s interview |
| W4 | A roster can drop every duplication lens with no warning | `war-room` warns when no seat covers `simplicity` |
| W5 | The roster accepts custom lens names, but it is unclear where a custom lens's text comes from | Document custom lens text, or reject unknown names |

## Open decisions

None.
