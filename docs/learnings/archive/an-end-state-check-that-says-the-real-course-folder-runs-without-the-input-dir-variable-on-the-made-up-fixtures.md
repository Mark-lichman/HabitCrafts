---
name: an-end-state-check-that-says-the-real-course-folder-runs-without-the-input-dir-variable-on-the-made-up-fixtures
description: End state 7 names the real course folder, but its pytest command sets no folder variable
metadata:
  type: project
  keywords: [JP_COURSE_INPUT_DIR, JP_COURSE_DIR, real_course, end state 7, unverified attestation, conftest.py, course_mode.py, skipped 32, class points]
  provenance: agent-unverified
  slug: an-end-state-check-that-says-the-real-course-folder-runs-without-the-input-dir-variable-on-the-made-up-fixtures
  phase: 1
  tags: [plan-mismatch, test-gate, operator-step, recurrence]
  created: 2026-12-10
---

The starter-tree plan's End state 7 reads: the course tests pass on Mark's real course folder, class points included in the kanji guard. Its check is `cd pipeline && uv run --no-project --with pytest --with pydantic python -m pytest jp/tests -q`.
That command names no `JP_COURSE_INPUT_DIR`. `pipeline/jp/tests/conftest.py` then points the tests at the made-up fixtures and skips every `real_course` test. The artifact showed 288 passed and 32 skipped, exit 0.
The plan's own real-folder run counted 612 tests, so the counts prove the fixture run. The gate-audit attested the condition as unverified on all four tasks and the phase seat, and raised one ask: should Mark run the suite on his real folder?
The class-point guard case ran on the fixture `class_notes.json`. The Task 4 fixes are covered on fixtures only.

Rules:
- An end state that says "real folder" needs a check literal that sets the folder variables, or an operator backstop row that names them.
- A skip count that matches the number of `real_course` tests is the sign that the run used fixtures.
- Phase 1 landed with this condition unverified. Mark must run it locally. Until then treat the real-folder half as open.

This repeats the pattern in [[a-real-course-gate-skips-silently-unless-the-operator-runner-command-names-every-gated-file]] and [[a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run]]. See also [[a-class-point-passes-the-two-item-draft-rule-but-fails-the-four-item-pin-and-its-kanji-twins-escape-the-kanji-list-guard]].

Grounding: landed-tip reads failed. Rung 1: working directory HEAD was `exp/extraction-lab` at d7d4e3b. Rung 2: the `_refinery20` worktree path was reaped. Source is the stamped end-state artifact verdicts at `auditSha` a72a842 (gate-audit fallback). Verify before acting: Grep `JP_COURSE_INPUT_DIR` in `pipeline/jp/tests/conftest.py`.

> archived 2026-12-23: resolved — moved to archive
