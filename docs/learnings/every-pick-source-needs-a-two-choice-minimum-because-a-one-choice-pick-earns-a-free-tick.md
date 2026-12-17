---
name: every-pick-source-needs-a-two-choice-minimum-because-a-one-choice-pick-earns-a-free-tick
description: "A pick try with one choice cannot be missed, so each source that builds picks needs a choices-at-least-two guard."
metadata:
  type: project
  keywords: [one-choice pick, free tick, choices length, pickMeaning, hearPick, pickCell, table tries, staff role-play, choose question, lean.py, lesson_builder.dart, all-sources sweep]
  provenance: agent-unverified
  slug: every-pick-source-needs-a-two-choice-minimum-because-a-one-choice-pick-earns-a-free-tick
  phase: 1
  tags: [pattern, tests, lessons, lessons-and-learning-tree]
  created: 2026-12-17
---

A pick answer earns a first-run tick. If the try offers one choice, the learner cannot miss it and still earns the tick.

Phase 1 found this at five separate sources, one audit round at a time:
- Python table tries (`_table_tries` in `pipeline/jp/lean.py`) with a marked cell and no other distractor.
- Python word choices when a sheet holds one usable word. `_choices` returns a one-entry list, and the test pins that on purpose.
- Dart word tries (`pickMeaning`, `hearPick`) and the staff role-play in `lib/quiet_room/lessons/lesson_builder.dart`.
- Dart table tries (`pickCell`) when a marked cell has no distractor.
- Dart course-file `choose` questions with fewer than two options. The audit named this one as still open after the earlier fixes, and the builder header comment claimed the rule held.

Rule: every code path that builds a pick must skip the try when `choices.length < 2`. The consumer must not trust the producer's list to be long enough.

Test pattern: one sweep over the tries of every source, asserting each pick-format try has two or more choices. An earlier sweep missed the `choose` path because it listed pick modes, not the pick format. Sweep by format.

Grounding: landed tip not readable (cwd on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings in the phase 1 log. Several were fixed in rounds before land, and the `choose` source was a Minor marked absorb. Treat the file names as locate-cues. Verify before acting: Grep `choices.length` in `lib/quiet_room/lessons/lesson_builder.dart`.
