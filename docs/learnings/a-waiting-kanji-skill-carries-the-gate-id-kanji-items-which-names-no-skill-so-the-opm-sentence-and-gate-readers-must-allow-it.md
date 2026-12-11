---
name: a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it
description: A starter skill that waits on kanji gets the fixed gate id kanji items, which names no small goal
metadata:
  type: project
  keywords: [kKanjiItemsGate, kanji items, gate id, starterSmallGoals, openGates, sentinel gate, OPM sentence 10, Starter Tree Saving, locked skill, docs/opm-goals.md, LEG1 legend]
  provenance: code-verified
  slug: a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it
  phase: 5
  tags: [starter-tree, goals, gate, docs]
  created: 2026-12-10
---

`kKanjiItemsGate`, the string `kanji items`, is defined in `lib/quiet_room/goals/starter_tree.dart`. `starterSmallGoals` in `lib/quiet_room/goals/starter_tree_widget.dart` adds it to the gate of a skill that waits for kanji items.
That string is not a small goal id. `openGates` keeps such a skill locked, because no skill with that id ever turns done.

Phase 5 facts:
- Task 14 (ruling #377): `starterTree` leaves out the kanji waiting skill when an open skill already carries `kKanjiItemsGate`. See [[a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals]].
- Task 17: `docs/opm-goals.md` SD1 sentence 10 now states that the waiting skill carries the gate id 'kanji items', which names no skill, so it stays locked.
- One wording gap stays. The SD1 legend LEG1 in `docs/opm-goals.gen.js` says "A gate names only earlier skills and existing small goals". That is false for the kanji gate. Two audit rounds left it as a Nit, outside the slice. A fix needs a rerun of `node docs/opm-goals.gen.js` and a commit of the regenerated `docs/opm-goals.drawio`.

Rule: any new reader that resolves gate ids to skills must allow an id that matches no skill. Any doc that says a gate names only skills or small goals needs the exception.
An older build reads the gate as a plain string list, so the sentinel does not break it.

Verify still present before acting: Grep `kKanjiItemsGate` in `lib/quiet_room/goals/` and `A gate names only` in `docs/opm-goals.gen.js` @ phase 5. Read on the integration worktree at `d4080c7`, the same tree as the landed tip `c3b2f2b` (rung 2).
Related: [[a-gate-with-one-not-open-branch-states-the-wrong-reason-for-locked-and-done-skills]].
