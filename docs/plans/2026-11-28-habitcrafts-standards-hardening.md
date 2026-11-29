# HabitCrafts standards hardening: DHH rules, a fence that covers Quiet Room, and the code moved to meet it

**Evidence consumed**, one row per linked artifact:
- `docs/standards.md` (S1..S11) at `aaf02b6` · read
- `lib/custom_code/analysis_options.yaml` (the seam lint file) at `aaf02b6` · read
- `lib/main.dart` (the Crashlytics hook) at `aaf02b6` · read
- `lib/custom_code/actions/delete_group_member_list_action.dart` at `aaf02b6` · read
- `lib/components/pages/quiet_room_mastery/leitner.dart`, `scheduler.dart`, `test/fsrs_test.dart` at `aaf02b6` · read
- `.claude/skills/cto-review/SKILL.md` at `aaf02b6` · read (the `lib/components/` generated claim)
- `.github/workflows/ci.yml` at `aaf02b6` · read (stale comments)
- The 2026-11-26 five-repo code quality assessment (this session) · read, HabitCrafts rows only

**Trials run**:
- TRIAL-1 · fact trial · the seam rules applied to all seven `quiet_room_*` folders through a one-line `analysis_options.yaml` that includes `../../../custom_code/analysis_options.yaml`, then `flutter analyze lib/components/pages lib/custom_code` at `aaf02b6`. Result: Quiet Room shows 0 errors, 5 warnings (3 `avoid_dynamic_calls` in `quiet_room_drills_widget.dart`, 1 `unawaited_futures` in `quiet_room_lesson_widget.dart`, 1 in `seed_confirm_widget.dart`) and 3 infos. The nested include resolves. Files removed after the run.

## Context — the gap / problem

- The standards say hand-written code is about 1,800 lines, 3% of `lib/`. That is now false: hand-written Dart is 28,603 of 92,334 lines in `lib/`, about 31%, almost all of it Quiet Room in `lib/components/pages/quiet_room_*` (26,178 lines). Measured with plain `wc -l`, blank and comment lines included: `cat lib/components/pages/quiet_room_*/*.dart lib/custom_code/*/*.dart lib/flutter_flow/quiet_room.dart | wc -l` against `find lib -name '*.dart' | xargs cat | wc -l` (verified: red-team claims-vs-reality at `3ee4f11`).
- The strict lint fence covers only `lib/custom_code/`, about 7% of the hand-written code (verified: `analysis_options.yaml` census at `aaf02b6`).
- The review skill lists `lib/components/` as machine-generated, so it skips all of Quiet Room (verified: `.claude/skills/cto-review/SKILL.md` at `aaf02b6`).
- CI blocks only on `error`. A `warning` fence blocks nothing (verified: `ci.yml` `flutter analyze --no-fatal-infos --no-fatal-warnings` at `aaf02b6`).
- Two delete actions call `writeBatch.commit()` without `await`, so a failed delete reports success. This is the S4 failure shape, in a path that has shipped broken before (verified: `delete_group_member_list_action.dart` at `aaf02b6`).
- 71 `catch (` sites exist in Quiet Room and `lib/custom_code`, plus three bare `on Type { }` clauses with no `catch`: `jp_store_web.dart` (rethrows), `plan_builder.dart` and `relaunch.dart` (both swallow the error). About a dozen catch sites report the error, through 17 `FlutterError.reportError(` calls in 10 files, some outside any catch (a `_report` helper, an `onError` callback). `FlutterError.reportError` goes to `main.dart` routes to `recordFlutterFatalError`. A handled error counts as a crash on a phone, and goes only to the console on the web (verified: grep and `lib/main.dart` at `aaf02b6`).
- Quiet Room uses `Map<String, dynamic>` in about 190 places (`grep -rhoE 'Map<String, *dynamic>' lib/components/pages/quiet_room_* | wc -l`). `assets/lessons/jp_lessons.json` is loaded and parsed in four files: `quiet_room_lesson_widget.dart`, `quiet_room_library_widget.dart`, `item_catalog.dart` and `quiet_room_practice_widget.dart`. The lesson widget also names the path in its header comment. `jp_study_kit.dart` loads `jp_grammar.json` (verified: `grep -rn 'jp_lessons.json' lib` at `3ee4f11`).
- About 490 to 545 comment lines cite plan IDs, depending on the pattern used (`PIN-`, `D` plus a number, `Task` plus a number, plan dates). PIN numbers restart in every plan, so a bare ID is ambiguous (verified: grep at `aaf02b6`).
- `leitner.dart` (72 lines) has no caller in app code. Only `test/fsrs_test.dart` creates a `LeitnerScheduler`. Plan decision D13 of `docs/plans/2026-11-02-jp-mastery-queue.md` kept it as the FSRS fallback, and the file already opens with a D13 header that gives the switch condition but not the source plan (verified: grep and `leitner.dart` header at `3ee4f11`).
- `docs/architecture/adopted-files.md` already exists as the S3 register of generated files a human has edited. The review skill points at it (verified: `.claude/skills/cto-review/SKILL.md` at `3ee4f11`).
- Most DHH ideas already live in S1 (omakase), S5 (thin widgets) and S9 (delete it). Clear domain names and one way per task have no rule (verified: `docs/standards.md` headings at `aaf02b6`).

## Pivotal constraints

- `docs/standards.md` stays the only place a rule is stated. Existing IDs S1..S11 never change.
- A rule becomes `error` only at zero violations. Rules with live violations stay `warning` with their count in the file.
- New lint rules never go in the root `analysis_options.yaml`.
- `flutter` is not on PATH. Every command uses `/c/src/flutter/bin/flutter`.
- No Firestore schema, rules or Cloud Functions change in this plan.
- Branch reconciliation is done: #181 and #213 merged to `main` on 2026-11-28 (user).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Scope | Standards plus moving the code to meet them | (user) | PIN-1→guardrail |
| D2 | Branch reconciliation | Done by hand before this plan, not a phase | (user) | PIN-2→note |
| D3 | Quiet Room fence | One `analysis_options.yaml` per `quiet_room_*` folder, and one in `lib/quiet_room/`, that includes the seam file. `lib/flutter_flow/quiet_room.dart` stays unfenced, named in the register as the one unfenced hand-written file (PIN-12). Fix the 5 warnings, then promote `unawaited_futures` and `avoid_dynamic_calls` to `error` in the seam | (user) · TRIAL-1 | PIN-3→slice (T4, T7, T10, T12) + end-state 1, 2, 3 · PIN-12→slice (T5, T12) + end-state 3 |
| D4 | Delete actions | Await the commit, let failure reach the caller, take the database as an optional parameter, test with `fake_cloud_firestore`. Split the deletes into batches of at most 500 writes, the Firestore batch limit (PIN-16, amends PIN-4) | (user) | PIN-4→slice (T3) + end-state 4 ‡ · PIN-16→slice (T3) + end-state 4 |
| D5 | Plan IDs in comments | An ID stays only beside the plain-words reason. Each file names its source plan once. Fix bare IDs when the code is touched, no bulk rewrite | (user) | PIN-5→slice (T5) + guardrail |
| D6 | Leitner fallback | Keep `leitner.dart`. Add a D13 header with the switch condition. S9 gets an exemption list with Leitner as entry one | (user) | PIN-6→slice (T5, T6) + end-state 8 |
| D7 | Rule placement | PIN-3 into S1, PIN-6 into S9. New S12 (a comment gives the reason, an ID only beside it) and S13 (name things in the domain's words, one way to do each thing). No renumbering | (user) | PIN-7→slice (T5) + end-state 8 |
| D8 | Error reporting | One `reportCaught(error, stack, reason:)` helper: non-fatal Crashlytics on a phone, console on the web. Every `catch` calls it, rethrows, or carries a `// quiet:` comment with the reason. S4 names the helper | (user) | PIN-8→slice (T1, T7..T11) + end-state 5, 6, 7 ‡ |
| D9 | Typed lesson models | One `LessonCatalog` parses each lesson JSON file once into typed classes. The four parsers read from it. Firestore and SQLite data stay maps | (user) | PIN-9→slice (T2, T7) + end-state 5, 10 |
| D11 | Recorded lint counts | A CI drift check compares the per-rule warning counts recorded in the seam lint file with the analyzer's real counts and fails on any difference. `ci.yml` comments point to the seam file and repeat no count. The `standards.md` line split is a dated snapshot that carries its command (S8) | (user) | PIN-13→slice (T5, T13) + end-state 11 |
| D12 | Fence positive control | A script plants an `unawaited_futures` probe in each fenced folder, expects an analyzer `error`, and always deletes the probe | (user) | PIN-14→slice (T12) + end-state 2 |
| D13 | Catch review | End state 7 stays a judged check: telling a block that reports from one that swallows needs code structure, which a text scan cannot read, and a custom lint plugin is out of scope | (user) | PIN-15→end-state 7 |
| D10 | Code location | Quiet Room stays in place. One authorship register: `docs/architecture/adopted-files.md` gains a "Hand-written folders" section beside its adopted-file list, and the review skill reads that one file. New shared code goes in `lib/quiet_room/` | (user) | PIN-10→slice (T1, T2, T5) + end-state 9 · PIN-11→guardrail + slice (T5) + end-state 9 |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | The nested include (folder file, then seam, then root) resolves for every `quiet_room_*` folder | TRIAL-1 at `aaf02b6` | the fence silently covers nothing | End state 2 (the positive control) |
| A2 | `fake_cloud_firestore` supports `batch().delete()` and `commit()`. A commit fails on demand through `mock_exceptions`: `whenCalling(Invocation.method(#delete, null)).on(docRef).thenThrow(...)` makes the batched delete throw out of `commit()` | (verified: red-team dep-resolves, `fake_cloud_firestore` 3.0.2 resolves and a batch-delete test passes at `3ee4f11`) | T3 test harder to write | T3 `Done when` |
| A3 | An optional named `db` parameter on the two FlutterFlow custom actions breaks no caller | the single caller in `group_manage_list_item_widget.dart` passes one positional argument (grep at `aaf02b6`) | analyze error at the call site | End state 1 |
| A4 | The typed classes cover every field the four parsers read today | [assumed: the worker surveys each parser first — if wrong: a runtime gap on a lesson screen] | blank or broken lesson text | T2 test loads the real asset files · End state 5 |
| A6 | No other branch edits the Quiet Room catch sites while this plan runs | branches reconciled 2026-11-28 (user) | rebase conflicts in Phase 2 | none |

## Non-goals / deferred

- Typed models for the Firestore event log and the SQLite store (D9 option B, a later plan).
- Moving Quiet Room out of `lib/components/pages/` (D10 option B).
- A bulk rewrite of the plan-ID comment lines.
- Promoting `avoid_print`, `invalid_null_aware_operator`, `unnecessary_null_comparison` or `body_might_complete_normally_nullable` to `error`. They keep their counts.
- Any change to the generated FlutterFlow tree outside the files named here.

## New domain terms · Recommended ADRs

- **Hand-written folders**: a section of `docs/architecture/adopted-files.md` that lists the folders whose code people write. Together with the adopted-file list it is the one authorship register. Authorship, not folder, decides which rules apply.
- **Quiet catch**: a `catch` or bare `on Type` clause that neither reports nor rethrows, allowed only with a `// quiet:` comment that gives the reason.
- No ADR. `docs/standards.md` records the rules.

## Commander's Intent

- **Purpose:** the HabitCrafts standards describe the code that exists today, borrow DHH's best ideas, and the hand-written code meets them, enforced where a machine can enforce it.
- **Method:** amend `docs/standards.md` in place and add S12 and S13. Extend the strict lint fence to Quiet Room. Fix the code until the fence passes at `error`. Add one error helper and one lesson loader so each concern has one obvious way.
- **Mechanism latitude:** the internal shape of `reportCaught` and `LessonCatalog` (class or top-level functions, caching approach), the typed class names, the test fixture shape, and the exact wording of S12 and S13 are implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** one authorship register, `docs/architecture/adopted-files.md` (PIN-11) · S1..S11 keep their IDs · no new rule in the root `analysis_options.yaml` · a rule reaches `error` only at zero violations · no Firestore schema, rules or Functions change · Quiet Room stays in `lib/components/pages/` (PIN-10) · scope includes the code moves, not only prose (PIN-1) · bare plan IDs get fixed only in touched code (PIN-5).
- **End state:**
  1. The whole tree analyzes with zero `error` findings (PIN-3, PIN-8) · check: `/c/src/flutter/bin/flutter analyze --no-fatal-infos --no-fatal-warnings; echo ANALYZE_EXIT=$?` prints `ANALYZE_EXIT=0`.
  2. A planted `unawaited_futures` violation in every fenced folder fails analysis (PIN-3, PIN-14) · check: `bash tool/fence_positive_control.sh` prints `FENCE_CONTROL_OK` (it prints `FENCE_CONTROL_FAILED <folder>` for any folder whose probe analyzes clean, and leaves no probe file behind).
  3. Every `quiet_room_*` folder and `lib/quiet_room/` include the seam file (PIN-3, PIN-12) · check: `for d in lib/components/pages/quiet_room_* lib/quiet_room; do grep -q 'custom_code/analysis_options.yaml' "$d/analysis_options.yaml" 2>/dev/null && echo "FENCED $d" || echo "UNFENCED $d"; done` prints eight `FENCED` lines and no `UNFENCED`.
  4. Both delete actions await their commit, a failed commit reaches the caller, and a list of more than 500 documents is deleted in batches of at most 500 (PIN-4, PIN-16) · gate: `/c/src/flutter/bin/flutter test` (T3's test file).
  5. `reportCaught` and `LessonCatalog` are tested, and the catalog test loads the real `assets/lessons/` files (PIN-8, PIN-9, PIN-10) · gate: `/c/src/flutter/bin/flutter test`.
  6. No `FlutterError.reportError(` call remains in hand-written code, in or outside a catch (PIN-8) · check: `mkdir -p lib/quiet_room; echo "REPORTERROR_COUNT=$(grep -rnE 'FlutterError\.reportError\(' lib/components/pages/quiet_room_* lib/custom_code lib/quiet_room | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*)' | wc -l)"` prints `REPORTERROR_COUNT=0` (comment lines are excluded, so a doc comment that names the API does not count).
  7. (PIN-8) Every `catch` and bare `on Type` clause in a hand-written folder calls `reportCaught`, rethrows or throws, or carries a `// quiet:` comment · HARD at audit_sha: the judge seat reads each block that `grep -rnE 'catch *\(|\bon [A-Z][A-Za-z]* *\{' lib/components/pages/quiet_room_* lib/custom_code lib/quiet_room` lists (an `extension on Type {` hit is not a catch and is skipped). Judged on purpose (PIN-15): whether a block reports or swallows depends on code structure a text scan cannot read, and an exact analyzer rule is out of scope.
  8. `docs/standards.md` carries S12, S13, an S9 exemption list naming `leitner.dart`, an S4 rule naming `reportCaught`, and no "3%" premise (PIN-6, PIN-7) · check: `f=docs/standards.md; grep -q '^## S12\.' $f && grep -q '^## S13\.' $f && grep -q 'leitner.dart' $f && grep -q 'reportCaught' $f && ! grep -q '3%' $f && echo STANDARDS_OK || echo STANDARDS_MISSING` prints `STANDARDS_OK`.
  9. The one register lists the hand-written folders, and the review skill no longer calls Quiet Room generated (PIN-10, PIN-11) · check: `r=docs/architecture/adopted-files.md; f=.claude/skills/cto-review/SKILL.md; grep -q '^## Hand-written folders' $r && grep -q 'quiet_room_' $r && ! test -e docs/architecture/hand-written.md && ! grep -n 'machine-generated' $f | grep -q 'lib/components/' && echo REGISTER_OK || echo REGISTER_MISSING` prints `REGISTER_OK`.
  10. `jp_lessons.json` is loaded in exactly one file (PIN-9) · check: `echo "LESSON_LOADERS=$(grep -rlE 'loadString\(.assets/lessons/jp_lessons\.json' lib | wc -l)"` prints `LESSON_LOADERS=1` (it counts real `loadString` calls, so a comment that names the path does not count. `LessonCatalog` passes the path literal straight to `loadString`).
  11. The warning counts recorded in the seam lint file match the analyzer, and CI fails when they drift (PIN-13) · check: `bash tool/check_lint_counts.sh` prints `LINT_COUNTS_OK`, and a copy of the seam file with one count changed makes it print `LINT_COUNTS_DRIFT` and exit 1.

## Build order (for /war)

Phase 1 (helpers, delete fix, seam cleanup, docs) → Phase 2 (Quiet Room and seam catch sites, catalog adoption) → Phase 3 (fence files, promotion, positive control, then the count drift check).

## Phase 1 — Foundations

### Task 1: The reportCaught helper
- Files: `lib/quiet_room/report_caught.dart`, `test/report_caught_test.dart`
- Plan slice: add `reportCaught(Object error, StackTrace stack, {required String reason})`. On a phone it calls `FirebaseCrashlytics.instance.recordError(..., fatal: false, reason: ...)`. On the web (`kIsWeb`) it prints through `debugPrint` with the reason. Make the Crashlytics call injectable so the test runs without Firebase (PIN-8, PIN-10). The file names its source plan once (PIN-5).
- Done when: `/c/src/flutter/bin/flutter test test/report_caught_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: The LessonCatalog loader
- Files: `lib/quiet_room/lesson_catalog.dart`, `test/lesson_catalog_test.dart`
- Plan slice: survey what `quiet_room_lesson_widget.dart`, `quiet_room_library_widget.dart`, `item_catalog.dart` and `quiet_room_practice_widget.dart` read from `jp_lessons.json`, and what `jp_study_kit.dart` reads from `jp_grammar.json`. Add typed classes for those fields and one loader that parses each file once and caches it, in the new `lib/quiet_room/` folder (PIN-9, PIN-10). The test loads the real asset files through the test binding and asserts lesson and grammar counts above zero and the fields each parser uses (A4). Do not wire the widgets yet: Task 7 does that.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_catalog_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 3: Await the two delete actions
- Files: `lib/custom_code/actions/delete_group_member_list_action.dart`, `lib/custom_code/actions/delete_search_member_list_action.dart`, `test/delete_member_list_actions_test.dart`, `pubspec.yaml`, `pubspec.lock`
- Plan slice: `await` the `commit()`, and let its error reach the caller (S4). Add an optional named `FirebaseFirestore? db` parameter that defaults to `FirebaseFirestore.instance` (A3). Split the deletes into batches of at most 500 writes and await each commit in turn (PIN-16). Drop the needless `!`. Leave every import above the `// DO NOT REMOVE OR MODIFY THE CODE ABOVE!` marker as it is. Add `fake_cloud_firestore` and `mock_exceptions` as dev dependencies. Test: the listed documents are gone after the call, a null list is a no-op, a list of 1,001 documents is fully deleted in three commits, and a failing commit throws to the caller, made to fail through `mock_exceptions` (PIN-4, PIN-16, A2).
- Done when: `/c/src/flutter/bin/flutter test test/delete_member_list_actions_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Clear the remaining seam warnings that block promotion
- Files: `lib/custom_code/actions/lock_portrait_model.dart`, `lib/custom_code/actions/open_notification_settings.dart`, `lib/custom_code/actions/filter_groups_that_have_today_checkin.dart`, `lib/custom_code/widgets/progress_calendar_widget.dart`
- Plan slice: fix the two `unawaited_futures` (await, or `unawaited(...)` with a comment if fire-and-forget is the intent) and the `avoid_dynamic_calls` sites by typing the target, so the seam can reach `error` (PIN-3). Behavior does not change.
- Done when: `n=$(/c/src/flutter/bin/flutter analyze lib/custom_code 2>&1 | grep -cE 'unawaited_futures|avoid_dynamic_calls'); echo SEAM_BLOCKERS_LEFT=$n; [ "$n" -le 2 ]` exits 0 (the two left may belong to Task 3 until it merges)
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 5: Standards, register, review skill and CI comments
- Files: `docs/standards.md`, `docs/architecture/adopted-files.md`, `.claude/skills/cto-review/SKILL.md`, `.github/workflows/ci.yml`
- Plan slice: in `docs/standards.md`, replace the 3% premise with the measured split, stated with its date, its base and the exact command that measures it (S8). Amend S1 with the per-folder fence (PIN-3). Amend S4 to name `reportCaught` and the `// quiet:` comment (PIN-8; `reportCaught` is defined-but-not-yet-emitted, produced in Task 1). Add an exemption list to S9 with `leitner.dart` and the D13 reason (PIN-6). Correct S10's claim that `test/` does not exist. Add S12 and S13 (PIN-5, PIN-7). Add a `## Hand-written folders` section to `docs/architecture/adopted-files.md` listing `lib/custom_code/`, every `lib/components/pages/quiet_room_*` folder, `lib/quiet_room/` and `lib/flutter_flow/quiet_room.dart`, and reword its "What does not belong here" list so it no longer contradicts that section. Name `lib/flutter_flow/quiet_room.dart` as the one hand-written file the lint fence does not cover, because a folder file in `lib/flutter_flow/` would also lint generated code (PIN-12). Create no second register (PIN-10, PIN-11). Change the review skill to read that one file instead of treating `lib/components/` as generated, and to check S4, S12 and S13. Update the stale comments in `ci.yml`: they point to `lib/custom_code/analysis_options.yaml` for counts and repeat none (PIN-13). No YAML logic change.
- Done when: None — documentation only; End states 8 and 9 check it at phase end.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 6: Leitner header
- Files: `lib/components/pages/quiet_room_mastery/leitner.dart`
- Plan slice: amend the existing D13 header in place. Name its source plan, `docs/plans/2026-11-02-jp-mastery-queue.md`, and state that no app code calls the file today. Keep the existing switch condition (PIN-5, PIN-6). Code does not change.
- Done when: None — comment only; End state 8 checks the S9 entry that points here.
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — Move the code to the rules

### Task 7: Catalog adoption in the four lesson parsers and the drills widget
- Files: `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/components/pages/quiet_room_mastery/item_catalog.dart`, `lib/components/pages/quiet_room_practice/quiet_room_practice_widget.dart`, `lib/components/pages/quiet_room_grammar/jp_study_kit.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart`
- Plan slice: replace each direct `rootBundle.loadString` of a lesson file with `LessonCatalog` (PIN-9). Fix the 3 `avoid_dynamic_calls` in the drills widget through the typed classes, the `unawaited_futures` in the lesson widget, and the curly-brace info in the library widget (PIN-3). Convert every `catch` and every `FlutterError.reportError(` call in these six files to `reportCaught`, a rethrow, or a `// quiet:` comment (PIN-8). Reword any comment that still names `FlutterError.reportError` as the way to report. Fix bare plan IDs in the lines you touch (PIN-5).
- Done when: `/c/src/flutter/bin/flutter test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 8: Catch sites in quiet_room_practice
- Files: `lib/components/pages/quiet_room_practice/speech_service.dart`, `lib/components/pages/quiet_room_practice/pronunciation_service.dart`, `lib/components/pages/quiet_room_practice/speech_support_web.dart`, `lib/components/pages/quiet_room_practice/mic_level_web.dart`
- Plan slice: convert every `catch` and every `FlutterError.reportError(` call to `reportCaught`, a rethrow, or a `// quiet:` comment with the reason (PIN-8). `quiet_room_practice_widget.dart` belongs to Task 7. Fix bare plan IDs in touched lines (PIN-5).
- Done when: `/c/src/flutter/bin/flutter test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 9: Catch sites in quiet_room_grammar
- Files: `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`
- Plan slice: same conversion as Task 8: every `catch` and every `FlutterError.reportError(` call, in or outside a catch (PIN-8, PIN-5).
- Done when: `/c/src/flutter/bin/flutter test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 10: Catch sites in quiet_room_mastery
- Files: `lib/components/pages/quiet_room_mastery/discuss_list_widget.dart`, `lib/components/pages/quiet_room_mastery/study_export.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/components/pages/quiet_room_mastery/speak_lesson_events.dart`, `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart`, `lib/components/pages/quiet_room_mastery/probe_widgets.dart`, `lib/components/pages/quiet_room_mastery/mastery_debug_widget.dart`, `lib/components/pages/quiet_room_mastery/lessons_path_widget.dart`, `lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`, `lib/components/pages/quiet_room_mastery/jp_store_web.dart`, `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/components/pages/quiet_room_mastery/welcome_back_widget.dart`, `lib/components/pages/quiet_room_mastery/topics_widget.dart`, `lib/components/pages/quiet_room_mastery/topic_page_widget.dart`, `lib/components/pages/quiet_room_mastery/review_page.dart`, `lib/components/pages/quiet_room_mastery/lesson_page_widget.dart`, `lib/components/pages/quiet_room_mastery/jp_web_storage_idb.dart`, `lib/components/pages/quiet_room_mastery/drill_recorder.dart`, `lib/components/pages/quiet_room_mastery/plan_builder.dart`, `lib/components/pages/quiet_room_mastery/relaunch.dart`
- Plan slice: same conversion as Task 9, including the bare `on Object { }` clauses in `plan_builder.dart` and `relaunch.dart`, which swallow errors today. Reword file-header and doc comments that name `FlutterError.reportError` as the way to report (PIN-8). Also fix the `unawaited_futures` in `seed_confirm_widget.dart` (PIN-3). Grep-as-floor: after the edit, re-run `grep -rnE 'catch *\(|\bon [A-Z][A-Za-z]* *\{' lib/components/pages/quiet_room_mastery` and handle any site this list missed.
- Done when: `/c/src/flutter/bin/flutter test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 11: Catch sites in the seam batch deletes
- Files: `lib/custom_code/actions/batch_delete_habits.dart`, `lib/custom_code/actions/batch_delete_group_member_states.dart`
- Plan slice: replace the `print` in each `catch` with `reportCaught` and decide per site whether the caller needs the error (S4: a delete that fails does not report success). These are deletion paths, so prefer rethrow after reporting unless the caller already handles a null result (PIN-8).
- Done when: `/c/src/flutter/bin/flutter test`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 14: Error message when a group delete fails
- Files: `lib/custom_code/actions/delete_group_cascade.dart`, `lib/custom_code/actions/index.dart`, `lib/components/group_components/group_manage_list_item/group_manage_list_item_widget.dart`, `test/delete_group_cascade_test.dart`, `docs/architecture/adopted-files.md`
- Plan slice: Phase 1 Task 3 made the two delete actions throw on a failed commit, and the REMOVE GROUP button in `group_manage_list_item_widget.dart` awaits them with no `try/catch`, so a failed delete stops with no message (operator ruling B at the Phase 1 checkpoint). Move the button's delete sequence (query member states, `deleteGroupMemberListAction`, delete the group document, query search records, `deleteSearchMemberListAction`) into a new action `deleteGroupCascade(DocumentReference groupRef, {FirebaseFirestore? db})` in the seam, in the same order, that lets every error reach the caller (S4). Export it from `index.dart`. In the button handler, call it inside `try`, show the existing "Group Deleted" snack bar only on success, and on any error call `reportCaught` and show a snack bar that says "Could not delete the group. Please try again." (PIN-8). Editing the widget adopts it: add it to `docs/architecture/adopted-files.md` with the reason (S3). Test with `fake_cloud_firestore` and `mock_exceptions`: success removes the member states, the group and the search records; a failing member-state commit throws and leaves the group document in place.
- Done when: `/c/src/flutter/bin/flutter test test/delete_group_cascade_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 15: Error message when an account delete fails
- Files: `lib/custom_code/actions/delete_account_data.dart`, `lib/custom_code/actions/index.dart`, `lib/components/pages/profile_page/profile_page_widget.dart`, `test/delete_account_data_test.dart`, `docs/architecture/adopted-files.md`
- Plan slice: Task 11 made `batchDeleteHabits` and `batchDeleteGroupMemberStates` rethrow, and the Delete Account button in `profile_page_widget.dart` awaits them with no `try`, so a failed delete stops with no message (operator ruling 1A at the Phase 2 checkpoint, same shape as Task 14). Move the button's Firestore steps (query the user's habits, `batchDeleteHabits`, query the user's member states, `batchDeleteGroupMemberStates`, delete the user document) into a new action `deleteAccountData(DocumentReference userRef, {FirebaseFirestore? db})` in the seam, in the same order, that lets every error reach the caller (S4). Export it from `index.dart`. In the button handler, call it inside `try`. On success, keep the auth delete, `JpSyncHost.instance.forget()` and the navigation as they are. On any error, call `reportCaught`, show a snack bar that says "Could not delete your account. Please try again.", and stop before the auth delete (PIN-8). Making the steps atomic is out of scope. Editing the widget adopts it: add it to `docs/architecture/adopted-files.md` with the reason (S3). Test with `fake_cloud_firestore` and `mock_exceptions`: success removes the habits, the member states and the user document; a failing member-state commit throws and leaves the user document in place.
- Done when: `/c/src/flutter/bin/flutter test test/delete_account_data_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — Close the fence

### Task 12: Fence files and promotion
- Files: `lib/components/pages/quiet_room_auth/analysis_options.yaml`, `lib/components/pages/quiet_room_grammar/analysis_options.yaml`, `lib/components/pages/quiet_room_lesson/analysis_options.yaml`, `lib/components/pages/quiet_room_library/analysis_options.yaml`, `lib/components/pages/quiet_room_mastery/analysis_options.yaml`, `lib/components/pages/quiet_room_practice/analysis_options.yaml`, `lib/components/pages/quiet_room_today/analysis_options.yaml`, `lib/quiet_room/analysis_options.yaml`, `lib/custom_code/analysis_options.yaml`, `tool/fence_positive_control.sh`
- Plan slice: add one `analysis_options.yaml` per Quiet Room folder whose only content is `include: ../../../custom_code/analysis_options.yaml` (PIN-3). Add `lib/quiet_room/analysis_options.yaml` whose only content is `include: ../custom_code/analysis_options.yaml` (PIN-12). In the seam file, move `unawaited_futures` and `avoid_dynamic_calls` to `error`, and re-measure and record every remaining ratchet count at this base. Re-check every `quiet_room_*` folder at the rebased base: a folder added since `aaf02b6` gets its own file. Record each remaining warning count in the seam file as a trailing `# count: <n>` comment on its rule line, which Task 13 checks. Add `tool/fence_positive_control.sh`: for each fenced folder it writes a probe file holding an `async` function with an unawaited `Future.value(1);`, runs the analyzer on that folder, expects an `error` line for `unawaited_futures`, and deletes the probe in a `trap` so a failure still cleans up (PIN-14). Record its output in the commit body.
- Done when: `/c/src/flutter/bin/flutter analyze --no-fatal-infos --no-fatal-warnings && bash tool/fence_positive_control.sh` exits 0 and prints `FENCE_CONTROL_OK`
- requiresTest: false
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 13: The lint count drift check
- Files: `tool/check_lint_counts.sh`, `.github/workflows/ci.yml`
- Plan slice: add `tool/check_lint_counts.sh`. It reads every `# count: <n>` comment Task 12 records in `lib/custom_code/analysis_options.yaml`, runs `/c/src/flutter/bin/flutter analyze` (or `flutter` on CI) over `lib/custom_code`, every `lib/components/pages/quiet_room_*` folder and `lib/quiet_room`, counts warnings per rule, and prints `LINT_COUNTS_OK` when every count matches. On any difference it prints `LINT_COUNTS_DRIFT <rule> recorded=<n> actual=<m>` and exits 1. It takes the seam file path as an optional argument so a test can point it at a changed copy. Add a step to the `analyze-and-test` job in `ci.yml` that runs it after the analyzer step (PIN-13). This task adds a CI step, which Task 5's comment-only change does not.
- Done when: `bash tool/check_lint_counts.sh` prints `LINT_COUNTS_OK`
- requiresTest: false
- requiresPackaging: false
- deps: [Task 12]
- target repo: superproject

## Deferred validations (backstops)

- A handled error from a Quiet Room screen appears in Crashlytics as non-fatal, not as a crash · why deferred: needs a phone release build and live Crashlytics · runner: Mark, after the next Android release, in the Firebase console.
- A handled error on habitcraftapp.com prints the reason to the browser console · why deferred: needs the web deploy of this change · runner: Mark, after the deploy-web run for the merge.

## Notes / conscious deviations

- Task 4's `Done when` tolerates the two Task 3 warnings because the two tasks run in parallel on the same frozen base.
- Every `Done when` exits nonzero on failure, because the merge floor judges the exit status, not the printed token.
- Phase 2 waits for Phase 1 to land because Tasks 7 to 11 call `reportCaught` and `LessonCatalog`.
- Task 14 was added at the Phase 1 checkpoint by operator ruling B on the two parked asks from Task 3: the group delete button now surfaces a failed delete instead of stopping silently.
- Task 15 was added at the Phase 2 checkpoint by operator ruling 1A on the t11 parked ask: the Delete Account button now surfaces a failed delete. Ruling 2A counts the 12 remaining `FlutterError.reportError(` calls in `quiet_room_mastery` as Task 10's work.
- Phase 3 waits for Phase 2 because promotion is legal only at zero violations.
- Task 13 depends on Task 12 in the same phase because it checks the counts Task 12 records (a guard rides a `deps` edge onto the task that authors its fact).
- The `standards.md` line split is not under the drift check (PIN-13): it changes with every commit, so it stays a dated snapshot with its command (S8).

## Open decisions

None.
