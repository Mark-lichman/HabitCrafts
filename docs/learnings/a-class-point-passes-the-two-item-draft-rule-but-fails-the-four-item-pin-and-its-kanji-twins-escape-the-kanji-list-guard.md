---
name: a-class-point-passes-the-two-item-draft-rule-but-fails-the-four-item-pin-and-its-kanji-twins-escape-the-kanji-list-guard
description: Class points publish under looser rules than Mari's drafts get tested by, so Mark's real class notes can go red late
metadata:
  type: project
  keywords: [class_notes.json, class point, check_draft, practice items, four items, test_every_lesson_is_drafted_with_four_items, kanji_n5_n4.json, test_kanji_list, twins, R1, backstop 2]
  provenance: code-verified
  slug: a-class-point-passes-the-two-item-draft-rule-but-fails-the-four-item-pin-and-its-kanji-twins-escape-the-kanji-list-guard
  phase: 4
  tags: [plan-mismatch, operator-step, content, open-question]
  created: 2026-12-09
---

One check covers Mari's drafts but not class points the same way, because a class point publishes through `check_draft` alone. A second gap, the kanji list, is now closed.

1. Item count (still open). `check_draft` in `pipeline/jp/publish.py` needs at least 2 practice items, and the plan slice pins 2. The real-folder test `test_every_lesson_is_drafted_with_four_items` in `pipeline/jp/tests/test_pipeline.py` has no mark and asserts 4 or more for every published point, class points included. A class point with 2 or 3 items publishes, then turns the backstop 6 run red. The made-up class point holds 4 items, so CI stays green. The audit left this as a note. When Mark drafts class points at backstop 2, write 4 or more practice items each. Neither step 3 of `docs/runbooks/course-material-upload.md` nor the `class_notes.json` row of the inputs table in `docs/japanese-lessons.md` says this; that row says only that a class point "passes the same draft rules as Mari's points". That row is where the 4-item minimum belongs.

2. Kanji list (resolved). The R1 rule says every twin kanji sits in `kanji_n5_n4.json`. Ruling R1 of 2026-12-09 holds class points to the same list: `_twins()` in `pipeline/jp/tests/test_kanji_list.py` now reads `class_notes.json` through `_points()`, and `test_class_point_twins_are_checked` pins it.

Related: [[a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run]], [[kanji-sign-example-twin-checks-printed-text]].

Grounding: first read at the phase 4 landed tip, re-checked on main 2026-12-23. Verify still present before acting: Grep `needs at least 2 practice items` in `pipeline/jp/publish.py` and `test_every_lesson_is_drafted_with_four_items` in `pipeline/jp/tests/test_pipeline.py`.
