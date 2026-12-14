---
name: a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts
description: Resolved in phase 5, the goals OPM now says active and not done, locked or not, where the code counts locked skills
metadata:
  type: project
  keywords: [open Small Goals, openSmallGoals, coveredToolsOf, openSkillsOfGoal, locked skill, opm-goals.md, Day Placing, starter tree, covered tools, doc wording, term mismatch, SD1 sentence 8]
  provenance: code-verified
  slug: a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts
  phase: 5
  tags: [docs, opm, goals, wording, resolved]
  created: 2026-12-10
---

The word open means two things in this repo.
- `GoalSnapshot.openSmallGoals` (`lib/quiet_room/goals/goal_source.dart`) keeps a skill that is active, not done, on an active big goal, and not locked (`openGates(...).isEmpty`).
- `openSkillsOfGoal` and `coveredToolsOf` (`lib/quiet_room/goals/starter_tree_widget.dart`) keep a skill of the same big goal that is active and not done, locked or not.

Phase 4 Task 10 chose the wider reading on purpose. A first tree gates most skills, so they sit locked, and a second tree must not repeat them. `test/starter_tree_screen_test.dart` pins it.

Phase 4 left the OPL saying "open **Small Goals**", which taught a reader that locked skills do not count. Three audit rounds saw it.
Resolved in phase 5 Task 17. `docs/opm-goals.md` (SD1 sentences 8 and the Day Placing paragraph) and the Day Placing box in `docs/opm-goals.gen.js` now say "active and not done, locked or not". `test/opm_goals_sync_test.dart` pins the clauses, so the wording cannot drift back unseen.
A done skill does not cover, but a locked one does. Adding a bare "open" to SD sentence 3 would repeat the mix-up.

Rule: when a doc clause reuses a term that has a code definition, Grep the term and check which of the code readers the clause means.

Verify still present before acting: Grep `locked or not` in `docs/opm-goals.md` and `docs/opm-goals.gen.js` @ phase 5. Read on the integration worktree at `d4080c7`, the same tree as the landed tip `c3b2f2b` (rung 2).
Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

> archived 2026-12-14: resolved — moved to archive
