---
name: a-real-course-gate-skips-silently-unless-the-operator-runner-command-names-every-gated-file
description: Backstop 6 names two runner commands but Task 27 gated a third test file on the real course
metadata:
  type: project
  keywords: [backstop 6, JP_COURSE_DIR, skipWithoutRealCourse, real course gate, core_skills_test, speech_service_test, kListeningLevels, skipped test, local-only check, runner command]
  provenance: code-verified
  slug: a-real-course-gate-skips-silently-unless-the-operator-runner-command-names-every-gated-file
  phase: 6
  tags: [plan-mismatch, test-gate, operator-step, backstop]
  created: 2026-12-05
---

Backstop 6 moves real-course checks out of CI, because after Task 20 the repo holds no real course. Mark runs them locally with `JP_COURSE_DIR` set. The plan's runner command names `test/speech_service_test.dart` and `pytest pipeline/jp/tests` only.
Task 27 also gated `the top Listening step is reachable with the real course` in `test/core_skills_test.dart` (operator ruling of 2026-12-04). That check proves `kListeningLevels` fits the real course. The made-up course holds 145 items, and the top step needs 650, so it cannot run on the fixture.
A person who runs only the listed command never reaches the gated Listening check, and it stays skipped for good. The skip count in the gate moved from about 8 to about 18 with no failure.

Rules:
- Every file that carries `skipWithoutRealCourse` must appear in the operator's runner command. Grep the symbol and compare to the plan text.
- A gate that skips on a missing env var is a silent loss of coverage. Name each gated file, or run the full suite with the variable set.
- Gate only the assertions that name real content. A task that gated a whole group also dropped CI coverage of `wordKanjiForms` on literal maps and of the own-kana sweep. Keep those on the made-up course.

Related: [[an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture]], [[a-plan-that-deletes-the-shipped-course-must-give-one-task-the-test-and-pipeline-repoint-with-a-sized-fixture]].

Grounding: read at the `_refinery` worktree whose branch ref equals the landed tip 4ba73de (rung 2). At that tip `skipWithoutRealCourse` occurs in `test/core_skills_test.dart` and `test/speech_service_test.dart`, and the plan's backstop 6 line names only the speech test. Verify still present before acting: Grep `skipWithoutRealCourse` under `test/`. Whether the whole-group gating was narrowed in a later fix commit was not re-checked, so treat that bullet as a pattern.
