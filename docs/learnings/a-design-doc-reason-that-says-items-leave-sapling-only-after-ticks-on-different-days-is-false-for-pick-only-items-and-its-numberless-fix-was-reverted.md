---
name: a-design-doc-reason-that-says-items-leave-sapling-only-after-ticks-on-different-days-is-false-for-pick-only-items-and-its-numberless-fix-was-reverted
description: "Answer 4 of the lesson end design doc still claims items leave Sapling only after ticks on different days, which is false for pick-only items."
metadata:
  type: project
  keywords: [lesson end, what grew, answer 4, planted today, kFormatCreditsNeeded, pick-only item, Sapling, rule numbers stay in code, design doc reason]
  provenance: code-verified
  slug: a-design-doc-reason-that-says-items-leave-sapling-only-after-ticks-on-different-days-is-false-for-pick-only-items-and-its-numberless-fix-was-reverted
  phase: 1
  tags: [design-doc, lesson-end, guardrail, forward-revert]
  created: 2026-12-31
---

At the phase 1 landed tip, answer 4 in `docs/design/lessons-and-learning-tree.md` gives this reason.
A lesson's items leave Sapling only after ticks on different days (`kFormatCreditsNeeded`).
That claim is false for an item whose only format is pick.
`kFormatCreditsNeeded` in `lib/components/pages/quiet_room_mastery/attempt.dart` needs 1 for pick and 3 for hear, say and write.
The templates choose, card, transitive, intransitive and cell all map to pick.
A pick-only item leaves Sapling on one right answer, so it can reach Young tree in a first run.

The audit raised this in rounds 1, 3 and 4.
The round 1 fix wrote the tick numbers into the doc.
Round 2 rejected that fix, because the doc banner says code owns every rule number and the doc names constants, never values.
The revert brought back the original inexact clause, and the final approve left it as an absorbed Minor.

The fix must be numberless and must not say "only".
Example: most items need right answers on more than one day to leave Sapling.
The "Planted today" copy has the same hole.
Its trigger is "no item reached Young tree", and a first run can hold items planted earlier.
Task 4.1 builds this copy, so test the case where the lesson plants nothing new.

Related: [[help-text-that-states-a-rule-for-a-stage-or-a-count-must-hold-for-every-source-that-lands-in-it-since-seed-also-holds-starter-items-and-the-water-count-also-holds-surprise-checks]].

Locate-cue: verify still present before acting. Found at `docs/design/lessons-and-learning-tree.md` (answer 4, "The lesson end") and `lib/components/pages/quiet_room_mastery/attempt.dart` @ phase 1 landed tip.
