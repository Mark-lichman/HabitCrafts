---
name: the-core-skill-kanji-row-has-no-count-because-item-kind-has-no-kanji-and-the-plan-bars-a-model-change
description: "Task 7 adds a Kanji bar, but ItemKind has no kanji kind and PIN-5 bars a model change, so the row stays empty."
metadata:
  type: project
  keywords: [Kanji bar, core skills, SheetCount.none, ItemKind, PIN-5, coreSkillsOf, None on your sheets yet, load a sheet with kanji, structural row, plan slice mismatch]
  provenance: code-verified
  slug: the-core-skill-kanji-row-has-no-count-because-item-kind-has-no-kanji-and-the-plan-bars-a-model-change
  phase: 2
  tags: [plan-mismatch, core-skills, model, design-update]
  created: 2026-12-09
---

The design-update plan's Task 7 says the core-skill bars add Kanji and show a Next line per skill. It also says keep the counting rules and change no data model (PIN-5).

`ItemKind` in `lib/components/pages/quiet_room_mastery/attempt.dart` is `grammar, particle, word, conjugation, pair, tableRow`. It has no kanji member, so nothing can be counted for Kanji. Task 7 sets the Kanji count to `SheetCount.none`. The row always reads "None on your sheets yet" with "Next: load a sheet with kanji", and loading a sheet changes nothing. Four audit seats judged this faithful to the slice and PIN-5. One suggested a Next line of "kanji arrive with a later course".

Rule: a plan that adds a row for a kind the model lacks gets a structural row. Say so in the plan, and word the Next line so it does not promise an action that cannot move the bar. Real counts wait for a kanji item kind in a later plan.

Landed in the phase 2 relaunch (tip `ae7431d`, read at its second parent `8d3ec59`, rung 2). `core_skills.dart` has `kanji = SheetCount.none` in the `CoreSkills` constructor and in `coreSkillsOf`, a doc that says the course has no kanji item kind, and the row value 'None on your sheets yet'. `sheetNext` returns `Next: load a sheet with $plural` when the total is 0. So the structural row ships as the audits described it.
Verify still present before acting: Grep `SheetCount.none` and `None on your sheets yet` in `lib/components/pages/quiet_room_mastery/core_skills.dart`, and `enum ItemKind` in `attempt.dart`. `ItemKind` still reads `grammar, particle, word, conjugation, pair, tableRow` at `8d3ec59`.
Related: [[a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents]].
