---
name: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
description: Resolved in phase 4, a second starter tree skips covered skills, but a kept skill may start early and a waiting kanji skill repeats
metadata:
  type: project
  keywords: [starterTree, coveredTools, coveredToolsOf, _uncovered, duplicate skills, second tree, Build a starter tree, open skills, gap gate, waiting kanji skill, kStarterEmptyLine, ask finding]
  provenance: code-verified
  slug: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
  phase: 4
  tags: [starter-tree, goals, open-question, resolved]
  created: 2026-12-10
---

Resolved in phase 4 (Task 10, ruling #373). Before it, `StarterTreeWidget._pick` read no small goals, so a second tree on a goal with skills proposed every skill again under fresh ids.

What the code does now:
- `starterTree` takes `coveredTools` (`lib/quiet_room/goals/starter_tree.dart`). Its `_uncovered` step drops a proposed skill whose tools all sit in that set.
- `coveredToolsOf` (`lib/quiet_room/goals/starter_tree_widget.dart`) builds the set from the goal's small goals that are active and not done, locked or not.
- Locked skills count on purpose. A first tree gates most skills, so they sit locked, and a second tree must not repeat them. See [[a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts]].
- `kStarterEmptyLine` now names three causes for an empty tree: skills cover it, the learner knows it, or the due day is near.

Two gaps stay open. The audit parked both as `ask` findings, and the input holds no operator answer.
1. Gate closing. `_uncovered` rewrites a gate on a left-out skill to that skill's own gate. A kept skill gated on a covered but unfinished skill can then open at once and start today. Option: pass the open skills' ids and end days to `starterTree` and gate on the existing small goal.
2. Waiting kanji skill. `_uncovered` keeps any skill with no tools, so a second Read a book tree proposes the toolless kanji waiting skill again. The learner can remove it in review. See [[a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it]].
A fix for either needs a new `starterTree` input and a case in `test/starter_tree_test.dart`.

Verify still present before acting: Grep `_uncovered` in `lib/quiet_room/goals/starter_tree.dart` and `coveredToolsOf` in `lib/quiet_room/goals/starter_tree_widget.dart` @ phase 4, read on the `_refinery` worktree at the landed tip (rung 2).
Related: [[a-saved-starter-skill-must-pass-its-own-roots-because-build-small-goal-recomputes-them-with-roots-of]].
