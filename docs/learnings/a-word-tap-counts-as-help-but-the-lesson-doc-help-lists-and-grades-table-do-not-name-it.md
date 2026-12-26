---
name: a-word-tap-counts-as-help-but-the-lesson-doc-help-lists-and-grades-table-do-not-name-it
description: "Task 15 made a word tap write hinted, and the OPM Grading box now names it while item 6 and the Answering box still list only a grammar hint."
metadata:
  type: project
  keywords: [word tap, hinted, japanese-lessons.md, grades table, afterWordGloss, help sources, no tick, phaseClose, stale doc, tap a word, opm-lesson-extraction, test_opm_sync, drawio, gen.js]
  provenance: code-verified
  slug: a-word-tap-counts-as-help-but-the-lesson-doc-help-lists-and-grades-table-do-not-name-it
  phase: 2
  tags: [docs, word-gloss, grading, design-update]
  created: 2026-12-09
---

A word tap on a Review card is a source of help. The host passes the draft through `afterWordGloss` in `lib/components/pages/quiet_room_mastery/session_widget.dart`. A clear answer after a tap is written hinted at hint level 1, in every format. A hinted right answer earns no tick, and a wrong after a tap is no miss.

Rule: when a task adds a new source of help, grep the lesson doc and the OPM spec for every list of help sources and every grades table row. Name the new source in each. A learner who reads the doc will not expect a tap to cost the tick.
Pattern: a doc-scan test written in a late fix pins the doc only. A mirror file with its own sync test needs its own row in the slice.

Fixed and landed (design-update phases 2 and 3):
- `docs/japanese-lessons.md` names the word tap in its word-tap paragraph ("A word tap is a hint and costs the tick"), in the hinted row of the grades table and in the Azure correct row. `test/word_gloss_test.dart` scans that doc.
- The OPM spec item 10 in `docs/opm-lesson-extraction.md` reads "A grammar hint, a word tap or a ...", and the Grading box in `docs/opm-lesson-extraction.gen.js` reads "grammar hint, word tap or lesson review: hinted". `test_opm_grading_names_the_word_tap_as_a_hinted_source` in `pipeline/jp/tests/test_opm_sync.py` pins it.

Still narrower than the code, left on purpose: OPM spec item 6 says only "A grammar hint makes a right answer hinted", and the Answering box in `gen.js` says "Show grammar hint: hinted". Neither is false. Whether a word tap belongs under Answering is an OPM modeling choice.

How to apply: `pipeline/jp/tests/test_opm_sync.py` binds the spec, `gen.js` and the drawio. Edit all three, run `node docs/opm-lesson-extraction.gen.js` to regenerate the drawio, and add no bare PIN or D label. Check each path in a new comment with a file listing; the attempt model is `lib/components/pages/quiet_room_mastery/attempt.dart`, not `lib/japanese/attempt.dart`.

Related: [[a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]].

Verify still present before acting: Grep `word tap` in `docs/opm-lesson-extraction.gen.js` and `docs/opm-lesson-extraction.md`, and `A word tap is a hint` in `docs/japanese-lessons.md`.
