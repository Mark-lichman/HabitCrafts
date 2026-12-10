---
name: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
description: Build a starter tree on a goal that already has skills proposes repeats, and no task owns a duplicate check
metadata:
  type: project
  keywords: [starterTree, duplicate skills, second tree, Build a starter tree, quiet link, open skills, goal tree, StarterTreeWidget, _pick, review step, ask finding]
  provenance: agent-unverified
  slug: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
  phase: 3
  tags: [starter-tree, goals, open-question]
  created: 2026-12-10
---

`StarterTreeWidget._pick` calls `starterTree` with the big goal, the catalog and the mastery only. It never reads the goal's existing small goals.
The quest tree shows "Build a starter tree" as a quiet link even when the goal already has skills.
A second Save then writes a second full tree with the same can-dos and tools under fresh ids.
Step 2 shows only the proposal, so the learner cannot see which skills repeat an open one.

The plan slice pins the `starterTree` signature and asks for no duplicate check. The Task 8 worker named the gap itself.
The audit left it as an `ask` for the operator, and no answer is in the input. Treat it as open.
The question: should a starter tree skip the sheets that an open skill already uses?
- Option 1: leave it. The learner removes repeats in the review.
- Option 2: skip a proposed skill whose tools all sit in an open skill, or warn on step 2. This adds an input to `starterTree`, which Task 7 owns.

If a later plan takes option 2, the new input belongs in the pure module `lib/quiet_room/goals/starter_tree.dart`, with a test over a goal that already holds the same tools.

Provenance note: not re-read at the landed tip. Landed-tip grounding failed at rungs 1 to 3 (cwd HEAD was `exp/extraction-lab`, the `_refinery` worktree was reaped). Facts come from the audit finding pinned at `c4fdf1cb`, and no fix round touched it. Verify before acting: Grep `starterTree(` in `lib/quiet_room/goals/starter_tree_widget.dart`.
Related: [[a-saved-starter-skill-must-pass-its-own-roots-because-build-small-goal-recomputes-them-with-roots-of]].
