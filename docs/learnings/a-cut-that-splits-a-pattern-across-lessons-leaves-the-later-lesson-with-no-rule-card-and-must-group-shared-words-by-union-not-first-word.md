---
name: a-cut-that-splits-a-pattern-across-lessons-leaves-the-later-lesson-with-no-rule-card-and-must-group-shared-words-by-union-not-first-word
description: "Splitting an oversized pattern across lessons broke two per-lesson readers until the cut used a union of shared words and the rule-card reader borrowed from the sheet."
metadata:
  type: project
  keywords: [lesson cut, _splitBlock, _maxTries, rule card, ruleCardsOf, ruleCardsFor, split pattern, example set, union-find, lessonAddedDays, lesson_done, #568, kLessonMaxMinutes]
  provenance: agent-unverified
  slug: a-cut-that-splits-a-pattern-across-lessons-leaves-the-later-lesson-with-no-rule-card-and-must-group-shared-words-by-union-not-first-word
  phase: 1
  tags: [pattern, lessons, sheet-upload, navigation-and-journeys]
  created: 2026-12-23
---

Task 21 (#568) made the lesson cut a hard cap. A pattern, table or example set too big for one lesson now splits across lessons. The old cut never split one.

Two readers assumed that a lesson holds every try of its pattern.
1. The rule card rides only in the pattern's first unit. A later lesson of a split pattern held its fill and build tries and no rule card. The Rule button was gone, or it showed another pattern's card first. Late fix 21:2 made `ruleCardsOf` in `lib/quiet_room/lessons/lesson_tries.dart` take the sheet and borrow the rule cards of items the lesson holds. Both uses in `lib/quiet_room/lessons/lesson_session_widget.dart` pass `widget.sheet`.
2. `lessonAddedDays` in `lib/quiet_room/lessons/daily_choosing.dart` maps an item id to its first lesson only. An attempt in lesson N+1 of a split item stamps an added day on lesson N. The audit noted this and nobody changed it. It is not a live defect, only a shifted date.

Grouping bug, found in the first audit of Task 21. The first `_splitBlock` joined a pattern to an earlier group only through its first used word. Two patterns with crossed first words ran a pattern before a word it uses. The fix is a union-find over patterns that share any used word, so a pattern never runs before its words. `_splitBlock` in `lib/quiet_room/lessons/lesson_builder.dart` now holds it.

Doc drift followed the same change. `docs/design/lessons-and-learning-tree.md` and the pathways doc still said "never splits mid-pattern". A guard test reads the pathways doc, see [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Rule: when a cut can split a unit, list every reader that assumes one lesson holds the whole unit. Check rule cards, added days, done marks and the doc claim. Stale `lesson_done` marks on renumbered lessons were accepted by the operator with no migration.

Grounding: rung 4. No worktree held the landed tip f639e4d. The `_refinery` worktree of this run was read at f12c85e, the second parent of the land merge. The union-find and the borrowed rule cards were found there. Verify still present before acting: Grep `find(` in `_splitBlock` and `sheet:` in `ruleCardsOf`.
