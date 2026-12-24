---
name: a-next-line-that-subtracts-mastered-from-studied-miscounts-when-a-mastered-item-has-no-studied-lesson
description: "Mastered and studied are counted from independent sets, so studied minus Mastered is not the count on the way to Mastered."
metadata:
  type: project
  keywords: [sheetNext, SheetCount, mastered, studied, waiting, subset assumption, core_skills.dart, coreSkillsOf, Next line, on the way to Mastered, independent counts, unstudied arm, disjoint sets]
  provenance: code-verified
  slug: a-next-line-that-subtracts-mastered-from-studied-miscounts-when-a-mastered-item-has-no-studied-lesson
  phase: 2
  tags: [core-skills, counting, subset, design-update]
  created: 2026-12-09
---

Task 7's Next line for Words and Grammar first computed "waiting" as studied minus Mastered, and "unstudied" as total minus studied. That assumes every Mastered item is also studied.

The counts are independent. `SheetCount.count` in `lib/components/pages/quiet_room_mastery/core_skills.dart` adds to `mastered` when the item has a mastery point and to `studied` when its lesson is met. Studying a lesson never adds a point, and a goal item can reach Mastered without a studied lesson.

Effects of the subtraction:
- 2 Mastered (1 of them studied) and 3 studied gave "1 studied word on the way", where the true count is 2.
- If Mastered exceeded studied, waiting went negative and the line fell to the unstudied arm.
- The unstudied arm counted a Mastered, unstudied item as still to study. With ocha and mizu both Mastered and one lesson studied, it read "study a lesson for 1 more word" when nothing was left.

The bars were never wrong. Only the Next wording was.

How it ended in phase 2 (landed tip `ae7431d`, read at its second parent):
- The first fix round (`cdeb1ba`) took the waiting arm. `SheetCount` carries an optional `_waiting` that `coreSkillsOf` counts itself. A hand-made three-argument count falls back to studied less Mastered, so old constructors still compile.
- The unstudied arm was first noted as a design call, and two seats called it Nit. A later audit at the rebased pin `f430770` rated it Minor `absorb`, because no operator ruling covered it. Late-fix `p2-latefix-2` took it.
- `sheetNext` now reads `c.total - c.mastered - waiting`. Mastered items and waiting items are disjoint, so the rest are unstudied and not Mastered. The late-fix test adds the both-Mastered case, an unstudied-lesson case, a hand-made `SheetCount` case and one widget assertion.

Rule: do not subtract two counts built from different sets. Count the set you mean, or subtract only sets you know to be disjoint.
Audit pattern: a Nit about "the same family" as a Minor fix is a signal. Check whether the sibling arm shares the cause. Here it did, and a later seat raised it.

Verify still present before acting: Grep `sheetNext` and `c.total - c.mastered - waiting` in `lib/components/pages/quiet_room_mastery/core_skills.dart`. Read at the `_refinery` worktree whose branch ref equals `8d3ec59`, the second parent of the landed merge (rung 2).
Related: [[the-core-skill-kanji-row-has-no-count-because-item-kind-has-no-kanji-and-the-plan-bars-a-model-change]], [[a-gate-with-one-not-open-branch-states-the-wrong-reason-for-locked-and-done-skills]].

> archived 2026-12-23: resolved — moved to archive
