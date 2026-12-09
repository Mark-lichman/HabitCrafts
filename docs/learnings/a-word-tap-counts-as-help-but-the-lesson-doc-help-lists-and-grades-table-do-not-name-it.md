---
name: a-word-tap-counts-as-help-but-the-lesson-doc-help-lists-and-grades-table-do-not-name-it
description: "Task 15 made a word tap write hinted, and the OPM spec and diagram still list only a grammar hint and a lesson review as help."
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

Still open at the landed tip `ae7431d` (read at its second parent `8d3ec59`): the OPM mirror of the same rule.
- `docs/opm-lesson-extraction.md` item 10 (line 259) reads "A grammar hint or a lesson review before the answer makes a right answer hinted".
- `docs/opm-lesson-extraction.gen.js` line 521, the Grading box, reads "grammar hint or lesson review: hinted". The `.drawio` file holds the same text.
- The late-fix audit gave the fix as `absorb` with `phaseClose: true`. It did not land in the phase.
- `pipeline/jp/tests/test_opm_sync.py` binds the three files. Edit all three, run `node docs/opm-lesson-extraction.gen.js` to regenerate the drawio, and add no bare PIN or D label.

Rule: when a task adds a new source of help, grep the lesson doc and the OPM spec for every list of help sources and every grades table row. Name the new source in each. A learner who reads the doc will not expect a tap to cost the tick.
Pattern: a doc-scan test written in a late fix pins the doc only. A mirror file with its own sync test needs its own row in the slice.
Related: [[a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]].

Grounding: Grep on the `_refinery` worktree of the design-update run, branch ref equal to `8d3ec59` (rung 2). Verify still present before acting: Grep `word tap` in `docs/japanese-lessons.md` (found) and `grammar hint or a lesson review` in `docs/opm-lesson-extraction.md` (found, so the OPM fix is still open).
