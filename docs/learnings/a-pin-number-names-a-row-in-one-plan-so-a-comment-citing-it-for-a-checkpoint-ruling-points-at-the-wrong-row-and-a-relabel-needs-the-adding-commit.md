---
name: a-pin-number-names-a-row-in-one-plan-so-a-comment-citing-it-for-a-checkpoint-ruling-points-at-the-wrong-row-and-a-relabel-needs-the-adding-commit
description: Comments cited PIN-9 for rulings that came from checkpoint asks, and the fix swapped one loose citation for another
metadata:
  type: project
  keywords: [PIN-9, wrong pin, ruling citation, checkpoint ruling, fork A, fork B, phase close sweep, test group title, comment citation, p6-polish]
  provenance: agent-unverified
  slug: a-pin-number-names-a-row-in-one-plan-so-a-comment-citing-it-for-a-checkpoint-ruling-points-at-the-wrong-row-and-a-relabel-needs-the-adding-commit
  phase: 6
  tags: [war, comments, citations, audit, plan-mismatch]
  created: 2026-12-29
---

A PIN number names one row of one plan. In the two-trees plan, PIN-9 is the builder's choice list and the floor, not a ruling about page position.
Workers had cited PIN-9 in code comments and test group titles for rulings that came from Checkpoint asks (a phase, a fork letter and a date).
A reader who follows PIN-9 lands on the wrong row.

What happened in phase 6 (task p6-polish):
- The phase-close sweep fixed four upload-title comments that cited PIN-9.
- It left about ten sibling sites. The worker wrote "ruling source not verified" and skipped them, though the audit input already named the rulings.
- Audits found the siblings in six places: the goal tree widget, `test/goal_tree_test.dart`, `test/library_lessons_test.dart`, `test/home_board_test.dart` and `test/sheet_lesson_page_test.dart`.
- The same sweep also left "Your tree" in three test header comments that point at a renamed test file.
- The terminal pass relabeled the `home_board_test.dart` group to "Phase 3 Checkpoint ruling, fork B". That was wrong again.
- The group came from the Phase 5 ask on Tonight (fork A). The sibling group in `test/sheet_lesson_page_test.dart`, added in the same commit, cited Phase 5 fork A. So one commit's two groups cited two rulings.

Rule:
- Cite a ruling by its checkpoint, fork and date, for example "Phase 5 Checkpoint ruling, fork A, 2026-12-29". Do not cite a PIN number for it.
- Before you relabel a test group or comment, find the commit that added it (`git log -S '<title>'`) and read which ask it fixed. Do not infer the ruling from the nearest similar rule.
- Relabel both groups of one commit together, so they cite the same ruling.
- When the audit input names the rulings, use them. "Not verified here" is not a reason to leave a known miscitation.

Evidence and its limit: the facts come from the p6-polish audit log (several seats agreed). I did not read the landed tip. Grounding rungs 1 to 3 failed: my working directory was branch `exp/extraction-lab`, and the refinery worktree folder was gone. Rung 4, the gate-audit fallback, applies.
The final state of these sites is not known. Verify before acting: grep `lib/` and `test/` for `PIN-9`.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].
