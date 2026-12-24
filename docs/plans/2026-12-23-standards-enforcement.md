# Standards enforcement: make every rule reach the agent that writes the code, and make the mechanical ones fail CI

Status: draft, 2026-12-23. Red-team rounds 1 and 2 patched (`docs/red-team/2026-12-23-standards-enforcement.md`). Not approved.

**Evidence consumed**:
- `docs/standards.md` (S1..S13) at `f43cc18` · read
- `.claude/skills/cto-review/SKILL.md` at `f43cc18` · read (lines 258 to 260, the S13 clause in the `generated-vs-written` bullet)
- `.github/workflows/ci.yml`, `tool/check_lint_counts.sh`, `tool/fence_positive_control.sh` at `f43cc18` · read
- `lib/custom_code/analysis_options.yaml` (the seam lint file) at `f43cc18` · read
- `.claude/war/config.json` (local WAR run config, not tracked) · read
- WAR plugin 0.21.47 `agents/war-worker.md`, `agents/war-auditor.md`, `skills/war-room/SKILL.md` · read
- The four-reviewer standards sweep of 2026-12-23 (this session), at `f43cc18` · read
- `docs/plans/2026-12-19-navigation-and-journeys.md` (plan 3, WAR run `1896867a`, phase 5 of 10 running on 2026-12-23) · read

## Commander's Intent

- **Purpose:** a break of `docs/standards.md` is caught before it lands: by CI where a machine can decide it, and by a review that names the rule where only a person can. (user, 2026-12-23)
- **Method:** point every agent at the standards, widen the review skill, add ratcheted CI checks, and make each rule say what enforces it. Fix enforcement only, not the existing breaks. (user)
- **Mechanism latitude:** script names, the counts file format, and test fixtures are the implementer's choice, while the End states hold.
- **Binding guardrails:** no change to WAR's code or prompts · no ratchet baseline is measured before plan 3 lands · `docs/standards.md` stays the one place a rule is stated · the one new package is the `analyzer` dev dependency, with its S11 answer.
- **End state:** see `## End state` at the foot of this plan. Each item carries its check.

## Context: the gap

A standard holds when a lint or a CI step backs it. It drifts when only prose or review backs it.

| Standard | Backed by today | State at `f43cc18` |
| --- | --- | --- |
| S1 | Lint and CI | Holds. `devices_page/` is hand-written and unfenced. |
| S4 | Lint, in part | About 8 to 13 catch clauses end in none of the three endings, depending on the detector. All pass CI. |
| S6 | Lint, in part | 4 of 45 owned objects are never disposed or closed. |
| S9 | Prose | 8 unreachable items, 4 files with commented-out code. |
| S10 | CI, in part | The refusal on `tiny-habits-jf61nl` that S10 names does not exist. |
| S13 | Prose and one review line | 10 breaks, among them the tree trunk drawn 4 ways (1 painter, 3 box or branch layouts). |

The enforcement gaps, each verified in the sweep:

1. **The review skill narrows S13.** `SKILL.md:259-260` flags only a second `reportCaught` or `LessonCatalog`. A second trunk, button or loader passes.
2. **No agent prompt names `docs/standards.md`.** `CLAUDE.md` names only `docs/learnings/`. The WAR worker and auditor prompts name neither.
3. **The local WAR roster has no duplication lens.** `.claude/war/config.json` swaps the default `simplicity` seat for `security`.
4. **Plans ask for new work without naming what to reuse.** Four tree plans each asked for "a trunk". Plan-faithfulness auditors passed each copy.
5. **`empty_catches` passes a catch whose body is only a comment.** Nothing checks the three S4 endings.
6. **No lint covers `ValueNotifier`, `TextEditingController`, `AnimationController` or `FocusNode` disposal.**
7. **The S13 verify command passes falsely.** It greps `readFile(kCourseLessonsFile)` and misses `readSample(id, kCourseLessonsFile)` at `material_step.dart:172`.
8. **CI never runs `tool/fence_positive_control.sh`.**
9. **Mechanical rules stay prose**, against the doc's own rule "if a standard can be a lint, it must be a lint": screen-folder imports, one loader per asset, the production refusal, dead files.

## Pivotal constraints

- **No change to WAR itself.** WAR gaps become issues on `Ljferrer/WorkAuditRefine`. The local `.claude/war/config.json` is this project's run config, so it may change.
- **Plan 3 lands first for app-code work.** Phase 1 touches no app code and runs now. Phases 2 to 4 start only after plan 3 (`2026-12-19-navigation-and-journeys`) lands on `main`. Every ratchet baseline is measured at that landed tip, in Task 4. (user, 2026-12-23)
- **This plan fixes enforcement, not violations.** The one exception: a check that cannot exist without a small code change (the S10 refusal).
- **Ratchet, never a cliff.** A check with live violations records its count and fails on any change, as `tool/check_lint_counts.sh` does. It becomes zero-tolerance only at zero.
- **One new dev dependency, `analyzer`.** The catch and disposal checks parse Dart, because a brace-matching shell pass miscounted (13 misses with false positives against 8 by hand). S11 answer: `analyzer` is the Dart team's own package, which `flutter analyze` already runs on. If it goes unmaintained, delete the two Dart checks and their counts, and S4 and S6 fall back to review. (user, 2026-12-23)
- **Duplicate UI stays a review finding.** No painter or trunk ratchet: a `CustomPainter` count measures charts, not trunks. The widened S13 skill clause and the `simplicity` seat carry it. (user, 2026-12-23)
- `docs/standards.md` stays the one place a rule is stated (its "One rule, one home" section).
- `flutter` and `dart` are not on PATH locally. Scripts default to `/c/src/flutter/bin/`, else PATH, as the existing tools do.
- Mark is the only user (memory `app-not-live-no-migration-needed`), so no check needs a migration path.

## Decisions

| ID | Decision | Choice | Status |
| --- | --- | --- | --- |
| D1 | Where the new checks live | One script per check in `tool/`, each with a `.test.sh` or Dart test beside it, all run by one new CI job `standards-checks` (Task 4) | Settled |
| D2 | Ratchet file | `tool/standards_counts.txt`, one `<check> <count>` line each, written by Task 4 at plan 3's landed tip. `tool/check_standards_counts.sh` reads it and fails on any change | Settled |
| D3 | S13 placement baseline | `lib/quiet_room/**` importing from `lib/components/pages/quiet_room_*` starts as a ratchet at Task 4's measured count, not a ban | Settled |
| D4 | S5 placement map | Rewrite S5 to name `lib/quiet_room/` as the home for shared logic, matching S13 and the code. `custom_functions.dart` and `actions.dart` stay the home for generated-side logic only | operator-ratified (2026-12-23) |
| D5 | S3 partial cuts | A commit that deletes lines inside a kept generated file is an adoption and needs a register row | operator-ratified (2026-12-23) |
| D6 | WAR roster | Five seats: correctness, cascading-impact, plan-faithfulness, security, simplicity | operator-ratified (2026-12-23) |
| D7 | Plan reuse line | Every plan task that draws, loads, opens or counts something names the existing helper it reuses, or says "none exists" | Settled |
| D8 | `devices_page` | Fence it: add the folder's `analysis_options.yaml` include, list it in both fence scripts and in the register's "Hand-written folders" | AI-declared |
| D9 | Asset decode detector | A call to `readFile`, `readSample` or `rootBundle.loadString` with a lesson, grammar or lean file constant, outside `lib/quiet_room/lesson_catalog.dart` and `lib/quiet_room/lessons/lean_doc.dart` (or wherever Task 4 finds the one lean parser), counted by the Dart checker | AI-declared |

## Phase 1: Reach (every agent sees the rules) · runs now, beside plan 3

Phase 1 touches no file plan 3 names, so it can land while plan 3 runs.

### Task 1: `CLAUDE.md` names the standards
- Files: `CLAUDE.md`
- Deps: none
- Add one line: hand-written code follows `docs/standards.md`, and a second way to do one thing is a finding (S13).
- Add D7's reuse line for plans.
- Check: `grep -n "docs/standards.md" CLAUDE.md && grep -niE "names the (existing )?helper it reuses" CLAUDE.md` prints two lines.

### Task 2: The review skill covers all of S13
- Files: `.claude/skills/cto-review/SKILL.md`, `.claude/skills/cto-review/references/dart-client.md`
- Deps: none
- Delete the narrow S13 sentence in the `generated-vs-written` bullet (lines 258 to 260).
- Add a `one-way` category: any second implementation of a concern the code already has is a finding (S13). Name the shared kit files to compare against (`lib/quiet_room/quiet_room_controls.dart`, `lesson_catalog.dart`, `report_caught.dart`, `local_day.dart`).
- Give detection recipes in `references/dart-client.md`: `json.decode` outside the catalog, `Navigator.push` beside a named route, a `class _\w*Button` beside `QrPrimaryButton`, and a second date-to-day helper.
- Cite S5 and S8 in the categories that cover them.
- Check (old absent, new present). Join lines first, so a wrap cannot hide the old clause: `! tr '\n' ' ' < .claude/skills/cto-review/SKILL.md | grep -iqE "second way to +do what .?reportCaught.? or .?LessonCatalog" && grep -n "one-way" .claude/skills/cto-review/SKILL.md && grep -nE "\bS5\b" .claude/skills/cto-review/SKILL.md && grep -nE "\bS8\b" .claude/skills/cto-review/SKILL.md && for r in 'json.decode' 'Navigator.push' 'QrPrimaryButton' 'local_day'; do grep -qF "$r" .claude/skills/cto-review/references/dart-client.md || exit 1; done`

### Task 3: Local WAR roster (D6)
- Files: `.claude/war/config.json` (untracked, local only, no commit)
- Deps: none
- Set the roster to the five D6 seats.
- Check (manual, local only, since no clone carries the file): `node -e 'const c=require("./.claude/war/config.json");const l=c.audit.roster.map(s=>s.lens).sort().join(",");if(l!=="cascading-impact,correctness,plan-faithfulness,security,simplicity")process.exit(1)'` exits 0. The `/war` Lead reads this file from the main checkout, so worktrees need no copy.

## Phase 2: Mechanical checks · starts after plan 3 lands

### Task 4: The `standards-checks` job
- Files: `.github/workflows/ci.yml`, `tool/check_standards_counts.sh`, `tool/check_standards_counts.test.sh`, `pubspec.yaml`, `pubspec.lock`, `lib/components/pages/devices_page/analysis_options.yaml`, `tool/fence_positive_control.sh`, `tool/check_lint_counts.sh`, `docs/architecture/adopted-files.md`
- Deps: plan 3 landed on `main`
- Add a CI job `standards-checks` that runs `bash tool/fence_positive_control.sh` and `bash tool/check_standards_counts.sh`.
- `check_standards_counts.sh` runs each counter listed in `tool/standards_counts.txt` (Tasks 5 to 9), compares with `tool/standards_counts.txt`, prints `STANDARDS_COUNTS_OK` or one `STANDARDS_COUNTS_DRIFT <check> recorded=<n> actual=<m>` line per change, and exits 1 on drift, on a missing count, or on a counter that fails to run.
- Add `analyzer` to `dev_dependencies`, with the S11 answer in a `pubspec.yaml` comment and the commit message.
- Fence `devices_page` per D8: its folder file, both fence scripts' folder lists, and the register's "Hand-written folders" row.
- Check: `bash tool/check_standards_counts.test.sh` passes. It feeds the script a fixture counts file with one fake counter: a matching count prints `STANDARDS_COUNTS_OK`, a changed count prints `STANDARDS_COUNTS_DRIFT` and exits 1, and a counter that fails to run exits 1. `bash tool/fence_positive_control.sh` prints `FENCE_CONTROL_OK` and its output names `devices_page`.

Tasks 5 to 9 each add one counter and carry `Deps: Task 4`. None writes a count by hand. Task 9b measures them all at once.

### Task 5: S4 catch endings
- Files: `tool/standards/catch_endings.dart`, `test/tool/catch_endings_test.dart`
- Deps: Task 4
- Parse each Dart file in the hand-written folders with `package:analyzer`. Count each `catch` clause and bare `on Type` clause whose body has no `reportCaught(...)` call, no `rethrow`, no `throw`, and no `// quiet:` comment inside it. Print one `file:line` per miss, then the count.
- Check: `dart test test/tool/catch_endings_test.dart` passes. The test feeds fixtures: a comment-only catch counts 1, a `reportCaught` catch counts 0, a `// quiet: reason` catch counts 0, and a `} catch (e, s) {` on one line parses.

### Task 6: S6 disposal
- Files: `tool/standards/disposal.dart`, `test/tool/disposal_test.dart`
- Deps: Task 4
- For each class field of type `ValueNotifier`, `TextEditingController`, `AnimationController`, `FocusNode` or `StreamController`, count one miss when the class has no `.dispose()` or `.close()` call on that field. The five types are the full set: `StreamSubscription` stays with the `cancel_subscriptions` lint.
- Check: `dart test test/tool/disposal_test.dart` passes. Fixtures: an undisposed notifier counts 1, a disposed one counts 0, and an unclosed `StreamController` counts 1.

### Task 7: S13 one loader, one placement
- Files: `tool/standards/one_way.dart`, `test/tool/one_way_test.dart`, `docs/standards.md` (the S13 verify block only), `docs/learnings/a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff.md`
- Deps: Task 4
- Count two things: asset decodes per D9, and `import` lines in `lib/quiet_room/**` whose target is under `lib/components/pages/quiet_room_*` (D3).
- Replace the S13 verify command in `docs/standards.md` with `dart run tool/standards/one_way.dart`. Task 7 owns that block. Task 11 does not edit it.
- Check: `dart test test/tool/one_way_test.dart` passes (a fixture `readSample(id, kCourseLessonsFile)` outside the catalog counts 1). Then old absent, case-insensitive on the constant: `! grep -niF 'kCourseLessonsFile' docs/standards.md && grep -n "tool/standards/one_way.dart" docs/standards.md`. Also update `docs/learnings/a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff.md:42`, which quotes the old command, and add it to Files.

### Task 8: S10 production refusal
- Files: `test/flutter_test_config.dart`, `firebase/rules-tests/_project_guard.js` (new), the seven rules test files that call `initializeTestEnvironment` (`course_rules`, `delete_cascade`, `goals_retired_rules`, `goals_rules`, `jp_rules`, `materials`, `sheet_rules`, each `.test.js`), `firebase/rules-tests/project_guard.test.js` (new), `tool/migrate_practice_days.mjs`, `tool/migrate_practice_days.test.mjs`, `tool/standards/prod_refs.sh`
- Deps: Task 4
- `flutter_test_config.dart` throws if `Firebase.apps` holds an app whose `options.projectId` is `tiny-habits-jf61nl`.
- New `_project_guard.js` exports the project id and throws if `GCLOUD_PROJECT` is `tiny-habits-jf61nl`. Each of the seven files replaces its own `PROJECT_ID` line with an import of it.
- `migrate_practice_days.mjs` drops `DEFAULT_PROJECT` and exits nonzero without `--project`. Rewrite the test at `migrate_practice_days.test.mjs:104` to expect that exit.
- `prod_refs.sh` counts `tiny-habits-jf61nl` hits under `test/`, `firebase/rules-tests/` and `tool/*.test.*`, minus the two refusal lines. Ratchet it in Task 4's counts file. Operator scripts such as `firebase/functions/package.json` (`-P tiny-habits-jf61nl` for serve, shell and logs) are not tests and stay out of scope.
- Check: `project_guard.test.js` sets `GCLOUD_PROJECT=tiny-habits-jf61nl`, requires the guard and expects a throw. `test "$(grep -l "_project_guard" firebase/rules-tests/*.test.js | wc -l)" -ge 7`. `node --test tool/migrate_practice_days.test.mjs` passes with the no-default expectation. Old absent across the whole file, comments included: `! grep -n 'tiny-habits-jf61nl' tool/migrate_practice_days.mjs`.

### Task 9: S9 dead files
- Files: `tool/standards/unreachable.dart`, `test/tool/unreachable_test.dart`
- Deps: Task 4
- List hand-written Dart files that no `lib/` file imports (tests excluded), minus `main.dart`, conditional-import targets, and the S9 exemption list. Count them.
- Check: `dart test test/tool/unreachable_test.dart` passes (a fixture file imported only by a test counts 1).

### Task 9b: Measure the baselines
- Files: `tool/standards_counts.txt`
- Deps: Tasks 4 to 9
- Run each counter from Tasks 5 to 9 at the landed tip and write one `<check> <count>` line each. Record the commit SHA in the header line.
- Check: `bash tool/check_standards_counts.sh` prints `STANDARDS_COUNTS_OK`, and `test "$(grep -cvE '^#' tool/standards_counts.txt)" -eq 6` (catch endings, disposal, asset decodes, screen-folder imports, test references to production, unreachable files).

### Task 10: Lint promotion
- Files: `lib/custom_code/analysis_options.yaml`, `tool/check_lint_counts.sh` (only if its parser breaks on a rule with no `# count:`)
- Deps: none within the phase
- Move `always_declare_return_types` from the "Style. Kept visible, never fatal." block to the error block, as `error`, and drop its `# count:` comment.
- Check (new present, old absent, one entry): `test "$(grep -cE '^\s*always_declare_return_types: ' lib/custom_code/analysis_options.yaml)" -eq 1 && grep -nE '^\s*always_declare_return_types: error\s*$' lib/custom_code/analysis_options.yaml`, and `bash tool/check_lint_counts.sh` still prints `LINT_COUNTS_OK`. The linter-rules line `always_declare_return_types: true` (line 75) is a different key form and stays. Then plant `foo() => 1;` in a copy of a fenced folder and expect `flutter analyze` on that folder to exit nonzero.

## Phase 3: Docs tell the truth · after Phase 2

### Task 11: `docs/standards.md`
- Files: `docs/standards.md` (every section except Task 7's S13 verify block)
- Deps: Tasks 4 to 10
- Each rule S1 to S13 gains one `Enforced by:` line that names its real check path, or says "review only".
- S5 per D4, S3 per D5.
- S10's guard sentence names Task 8's refusals.
- De-mirror the measured split: drop the dated line counts and keep only the command that measures them, so no number can go stale.
- `Enforced by:` lines name concrete files, never globs.
- Check: `test "$(grep -c '^Enforced by:' docs/standards.md)" -eq 13`. At least the six rules this plan mechanizes name a path: `test "$(grep '^Enforced by:' docs/standards.md | grep -cE '(tool|\.github|lib)/')" -ge 6`. Every named path exists: `grep '^Enforced by:' docs/standards.md | grep -oE '(tool|lib|test|\.github)/[^ )]+' | while read f; do test -e "$f" || { echo MISSING $f; exit 1; }; done`. Old absent: the dated split is gone from the whole file: `! grep -nE '28,603|92,334|26,178|1,820|31%|Measured 2026-11-28' docs/standards.md`.

### Task 12: `docs/architecture/adopted-files.md`
- Files: `docs/architecture/adopted-files.md`
- Deps: Task 4 (the `devices_page` row lands there), Task 11 (D5 wording)
- Add the `bca3601` partial-cut rows per D5, one per file: `lib/backend/backend.dart`, `new_habit_component_widget.dart`, `progress_page_model.dart`, `habit_preview_component_widget.dart`, `goal_habit_list_item_model.dart`, `single_unactive_habit_list_item_model.dart`, `push_notifications_handler.dart`.
- Check: each file has its own table row that cites the commit: `for f in backend.dart new_habit_component_widget.dart progress_page_model.dart habit_preview_component_widget.dart goal_habit_list_item_model.dart single_unactive_habit_list_item_model.dart push_notifications_handler.dart; do test "$(grep -cE "^\|[^|]*$f[^|]*\|.*bca3601" docs/architecture/adopted-files.md)" -ge 1 || exit 1; done`. The first cell of the row names the file, so one row listing all seven fails.

## Phase 4: WAR issues · file only, after you talk to Lucas

### Task 13: Draft the five WAR issues
- Files: `docs/plans/2026-12-23-standards-enforcement.md` (this section's appendix)
- Deps: the Lucas conversation (calendar reminder 2026-12-28)
- Write a title, a problem paragraph with evidence, and an ask for each row below. File them on `Ljferrer/WorkAuditRefine` only if Lucas agrees.
- Check: the appendix holds five `### W<n>` headings, each with `Problem:`, `Evidence:` and `Ask:` lines.

| # | Issue | Ask |
| --- | --- | --- |
| W1 | Workers and auditors never load the target repo's standards doc | A config key such as `standardsDoc`, read into every worker and auditor prompt |
| W2 | Plan-faithfulness passes code that follows its plan but breaks a project standard | A `standards` lens, or a standards check inside plan-faithfulness |
| W3 | The plan interview never asks what a task reuses | A reuse question per task in `war-strategy`'s interview |
| W4 | A roster can drop every duplication lens with no warning | `war-room` warns when no seat covers `simplicity` |
| W5 | The roster accepts custom lens names, but it is unclear where a custom lens's text comes from | Document custom lens text, or reject unknown names |

## Out of scope

- Fixing the existing S13, S4, S6 and S9 breaks. A follow-up plan does that once Task 4 gives each a count.
- Any change to WAR's code or prompts.
- Production project references in operator scripts that are not tests.

## End state

1. `CLAUDE.md` and the review skill name `docs/standards.md`, and the skill flags any second way · check: Task 1 and Task 2 checks.
2. CI runs a `standards-checks` job that fails on drift in catch endings, disposal, asset decodes, screen-folder imports, dead files, test references to production, and the fence · check: `grep -n "standards-checks" .github/workflows/ci.yml`, Task 4's test and Task 9b's check.
3. No test or rules test can start against `tiny-habits-jf61nl` · check: Task 8 checks.
4. Every rule in `docs/standards.md` says what enforces it · check: Task 11 check.
5. Five WAR issues are drafted, held for the Lucas conversation · check: Task 13 check.
