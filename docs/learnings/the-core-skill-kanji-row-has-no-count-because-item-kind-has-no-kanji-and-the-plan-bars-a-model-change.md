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

Rule: a plan that adds a row for a kind the model lacks gets a structural row. Say so in the plan, and word the Next line so it does not promise an action that cannot move the bar. Real counts wait for a kanji item kind in a later plan.

The design-update plan's Task 7 added a Kanji bar to the core skills, and PIN-5 barred a data model change. `enum ItemKind` in `lib/components/pages/quiet_room_mastery/attempt.dart` is `grammar, particle, word, conjugation, pair, tableRow`, with no kanji member. So nothing can be counted for Kanji.

Landed in design-update phase 2 and still on main: `core_skills.dart` sets `kanji = SheetCount.none` in the `CoreSkills` constructor and in `coreSkillsOf`. The row always reads 'None on your sheets yet', and `sheetNext` gives "Next: load a sheet with kanji", which loading a sheet cannot change. One audit seat suggested "kanji arrive with a later course" as the Next line.

Verify still present before acting: Grep `SheetCount.none` and `None on your sheets yet` in `lib/components/pages/quiet_room_mastery/core_skills.dart`, and `enum ItemKind` in `attempt.dart`.
