---
name: the-merged-word-alias-reaches-state-reads-only-so-raw-id-goal-membership-reads-still-miss-the-partner
description: "Raw-id goal membership reads missed a merged-away word's partner until phase 3 mapped each pair."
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

These sites compared raw ids after phase 2, and phase 3 fixed each site:

- `studiedMove` in `lib/components/pages/quiet_room_mastery/studied_toggle.dart`. It took a `mergedWords` argument. The Studied notice skips a merged-away word and gives its goal place to the partner.
- `coveredByOpenGoals` in `lib/quiet_room/goals/goal_setup_widget.dart`. It builds `inOpenGoals` from `mergedWords`. An open skill that lists either word of a pair hides both from `recommendSmallGoals`.
- `openSkillsOf` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`. It took a `mergedWords` argument. The partner's page shows a "Part of" line for a skill that lists only the merged-away id.

A merged-away word of an uploaded sheet was a separate defect, and phase 4 fixed it.
Its row on the skill page shows the partner's label and opens the partner's page (`_itemOf` and `_addOwnSheets` in `lib/quiet_room/goals/skill_detail_widget.dart`).

A tap on a merged-away course word's row opens the partner's page (`_openItem`, same file).
The operator confirmed that choice on 2026-12-31 (#683).

What to do next time: if a change adds an id alias, grep `goalItemIds(` and `itemIds.contains`.
Do not sweep only the state reads.

Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]], [[a-merged-out-same-kana-course-word-id-leaves-lesson-items-and-daily-new-scope-with-no-ruling]].

Locate-cue: verify still present before acting. Each site was read at landed tip a8846bc, and each phase 3 fix at integration tip bef4a88.
