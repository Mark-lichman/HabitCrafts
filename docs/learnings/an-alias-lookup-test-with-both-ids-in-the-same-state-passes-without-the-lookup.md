---
name: an-alias-lookup-test-with-both-ids-in-the-same-state-passes-without-the-lookup
description: "An alias test needs a state where the lookup changes the result."
metadata:
  type: project
  keywords: [alias test, vacuous test, test cannot fail, mutation check, merged word, stillLearning, fixture state, fallback lookup]
  provenance: agent-unverified
  slug: an-alias-lookup-test-with-both-ids-in-the-same-state-passes-without-the-lookup
  phase: 2
  tags: [testing, alias, pattern]
  created: 2026-12-31
---

A test put both the partner id and the merged-away id in Learning.
It counted the same number with the lookup and without it.
A second assertion returned early and never reached the function under test.

Rule: give the partner a state and give the aliased id no state.
Assert the result with the alias map.
Also assert the different result without the map.
Check that each assertion reaches the function that it names.

The audit finding was resolved in a fix round before land, so this is a pattern and not a live instance.

Related: [[the-merged-word-alias-reaches-state-reads-only-so-raw-id-goal-membership-reads-still-miss-the-partner]].
