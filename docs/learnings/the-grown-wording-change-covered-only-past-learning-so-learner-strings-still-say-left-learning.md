---
name: the-grown-wording-change-covered-only-past-learning-so-learner-strings-still-say-left-learning
description: "Learner strings still said left Learning beside the new grown counts at the phase 3 land."
metadata:
  type: project
  keywords: [grown wording, left Learning, past Learning, kNotReadyLine, plain words, tonight card moved line, grown_wording_test, synonym sweep]
  provenance: code-verified
  slug: the-grown-wording-change-covered-only-past-learning-so-learner-strings-still-say-left-learning
  phase: 3
  tags: [wording, goals, lesson-end-and-fixes, plan-mismatch]
  created: 2026-12-31
---

The plan rule named only the phrase "past Learning" (PIN-3, End state 3).
Phase 3 replaced that phrase with "grown" on the goal screens.
At that land, `test/grown_wording_test.dart` rejected only that one phrase, so it passed with the second phrase in place.

These learner strings said "left Learning" at the phase 3 land:

- `kNotReadyLine` in `lib/quiet_room/goals/self_assessment_widget.dart`.
- `statusLine` for a ready skill in `lib/quiet_room/goals/goal_tree_widget.dart`.
- The C4 check text in `lib/quiet_room/goals/goal_checks.dart`.
- The done card's moved line in `lib/components/pages/quiet_room_mastery/tonight_card.dart`.

Phase 4 (Tasks 4.3 and 4.4) changed each of these strings to say grown.
Mark ruled that wording on 2026-12-31 (RULE-13 of `docs/plans/2026-12-30-lesson-end-and-fixes.md`).

Skill detail shows the "grown" count and `kNotReadyLine` on one screen.
One audit seat raised the three goal-screen strings as an ask, and the tonight card line was not part of it.

If a task renames a learner term, grep every synonym of the old term, not only the phrase the plan quotes.

Related: [[a-five-phrase-sweep-for-lesson-meaning-missed-previous-lesson-next-lesson-finished-lessons-and-a-journeys-heading]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Locate-cue: verify still present before acting. Grep `lib` for `left Learning` in string literals; read at landed tip 436a351.
