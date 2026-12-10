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

Two checks cover Mari's drafts but not class points the same way. Both come from one fact: a class point publishes through `check_draft` alone.

1. Item count. `check_draft` in `pipeline/jp/publish.py` needs at least 2 practice items, and the plan slice pins 2. The real-folder test `test_every_lesson_is_drafted_with_four_items` in `pipeline/jp/tests/test_pipeline.py` has no mark and asserts 4 or more for every published point, class points included. A class point with 2 or 3 items publishes, then turns the backstop 6 run red. The made-up class point holds 4 items, so CI stays green. The audit left this as a note. When Mark drafts class points at backstop 2, write 4 or more practice items each. The runbook step 3 and the `class_notes.json` row of `docs/japanese-lessons.md` do not say this.

2. Kanji list. The R1 rule says every twin kanji sits in `kanji_n5_n4.json`. Only `pipeline/jp/tests/test_kanji_list.py` holds it, and its `_twins()` reads `INPUT_DIR/drafts/L*.json` only. Class points never reach it. The made-up fixture `class_notes.json` already uses 洗 twins, and 洗 is not in the list. Nothing fails. The auditor raised an operator question: extend `_twins()` to class points, or document that class twins may use any kanji. No ruling is recorded at the landed tip. This is open, and it is a hypothesis about intent, not a defect.

Related: [[a-test-file-over-an-optional-course-input-must-skip-its-made-up-pins-on-a-real-folder-and-pin-the-split-with-a-child-run]], [[kanji-sign-example-twin-checks-printed-text]].

Grounding: read at the `_refinery` worktree whose HEAD equals the landed tip deff04e (rung 2). The 2-item check, the unmarked 4-item test and the drafts-only `_twins()` were all present there. Verify still present before acting: Grep `needs at least 2 practice items` in `pipeline/jp/publish.py` and `_twins` in `pipeline/jp/tests/test_kanji_list.py`.
