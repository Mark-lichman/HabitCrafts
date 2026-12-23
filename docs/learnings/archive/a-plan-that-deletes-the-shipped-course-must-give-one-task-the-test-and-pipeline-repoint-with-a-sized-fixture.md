---
name: a-plan-that-deletes-the-shipped-course-must-give-one-task-the-test-and-pipeline-repoint-with-a-sized-fixture
description: Task 19 escalated because no task owned moving 38 tests and the pipeline evals off the shipped course
metadata:
  type: project
  keywords: [assets/lessons, kTestCourseDir, test/course_fixture.dart, made-up course, JP_COURSE_DIR, conftest, plan defect, Task 20 deletes, D4 paths, fixture size, pipeline inputs seam, hand-off gap]
  provenance: agent-unverified
  slug: a-plan-that-deletes-the-shipped-course-must-give-one-task-the-test-and-pipeline-repoint-with-a-sized-fixture
  phase: 5
  tags: [plan-defect, tests, pipeline, escalation, course-material]
  created: 2026-12-05
---

Phase 5 held on an escalation, defect class plan. The plan moves course material to the account (Task 19) and deletes the repo copies (Task 20).
Task 19's Files line names "the 30 tests that read `assets/lessons/*`" and `pipeline/jp/tests/*`. Task 20's Files line names only `pubspec.yaml` and the deleted D4 paths.
The worker moved the code and deferred the tests to Task 20. Task 20 cannot touch them under its Files line, so its delete turns the gate red and blocks End states 12 and 22.
Three audit seats raised this as Major. The Task 19 fix round measured it and could not close it.

Measured at the escalation (worker report, unverified by this servitor):
- 38 Dart files under `test/` read `assets/lessons` directly, 31,701 lines. Every widget test also reads it through `test/flutter_test_config.dart` and the pubspec assets.
- The real course has 219 catalog rows, 25 grammar chapters and 681 words. `test/fixtures/course` has 6 words.
- A probe that pointed six test files at the small fixture failed `item_catalog_test` (12), `daily_lesson_test` (32), `seed_test` (11), `studied_test` (4). `jp_store_test` did not load. First errors were range errors.
- `pipeline/jp/publish.py` and `pipeline/jp/catalog.py` read their inputs from the repo (drafts, clozes, particle files, corrections). Changing only the conftest `JP_COURSE_DIR` default turns the evals red, because they compare a fresh publish of real drafts with the course folder.

Plan decisions still open:
1. Where the pipeline inputs live once Task 20 deletes them. `publish.py` has no input-folder seam, and no task's Files line names one.
2. Which proof replaces the real-sentence check for 頭が痛いんです (End state 10) once End state 12 removes the course. See [[an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture]], which predicted this.
3. What `docs/japanese-lessons.md` states once the sources leave the repo, because `test_catalog_sources.py` compares its counts with the real sources.
4. Split the Flutter move (one fixture rich enough for 38 files, plus content-specific rewrites) and the pipeline move into tasks with their own Files lines, or give both to Task 20.

Resolution (2026-12-05 operator ruling, phase 5 landed): Task 19 landed as built, without moving the tests.
- `test/flutter_test_config.dart` installs `BundleCourseSource` from `test/course_fixture.dart`, whose `kTestCourseDir` is `assets/lessons`. The tests read the real course through the same `CourseSource` seam the app uses.
- `pipeline/jp/tests/conftest.py` sets `JP_COURSE_DIR` to the repo's `assets/lessons` with `setdefault`. `pipeline/jp/common.py` defaults `COURSE_DIR` to `~/habitcrafts-course`, outside the repo, and a test now reloads `common` with the variable unset to pin that default.
- The audits record the repoint as Task 27 (tests, `tool/replay_report.dart`) and Task 28 (pipeline inputs). Task 20 deletes the D4 paths. Treat Task 20 as blocked until Task 27 and 28 land, or its delete turns the gate red as predicted above.
- End state 12 is half met at this phase: the load-and-offline half passes, but `git ls-files` still lists `pipeline/jp/uses.json`, `corrections.json` and `particle_sentences.json`. The gate audit noted it and attached no hold, because Task 20 owns the deletion.
The sized-fixture question (item 4 above) is therefore still open until Task 27. Verify still present before acting: Read `test/course_fixture.dart`.

Rule for plans: when one task deletes data that tests read, the same plan must name an owner for the repoint, size the replacement fixture from a probe, and name a seam for any pipeline that reads the deleted inputs. A "tests use a small made-up course" line is not enough.
Related: [[tests-must-not-pin-state-a-later-task-flips]], [[a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it]].

The Resolution block was read at the `_refinery` worktree of the landed run (HEAD 3bf9852, carried by landed merge 7c84b60). The Task 27 and 28 owners come from audit text, not from the plan file. The counts above are from the earlier escalation, where the landed tip was unrecorded, cwd was exp/extraction-lab at HEAD d7d4e3b, no worktree for this plan reachable (rung 4, pin 97c5a8b, fix at 9f7ea18). Counts come from the worker's blocked report. Verify before acting.

> archived 2026-12-23: resolved — moved to archive
