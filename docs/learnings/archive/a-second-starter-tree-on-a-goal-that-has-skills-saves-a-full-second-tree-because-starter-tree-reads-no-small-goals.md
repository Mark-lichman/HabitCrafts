---
name: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
description: Resolved in phases 4 and 5, a second starter tree skips covered skills, gates on the covering skills and drops the waiting kanji skill
metadata:
  type: project
  keywords: [starterTree, openSkills, coveredToolsOf, openSkillsOfGoal, _uncovered, duplicate skills, second tree, Build a starter tree, open skills, gap gate, waiting kanji skill, kStarterEmptyLine, ruling 376, ruling 377]
  provenance: code-verified
  slug: a-second-starter-tree-on-a-goal-that-has-skills-saves-a-full-second-tree-because-starter-tree-reads-no-small-goals
  phase: 5
  tags: [starter-tree, goals, resolved]
  created: 2026-12-10
---

Resolved in phases 4 and 5. Before them, `StarterTreeWidget._pick` read no small goals, so a second tree on a goal with skills proposed every skill again under fresh ids.

What the code does now:
- Phase 4 (Task 10, ruling #373): a proposed skill whose tools all sit in the goal's open skills is left out.
- Phase 5 (Task 14): `starterTree` takes `openSkills`, a `List<SmallGoal>`, in place of the old `coveredTools` set (`lib/quiet_room/goals/starter_tree.dart`). Its `_uncovered` step reads the tools and the ids from them.
- `openSkillsOfGoal` and `coveredToolsOf` (`lib/quiet_room/goals/starter_tree_widget.dart`) pick the goal's small goals that are active and not done, locked or not.
- Locked skills count on purpose. A first tree gates most skills, so they sit locked, and a second tree must not repeat them. See [[a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts]].
- Gate closing (ruling #376): a kept skill gated on a left-out skill now gates on the open skills that hold any of the left-out skill's tools, by their small goal ids. It also starts the day after the latest of their end days. `test/starter_tree_test.dart` pins it.
- Waiting kanji skill (ruling #377): `starterTree` leaves out the toolless kanji skill of a Read a book tree when an open skill already carries `kKanjiItemsGate`. Both test files hold a case named "a second Read a book tree shows no kanji waiting skill (#377)". See [[a-waiting-kanji-skill-carries-the-gate-id-kanji-items-which-names-no-skill-so-the-opm-sentence-and-gate-readers-must-allow-it]].
- `kStarterEmptyLine` names three causes for an empty tree: skills cover it, the learner knows it, or the due day is near.

One question stays open: [[a-left-out-skills-gap-gate-replaces-its-own-kept-gate-so-a-later-kept-skill-unlocks-before-the-earlier-kept-skill]].

Verify still present before acting: Grep `_uncovered` and `openSkills` in `lib/quiet_room/goals/starter_tree.dart`, and `openSkillsOfGoal` in `lib/quiet_room/goals/starter_tree_widget.dart` @ phase 5. Read on the integration worktree at `d4080c7`, the same tree as the landed tip `c3b2f2b` (rung 2).
Related: [[a-saved-starter-skill-must-pass-its-own-roots-because-build-small-goal-recomputes-them-with-roots-of]].

> archived 2026-12-23: resolved — moved to archive
