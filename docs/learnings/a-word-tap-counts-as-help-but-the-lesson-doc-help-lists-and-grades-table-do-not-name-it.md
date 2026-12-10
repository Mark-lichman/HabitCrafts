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

Task 15 (design-update phase 2) made each course word of a Review card tappable for its English. The host passes the draft through `afterWordGloss` in `lib/components/pages/quiet_room_mastery/session_widget.dart`. A clear answer after a tap is written hinted at hint level 1, in every format. A hinted right answer earns no tick, and a wrong after a tap is no miss.

The lesson doc did not say so after Task 15, because the doc is outside its Files list. Three audit rounds routed it as `phaseClose` absorb. The first run held, so no sweep ran. Late-fix `p2-latefix-1` fixed `docs/japanese-lessons.md` in the relaunch: a paragraph at lines 160 to 165 (placed after the fill-in paragraph, not at the plan's line 155, which sits inside a sentence), the hinted row of the grades table, and the Azure correct row. It also added a doc-scan group to `test/word_gloss_test.dart` that reads the doc and the `attempt.dart` grades-table header.

Phase 2 left the OPM mirror open (landed tip `ae7431d`): item 10 of `docs/opm-lesson-extraction.md` and the Grading box in `docs/opm-lesson-extraction.gen.js` named only a grammar hint and a lesson review.
- Resolved in design-update phase 3 (seeded task `seed-1`): item 10 (line 259) now reads "A grammar hint, a word tap or a ...". The Grading box (`gen.js` line 521) reads "grammar hint, word tap or lesson review: hinted". A new test in `pipeline/jp/tests/test_opm_sync.py`, `test_opm_grading_names_the_word_tap_as_a_hinted_source`, pins it.
- Still narrower than the code, and left on purpose: item 6 of the spec (line 243) says only "A grammar hint makes a right answer hinted", and the Answering box (`gen.js` line 506) says "Show grammar hint: hinted". Neither is false. Whether a word tap belongs under Answering and Hint Use is an OPM modeling choice, so no seat named a fix.
- `pipeline/jp/tests/test_opm_sync.py` binds the three files. Edit all three, run `node docs/opm-lesson-extraction.gen.js` to regenerate the drawio, and add no bare PIN or D label.
- The `seed-1` task needed one fix round. Its new test comment first named `lib/japanese/attempt.dart`, a path that does not exist. The file is `lib/components/pages/quiet_room_mastery/attempt.dart`. Check each path in a new comment with a file listing.

Rule: when a task adds a new source of help, grep the lesson doc and the OPM spec for every list of help sources and every grades table row. Name the new source in each. A learner who reads the doc will not expect a tap to cost the tick.
Pattern: a doc-scan test written in a late fix pins the doc only. A mirror file with its own sync test needs its own row in the slice.
Related: [[a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]].

Grounding: phase 2 read the `_refinery` worktree at `8d3ec59` (rung 2). Phase 3 read the `_refinery` worktree of the same run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2; the merge adds no content because its first parent is an ancestor). Verify still present before acting: Grep `word tap` in `docs/opm-lesson-extraction.gen.js` (line 521 found) and `grammar hint` in `docs/opm-lesson-extraction.md` (lines 243 and 259 found).
