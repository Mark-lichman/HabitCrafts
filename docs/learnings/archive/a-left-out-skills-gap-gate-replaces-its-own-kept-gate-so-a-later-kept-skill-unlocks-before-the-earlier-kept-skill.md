---
name: a-left-out-skills-gap-gate-replaces-its-own-kept-gate-so-a-later-kept-skill-unlocks-before-the-earlier-kept-skill
description: Resolved in phase 6, a kept skill gated on a left-out skill now also gates on the left-out skill's own gate
metadata:
  type: project
  keywords: [_uncovered, gapGate, gate closing, left-out skill, covering open skill, starterTree, lock, unlock, ruling 376, ruling 382, kept gate, checkpoint 6]
  provenance: code-verified
  slug: a-left-out-skills-gap-gate-replaces-its-own-kept-gate-so-a-later-kept-skill-unlocks-before-the-earlier-kept-skill
  phase: 6
  tags: [starter-tree, goals, gate, resolved]
  created: 2026-12-10
---

Resolved in phase 6 by Checkpoint 6 ruling #382 and Task 18. The phase 5 text called this an open decision. Ignore that text.

The old rule dropped the left-out skill's own gate. Example: A is kept, B is covered by open skill O, C is kept and gated on B. C gated on `[O]` only. C then unlocked when O was done, even if A was not.

The new rule keeps both. `_uncovered` in `lib/quiet_room/goals/starter_tree.dart` stores in `gapGate` the covering open skill ids first, then the left-out skill's own resolved gate, with no id twice. C now gates on `[O, A]`.
The own gate is resolved through earlier gaps. With two left-out skills in a row, the next kept skill gates on both covering skills and on the first left-out skill's gate.
`_place` starts C after O ends and after A ends.

Tests pin it in `test/starter_tree_test.dart`. With `words-1` kept and `words-2` covered by `old`, `words-3` gates on `['old', 'words-1']`. A second case pins a chain of two left-out skills. Both cases also check `hasCycle` is false.
The Day Placing sentence in `docs/opm-goals.md` states the clause. Comments in `lib/quiet_room/goals/starter_tree_widget.dart` were reworded in a late-fix pass because the first draft still said the covering skills replace the gate.

Verify still present before acting: Read `_uncovered` in `lib/quiet_room/goals/starter_tree.dart` @ phase 6.
Grounding: read at the late-fix task worktree, HEAD `e820b3f`. That commit is the second parent of the landed tip `2265165` (rung 2, matched by branch name, because the gitdir path holds a session id and not the plan slug).
Supersedes the phase 5 version of this lesson (same tier, code-verified).
Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

> archived 2026-12-14: resolved — moved to archive
