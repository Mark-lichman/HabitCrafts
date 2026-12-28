---
name: sd4-skill-mapping-reads-small-goals-for-the-course-item-rule-but-draws-no-small-goals-input-and-the-sync-test-cannot-see-it
description: "SD4 Skill Mapping matches course items to small goals, yet its requires list and drawing hold no Small Goals input."
metadata:
  type: project
  keywords: [SD4, Skill Mapping, Small Goals, course item, D3, opm-sheet-extraction, test_opm_sync, drawio, requires link, itemIds]
  provenance: code-verified
  slug: sd4-skill-mapping-reads-small-goals-for-the-course-item-rule-but-draws-no-small-goals-input-and-the-sync-test-cannot-see-it
  phase: 1
  tags: [opm, docs, open-gap]
  created: 2026-12-28
---

Task 1.6 added the D3 course item rule to SD4 of `docs/opm-sheet-extraction.md`. A course item joins the small goal that lists its catalog id. An unmatched course item joins no sheet skill and does not vote.

That rule reads Small Goals. The Skill Mapping bullet at SD4 says it requires only Learner Items, Core Skills and Skill Sort. The drawn SD4 has no Small Goals edge either.

`pipeline/jp/tests/test_opm_sync.py` compares bold names and open questions. It reads no link kinds, so it cannot see this gap. The added sentence uses no bold name.

The fix rounds left it open on purpose. A real fix needs a new SD4 node, an edge, and a run of `node docs/opm-sheet-extraction.gen.js`. No later task lists these two docs.

A second, smaller gap sits beside it. The invoke bullet still reads "for an item with no small goal". Audit asked for "an own-sheet item with no small goal". The next sentence resolves it, so the doc is right if read whole.

Rule: the next plan that touches SD4 should add Small Goals to the requires list and draw the edge. Then it regenerates the drawio.

Locate: `docs/opm-sheet-extraction.md` (SD4, Skill Mapping bullets) and `docs/opm-sheet-extraction.gen.js`. Verify still present before acting. Read at the phase 1 refinery worktree, integration tip cf227f4.

Related: [[opm-sync-guard-covers-stages-not-edges]], [[an-opm-fix-that-sweeps-only-the-named-links-leaves-the-same-link-kind-error-on-sibling-pairs-for-a-guard-that-reads-no-link-kinds]].
