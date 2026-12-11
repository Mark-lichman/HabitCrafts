---
name: a-left-out-skills-gap-gate-replaces-its-own-kept-gate-so-a-later-kept-skill-unlocks-before-the-earlier-kept-skill
description: Open decision, a kept skill gated on a left-out skill loses the left-out skill's own kept gate
metadata:
  type: project
  keywords: [_uncovered, gapGate, gate closing, left-out skill, covering open skill, starterTree, lock, unlock, ask finding, ruling 376, kept gate]
  provenance: code-verified
  slug: a-left-out-skills-gap-gate-replaces-its-own-kept-gate-so-a-later-kept-skill-unlocks-before-the-earlier-kept-skill
  phase: 5
  tags: [starter-tree, goals, gate, open-decision]
  created: 2026-12-10
---

Open operator decision. The Task 14 audit parked it as an `ask` finding, and the phase input holds no answer.

In `_uncovered` (`lib/quiet_room/goals/starter_tree.dart`), a left-out skill stores in `gapGate` only the small goal ids of the open skills that hold any of its tools. Its own gate is dropped. A kept skill gated on it takes that list in place of the left-out skill's key.
Example: A is kept, B is covered by open skill O, C is kept and gated on B. C now gates on `[O]` and no longer on A.
Timing holds. `_place` still starts C after A, because the cursor runs the specs one after another. The lock does not hold. C unlocks when O is done, even if A is not.
`test/starter_tree_test.dart` pins the current rule: with `words-1` kept, `words-3` gates on `['old']` only.

The ruling #376 text says the later skill gates on the existing open small goal. It does not say what happens to the left-out skill's own kept gate.
Two ways to settle it:
- Keep the code. The gate is the covering open skill ids only, which is the literal ruling.
- Add the left-out skill's own gate too, so the kept skill also waits on the earlier kept skill. This needs a case in `test/starter_tree_test.dart` and a clause in the Day Placing text of `docs/opm-goals.md`.

Verify still present before acting: Read `_uncovered` in `lib/quiet_room/goals/starter_tree.dart` @ phase 5. Read on the integration worktree at `d4080c7`, the same tree as the landed tip `c3b2f2b` (rung 2).
Related: [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]].
