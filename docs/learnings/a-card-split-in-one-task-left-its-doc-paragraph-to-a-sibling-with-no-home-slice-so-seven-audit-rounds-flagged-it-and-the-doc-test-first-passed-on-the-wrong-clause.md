---
name: a-card-split-in-one-task-left-its-doc-paragraph-to-a-sibling-with-no-home-slice-so-seven-audit-rounds-flagged-it-and-the-doc-test-first-passed-on-the-wrong-clause
description: A Home card split left the lessons doc paragraph with no owner, and its first doc test was too loose
metadata:
  type: project
  keywords: [Your tree card, garden count, docs/japanese-lessons.md, home_cards_doc_test, doc ownership, phase-close sweep, late-fix, loose contains, stage names, D21, lessons-and-learning-tree.md, bud petals blossom]
  provenance: code-verified
  slug: a-card-split-in-one-task-left-its-doc-paragraph-to-a-sibling-with-no-home-slice-so-seven-audit-rounds-flagged-it-and-the-doc-test-first-passed-on-the-wrong-clause
  phase: 6
  tags: [docs, plan-mismatch, ownership, test-insight]
  created: 2026-12-22
---

What happened: Task 14r split the Home lesson card. The stage counts moved to a separate Your tree card. The lesson card gained minutes and source. The paragraph in `docs/japanese-lessons.md` still said "a small garden count of the course's items by stage" inside the lesson card.

Why it stayed: Task 8 owned that doc in phase 6, but its slice had no Home paragraph. Task 14r's Files list omitted the doc. Every audit round of Task 14r (about seven) flagged it as `absorb` with `phaseClose`. The engine fence named Task 8 as owner, so Task 14r could not edit it. Task 8 never did.

Fix: late fix `p6-latefix-5` reworded the doc and added `test/home_cards_doc_test.dart`. `p6-latefix-6` then found the task already done at tip. The polish task tightened the test.

Test insight: the first test asserted `contains('items')`, `contains('minutes')` and `contains('source')`. The Your tree clause also holds "items", so dropping "its items" from the lesson card clause would not fail. The shipped test pins one phrase: `contains('with its items, minutes and source')` (after whitespace folding). Pin the clause, not single words. See [[a-doc-sync-guard-that-checks-a-number-by-bare-substring-passes-for-any-doc-so-test-it-with-a-changed-number]].

Still live (checked 2026-12-23 on main): `docs/design/lessons-and-learning-tree.md` still names the old stage words (bud, petals, blossom; 6 `blossom` hits then) and "from seed to blossom". Plan Notes send D21 stage words outside Tasks 11, 13 and 14 to plan 3 Phase 5. `home_cards_doc_test` reads only the Home passage, so it cannot see them. Do not read this as a defect of phase 6. Check it when plan 3 Phase 5 starts.
Also open: docs say the Your tree card shows "while the course holds a sheet". The code hides it when no sheet holds a lesson (`HomeLesson.noSheet` in `lib/components/pages/quiet_room_mastery/tonight_card.dart` is `sheets.every((s) => s.lessons.isEmpty)`). The two differ only for a sheet with zero lessons.

Rule: when a task changes a layout, name the doc paragraph in its Files list or in the owner task's slice. Otherwise each round reports it and nobody can fix it. Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]] and [[a-slice-sentence-that-says-a-header-reads-the-new-order-needs-the-file-that-draws-the-header-in-a-files-list-or-five-audit-rounds-ask-who-owns-it]].

Grounded first on the `_refinery` worktree at the phase 6 landed tip, re-anchored 2026-12-23. Verify still present before acting: Grep `with its items, minutes and source` in `test/home_cards_doc_test.dart`, `blossom` in `docs/design/lessons-and-learning-tree.md`, and `noSheet` in `tonight_card.dart`.
