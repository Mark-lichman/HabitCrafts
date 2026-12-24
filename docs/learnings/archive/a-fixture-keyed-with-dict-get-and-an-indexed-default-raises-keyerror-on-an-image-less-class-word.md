---
name: a-fixture-keyed-with-dict-get-and-an-indexed-default-raises-keyerror-on-an-image-less-class-word
description: A real-folder fixture keyed by get with an indexed default raised KeyError once the word file held class words
metadata:
  type: project
  keywords: [KeyError, dict.get default, eager default, class word, no image, jp_lessons.json, words fixture, _by_id, test_vocab_clean, sibling reader sweep, backstop 6]
  provenance: code-verified
  slug: a-fixture-keyed-with-dict-get-and-an-indexed-default-raises-keyerror-on-an-image-less-class-word
  phase: 4
  tags: [python-gotcha, cascading-impact, test-gate, real-course]
  created: 2026-12-09
---

`pipeline/jp/tests/test_vocab_clean.py` built its `words` fixture as a dict keyed `w.get("id", w["image"])`. Python evaluates `w["image"]` before `get` runs, so a word with no `image` key raised KeyError even when it had an `id`.
Task 16 made such words. A class word has id `class_L<n>_<k>` and no picture. `publish.main` writes class words into the word file on every publish, and that file is the one this fixture reads.
The fixture runs only on a real folder, so the made-up gate stayed green. After Mark publishes class notes, about 15 tests would have errored in the backstop 6 run.
The round 1 fix pass cleared this file because it "reads no class notes file". That was the wrong criterion. The link that matters is the word file the task now fills with new-shaped rows.
Round 2 found it. Fix: a `_by_id` helper that reads `image` only for a word with no `id`, plus a made-up test that keys a list holding one class word and one sheet word.

Rules:
- When a task writes a new row shape into a shared data file, list every reader of that file, not only readers of the task's input file.
- Never put an indexed lookup in the default of `dict.get`. Use `d["id"] if "id" in d else d["image"]`.
- A reader fixture that only a real folder runs needs a made-up test on the same key code, or no gate sees it.

Related: [[a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run]], [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Grounding: read at the `_refinery` worktree whose HEAD equals the landed tip deff04e (rung 2). `_by_id` is at `pipeline/jp/tests/test_vocab_clean.py` and the KeyError form is gone. This is a resolved-pattern lesson, not a live instance. Verify still present before acting: Grep `def _by_id` in that file.

> archived 2026-12-23: resolved — moved to archive
