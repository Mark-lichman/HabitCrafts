---
name: a-doc-that-lists-the-lines-of-a-card-must-say-which-lines-show-only-when-they-have-something-to-show
description: "The end card docs list the goal, Words, waiting and level-up lines as if all always show, though only the level-up line is worded as conditional."
metadata:
  type: project
  keywords: [end card, journeys.md, J13 assertion 7, J16 steps, japanese-lessons.md, Words +N today, waiting line, goal line, conditional line, manual test script, session_widget _endCard, phaseClose, stale doc]
  provenance: code-verified
  slug: a-doc-that-lists-the-lines-of-a-card-must-say-which-lines-show-only-when-they-have-something-to-show
  phase: 3
  tags: [docs, journeys, end-card, design-update, cascading-impact]
  created: 2026-12-09
---

Task 11 (design-update phase 3) gave the session end card new lines. Two docs described the card before the task and did not name them: `docs/testing/journeys.md` J13 assertion 7 and the end card paragraph in `docs/japanese-lessons.md`. Neither file was in the task's Files list.

The phase polish task rewrote both. Its audit then found a second defect in the new wording. The card draws each line only when it has something to show:
- The goal line shows only when the main goal has an open skill (`goalLine` is null otherwise).
- "Words +N today" shows only when `wordsToday > 0`.
- The waiting line shows only when `waiting > 0`.
- The level-up line shows only when a core skill crossed a level, and the doc already said so.

A tester who runs J13 on a day with no word first Mastered sees no "Words +N today" and may fail assertion 7 wrongly.

State at the landed tip `393f724`: the terminal fix did not land. J13 item 7 in `docs/testing/journeys.md` and the end card paragraph in `docs/japanese-lessons.md` (both start "The end card leads with the goal line") still list the lines as always shown. This was still true on main on 2026-12-26. The audit's fix is one sentence in each file: "Each line shows only when it has something to show." Both paragraphs also keep a short ragged line from the edit.

Earlier in the same phase the J16 Steps line was reworded after Task 10 split goal setup into four steps. The first reword put the recommendation pick before step 1 and dropped the tools and key phrase. The polish round fixed it. At the tip J16 (heading "J16 — Set a small goal") puts the pick and its fields under step 1.

Rule: when a doc or manual script restates what a card shows, list each line with its condition. A journeys line is a test script, so an unconditional list fails a correct build. When one journey line changes, check its siblings by their distinctive words (J13, J17). The audit checked J17 and it held.

Related: [[a-retired-today-element-leaves-its-name-in-the-journeys-doc-the-lesson-doc-and-token-comments]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[lesson-doc-must-hold-no-bare-counts]].

Grounding: Read and Grep on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Verify still present before acting: Grep `The end card leads with the goal line` in `docs/testing/journeys.md` and `docs/japanese-lessons.md`, and `m.wordsToday > 0` and `m.goalLine case final goal?` in `lib/components/pages/quiet_room_mastery/session_widget.dart`.
