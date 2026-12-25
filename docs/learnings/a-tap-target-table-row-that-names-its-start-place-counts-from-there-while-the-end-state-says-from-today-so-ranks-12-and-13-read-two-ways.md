---
name: a-tap-target-table-row-that-names-its-start-place-counts-from-there-while-the-end-state-says-from-today-so-ranks-12-and-13-read-two-ways
description: "Ranks 12 and 13 meet their tap targets only when counted from the place the table names, not from Today."
metadata:
  type: project
  keywords: [journey_taps_test, ranked paths, tap count, rank 12, rank 13, from a lesson page, from Search, End state 1, start place, plan ambiguity]
  provenance: code-verified
  slug: a-tap-target-table-row-that-names-its-start-place-counts-from-there-while-the-end-state-says-from-today-so-ranks-12-and-13-read-two-ways
  phase: 10
  tags: [navigation-and-journeys, plan-ambiguity, tests, journeys]
  created: 2026-12-25
---

The plan's End state 1 and the amended Purpose say "from signed-in Today, ranks 1 to 15 each take at most their target taps". The Ranked paths table rows carry their own start place: rank 9 "in a lesson session", rank 12 "2 from a lesson page", rank 13 "3 + typing, from Search".

Counted from Today with every tap, rank 12 takes 3 taps and rank 13 takes 4 taps plus typing. Both miss the table target. Counted from the named place, each takes 2 and passes.

Task 15 reads the table literally. `test/journey_taps_test.dart` starts on Today, taps to the named place, asserts the lead-in (1 tap to the lesson page, 2 taps to Search), and then counts from there. The header says so. The auditors accepted it as plan-faithful, because the red-team row scopes the Purpose to "each task's target in the Ranked paths table".

Rank 8 also says "from a lesson page" but its walk counts from Today (All parts, then the toggle = 2). That is stricter than the table and still passes. The header names ranks 9, 12 and 13 and then rank 8 as the stricter case.

No operator ruling says which anchor the targets mean. If the operator means Today, ranks 12 and 13 each need an app change that removes one tap.

Rule for plan authors: when a table row names its own start place, End state wording must say "counted from the place the row names", or the check and the prose disagree.

Locate cue: verify still present before acting. Found at `test/journey_taps_test.dart` (the file header and the rank 12 test, which asserts `Today reaches a lesson page in one tap`) @ phase 10.

Grounding: read from the `_refinery` worktree of this run, whose HEAD equals the landed tip 1ca6c06 (rung 2).

Related: [[on-a-welcome-back-day-the-welcome-card-replaces-the-practice-card-so-the-discuss-with-mari-link-is-gone-and-rank-10-takes-two-taps]].
