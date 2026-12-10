---
name: a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it
description: A starter skill that waits on kanji gets the fixed gate id kanji items, which names no small goal
metadata:
  type: project
  keywords: [kKanjiItemsGate, kanji items, gate id, starterSmallGoals, openGates, sentinel gate, OPM sentence 10, Starter Tree Saving, locked skill, docs/opm-goals.md]
  provenance: agent-unverified
  slug: a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it
  phase: 3
  tags: [starter-tree, goals, gate, docs]
  created: 2026-12-10
---

`starterSmallGoals` in `lib/quiet_room/goals/starter_tree_widget.dart` adds the constant `kKanjiItemsGate`, the string `kanji items`, to the gate of a skill that waits for kanji items.
That string is not a small goal id. `openGates` keeps such a skill locked, because no skill with that id ever turns done.

The goals OPM sentence 10 of SD1 in `docs/opm-goals.md` said each gate names small goal ids. The audit queued one added sentence about the exception.
The polish pass left the `docs/opm-goals.gen.js` SAV box label "gate keys become small goal ids" as is. It stays true because the kanji gate is an added id, not a mapped key, and an edit would force a drawio regenerate.

Rule: any new reader that resolves gate ids to skills must allow an id that matches no skill. Any doc that says a gate names small goals needs the exception.
An older build reads the gate as a plain string list, so the sentinel does not break it.

Provenance note: not re-read at the landed tip. Landed-tip grounding failed at rungs 1 to 3 (cwd HEAD was `exp/extraction-lab`, no live worktree at the tip). Facts come from audit rationale pinned at `c4fdf1cb`. Verify before acting: Grep `kKanjiItemsGate` in `lib/quiet_room/goals/`.
Related: [[a-gate-with-one-not-open-branch-states-the-wrong-reason-for-locked-and-done-skills]].
