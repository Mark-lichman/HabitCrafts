---
name: a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run
description: A new pipeline test file that read an optional input file went red on Mark's real folder until its made-up pins were marked
metadata:
  type: project
  keywords: [REAL_INPUTS, JP_COURSE_INPUT_DIR, made_up mark, class_notes.json, optional input file, real folder, backstop 6, RUN_ON_ANY_INPUTS, FileNotFoundError, child pytest run]
  provenance: code-verified
  slug: a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run
  phase: 4
  tags: [test-gate, real-course, pipeline, operator-step]
  created: 2026-12-09
---

The runbook tells Mark to run the whole `pytest pipeline/jp/tests` suite with `JP_COURSE_INPUT_DIR` set to his real folder. In that mode `conftest.py` does not swap in the made-up inputs.
Task 16 added `pipeline/jp/tests/test_class_notes.py`. It read `INPUT_DIR / "class_notes.json"` with no existence check. That file is optional, and Mark's folder had none.
Three audit seats found the same Major in round 1. About 20 tests raised FileNotFoundError on the real folder. With Mark's own file they would still fail, because they pin made-up values such as `reviewed is False` and a point in Lesson 2.
`pipeline/jp/tests/course_mode.py` states the rule: a test that pins one set's values reads `REAL_INPUTS` to pick it.

Fix that landed:
- A `made_up` mark (`pytest.mark.skipif(REAL_INPUTS, ...)`) on every test that reads the made-up notes.
- A `RUN_ON_ANY_INPUTS` name set for the tests that hold on any folder, such as the missing-file test and the doc tests.
- A child pytest run that points `JP_COURSE_INPUT_DIR` at a real-shaped folder and asserts the passed names equal `RUN_ON_ANY_INPUTS`. A lost mark then fails the child run.

Rules:
- A test file that reads a file the real folder may lack needs the `REAL_INPUTS` split from the start.
- The made-up gate cannot see this defect, because the made-up run takes the fixture. Only a child run on a real-shaped folder can.
- An unmarked test that compares against made-up content is a trap on a real folder. Check each assertion, not only the file read.

Related: [[a-real-course-gate-skips-silently-unless-the-operator-runner-command-names-every-gated-file]], [[a-fixture-keyed-with-dict-get-and-an-indexed-default-raises-keyerror-on-an-image-less-class-word]].

Grounding: re-read on main (2026-12-26). `made_up` and `RUN_ON_ANY_INPUTS` are defined near the top of `pipeline/jp/tests/test_class_notes.py`, and `REAL_INPUTS` comes from `pipeline/jp/tests/course_mode.py`. Verify still present before acting: Grep `RUN_ON_ANY_INPUTS` under `pipeline/jp/tests/`.
