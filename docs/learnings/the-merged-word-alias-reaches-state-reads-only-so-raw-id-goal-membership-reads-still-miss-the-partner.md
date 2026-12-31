---
name: the-merged-word-alias-reaches-state-reads-only-so-raw-id-goal-membership-reads-still-miss-the-partner
description: "Some raw-id goal membership reads still miss a merged-away word's partner."
metadata:
  type: project
  keywords: [merged word alias, goalItemState, mergedWordsOf, goalItemIds, studiedMove, inOpenGoals, openSkillsOf, same kana]
  provenance: code-verified
  slug: the-merged-word-alias-reaches-state-reads-only-so-raw-id-goal-membership-reads-still-miss-the-partner
  phase: 2
  tags: [goals, daily-practice, alias, lesson-end-and-fixes]
  created: 2026-12-31
---

The same-kana rule folds one word into a partner word.
`mergedWordsOf` in `lib/quiet_room/lessons/lesson_builder.dart` names each pair.
`goalItemState` in `lib/quiet_room/goals/goal_model.dart` is the one alias lookup for item state.
The plan rule covered each reader that judges item state (PIN-7).
A membership read on a raw id is outside that wording.

The task slice missed the daily practice goal places.
An audit seat found them, and a late fix mapped `goalItemIds()` to partners in `buildPlan` (`lib/components/pages/quiet_room_mastery/plan_builder.dart`).

These sites still compare raw ids after phase 2:

- `_goalIds` and `studiedMove` in `lib/components/pages/quiet_room_mastery/studied_toggle.dart`. The Studied notice can count a merged-away word as moving to practice.
- `inOpenGoals` in `lib/quiet_room/goals/goal_setup_widget.dart`. A skill that lists only the merged-away id does not hide the partner from `recommendSmallGoals`.
- `openSkillsOf` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`. The partner's page omits a "Part of" line for a skill that lists only the merged-away id.

A merged-away word of an uploaded sheet is a separate defect.
Its row on the skill page shows the raw id and takes no tap (`_row` in `lib/quiet_room/goals/skill_detail_widget.dart`).

A tap on a merged-away course word's row opens the partner's page (`_openItem`, same file).
The operator confirmed that choice on 2026-12-31 (#683).

What to do next time: if a change adds an id alias, grep `goalItemIds(` and `itemIds.contains`.
Do not sweep only the state reads.

Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]], [[a-merged-out-same-kana-course-word-id-leaves-lesson-items-and-daily-new-scope-with-no-ruling]].

Locate-cue: verify still present before acting. Each site was read at landed tip a8846bc.
