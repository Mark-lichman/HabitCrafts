---
name: the-end-card-words-today-line-kept-the-old-words-predicate-after-the-words-bar-switched-to-count-own-sheet-words
description: "A rule change to the Words count missed the end card's Words +N today line until a phase-close fix."
metadata:
  type: project
  keywords: [countsToWords, onWordSheet, wordsToday, sessionMomentsOf, end card, Words bar, own-sheet words, count predicate, two counters]
  provenance: code-verified
  slug: the-end-card-words-today-line-kept-the-old-words-predicate-after-the-words-bar-switched-to-count-own-sheet-words
  phase: 3
  tags: [count-rule, sweep, resolved]
  created: 2026-12-28
---

Task 3.3 (PIN-18) made `coreSkillsOf` count own-sheet items toward Words, Kanji and Grammar by kind.
It added `countsToWords` in `core_skills.dart`.
The session end card counted "Words +N today" with the older `onWordSheet`, which needs a course lesson.
So an own-sheet word added to the Words bar and not to the end card.

The audit found it as a Minor and rode it into the phase-close fix (late-fix 3.3).
At the land, `sessionMomentsOf` in `session_widget.dart` uses `countsToWords`.

The pattern: one quantity, two counters, two predicates.
When a task changes the rule for a count, grep every counter of that quantity by the old predicate name.
The worker saw this site and left it, because the plan's Files list did not name it.
A phase-close sweep is the place to carry such a site.

One consumer still uses `onWordSheet`: `lib/quiet_room/goals/goal_setup_widget.dart`. Whether it should follow the Big tree rule was not ruled in this phase.

Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]].

Locate cues, verify still present before acting: `countsToWords` and `onWordSheet` in `lib/components/pages/quiet_room_mastery/core_skills.dart`; `countsToWords` use in `lib/components/pages/quiet_room_mastery/session_widget.dart` @ phase 3 land.
