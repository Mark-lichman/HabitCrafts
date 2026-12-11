---
name: a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts
description: The goals OPM says open Small Goals while the starter tree code counts locked skills too
metadata:
  type: project
  keywords: [open Small Goals, openSmallGoals, coveredToolsOf, locked skill, opm-goals.md, Day Placing, starter tree, covered tools, doc wording, term mismatch, SD1 sentence 8]
  provenance: code-verified
  slug: a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts
  phase: 4
  tags: [docs, opm, goals, wording, open-finding]
  created: 2026-12-10
---

The word open means two things in this repo.
- `GoalSnapshot.openSmallGoals` (`lib/quiet_room/goals/goal_source.dart`) keeps a skill that is active, not done, on an active big goal, and not locked (`openGates(...).isEmpty`).
- `coveredToolsOf` (`lib/quiet_room/goals/starter_tree_widget.dart`) keeps a skill of the same big goal that is active and not done, locked or not.

Phase 4 Task 10 chose the wider reading on purpose. A first tree gates most skills, so they sit locked, and a second tree must not repeat them. `test/starter_tree_screen_test.dart` pins it: a locked `words-2` is still left out.

The OPL at `docs/opm-goals.md` (SD1 sentence 8) says the skill's tools sit in "the open **Small Goals** of the same **Big Goal**". Under the repo's own meaning of open, a reader learns that locked skills do not count. That is wrong.
The polish pass (p4-polish) audit raised it as a Minor absorb finding. At the landed tip the text still says open, so the finding was not fixed in this phase. SD sentence 3 says "the **Small Goals** the **Big Goal** already has" with no qualifier. The terminal polish audit asked to add open there, which would repeat the same mix-up, because a done skill does not cover but a locked one does.

Fix: in `docs/opm-goals.md` sentence 8 and the Day Placing text in `docs/opm-goals.gen.js`, write "Small Goals that are active and not done, locked or not". Then run `node docs/opm-goals.gen.js` and commit the regenerated `docs/opm-goals.drawio`. `test/opm_goals_sync_test.dart` pins the clause `gates on its gate` and the bold `**Small Goals**` token, so the rewording keeps both.

Rule: when a doc clause reuses a term that has a code definition, Grep the term and check which of the code readers the clause means.

Verify still present before acting: Grep `open` near `Small Goals` in `docs/opm-goals.md` @ phase 4, read on the `_refinery` worktree at the landed tip (rung 2).
Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].
