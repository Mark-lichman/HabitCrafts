---
name: help-text-that-states-a-rule-for-a-stage-or-a-count-must-hold-for-every-source-that-lands-in-it-since-seed-also-holds-starter-items-and-the-water-count-also-holds-surprise-checks
description: "A tree note that defines a stage or a count taught a wrong rule because a second source feeds the same stage or count."
metadata:
  type: project
  keywords: [tree guide, help in place, stage line, Seed, water count, surprise check, Mastered resurface, learner note, wrong rule, null maps to seed]
  provenance: agent-unverified
  slug: help-text-that-states-a-rule-for-a-stage-or-a-count-must-hold-for-every-source-that-lands-in-it-since-seed-also-holds-starter-items-and-the-water-count-also-holds-surprise-checks
  phase: 9
  tags: [tree, learner-strings, audit-resolved, pattern]
  created: 2026-12-24
---

Audit findings resolved in fix rounds before land, recorded as pattern, not live instances.

**Seed.** The How your tree grows page first said a Seed item "is on a sheet you added". But the stage mapping in `lib/quiet_room/tree/learning_tree.dart` turns any null or New state into Seed, whatever the material. Starter course items and the samples from the one question are Seeds too. The Sapling line also said every format is one leaf, though an item has one leaf per format it has.

**Water.** The Today water note first said a right review fills a leaf. The water count adds the practice and the keep entries. Keep entries are surprise checks and Mastered resurfaces, asked of items whose leaves are already full. A right surprise check counts as a check, not a leaf.

**Rule.** Before a learner note defines a stage or a count, list every producer that lands in it. Word the rule so it holds for all of them, or name each case. Read the mapping function, not the first example that came to mind.

**Check.** The fixed lines read "You have not met it yet. A lesson plants it." and "Get a review right with no help and your tree grows." The tests read the line through `treeTermNote`, so a reworded line needs no test edit.

Related: [[a-tree-redrawn-from-stage-growth-shows-a-mastered-item-after-a-miss-as-three-passed-checks-beside-a-band-that-reads-zero-of-three]] and [[a-count-shown-on-a-recommendation-and-on-the-saved-skill-must-share-one-cutoff-or-an-item-mastered-today-reads-two-ways]].

Note: a design row in `docs/design/lessons-and-learning-tree.md` says "A leaf fills as its format earns ticks". It is a true row about leaves, not about the water note, and the worker left it.
