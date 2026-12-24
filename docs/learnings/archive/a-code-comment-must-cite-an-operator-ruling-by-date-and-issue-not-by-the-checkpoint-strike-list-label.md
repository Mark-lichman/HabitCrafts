---
name: a-code-comment-must-cite-an-operator-ruling-by-date-and-issue-not-by-the-checkpoint-strike-list-label
description: "A bare ruling label like 7B comes from the run state and no repo file, so cite the date and issue number."
metadata:
  type: project
  keywords: [ruling label, 7B, 8B, 9A, strike list, checkpoint, operator ruling, comment cite, issue number, unresolvable reference, 433]
  provenance: agent-unverified
  slug: a-code-comment-must-cite-an-operator-ruling-by-date-and-issue-not-by-the-checkpoint-strike-list-label
  phase: 5
  tags: [comments, docs, audit, pattern]
  created: 2026-12-14
---

Task 26 (#433) wrote about ten comments and two test names that cite "ruling 7B", "ruling 8B" or "ruling 9A".
Those labels come from the Checkpoint strike list in the run state. No file in the repo defines them.
A later reader cannot resolve a bare "8B". Other rulings in `lib/` name a date or an issue, such as "operator ruling, Checkpoint 2026-11-20".

An audit seat found it and the fix replaced each label with "operator ruling, #433". The audit finding was resolved in a fix round before land, so this is recorded as a pattern, not a live instance.
A Grep for `ruling [789][AB]` over the `.dart` files at the landed tree finds no hit.

Rule: cite a ruling by its issue number or its Checkpoint date. Spell out the rule in one clause when the label alone would not say it.
A spawn prompt that threads ruling labels is a hint to put them in the plan slice as a date and an issue too.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: Grep on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). The absence of the labels was confirmed there. The audit finding itself is agent-asserted.

> archived 2026-12-23: resolved — moved to archive
