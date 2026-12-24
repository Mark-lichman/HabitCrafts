---
name: a-slice-that-says-to-cite-a-bare-plan-label-fails-the-opm-label-guard-because-two-plans-share-the-label-number
description: "A bare (D17) in the sheet OPM fails the label guard, so the citation names the plan, because two plans on one date both hold a D17."
metadata:
  type: project
  keywords: [D17, _bare_plan_labels, test_sheet_opm_labels_name_their_plan, docs/opm-sheet-extraction.md, plan label, picture-only cue, test_opm_sync, bare label, plan citation]
  provenance: agent-unverified
  slug: a-slice-that-says-to-cite-a-bare-plan-label-fails-the-opm-label-guard-because-two-plans-share-the-label-number
  phase: 3
  tags: [gotcha, docs, opm, sheet-upload-and-extraction]
  created: 2026-12-20
---

Late-fix p3-latefix-3 added a bullet to `docs/opm-sheet-extraction.md` about picture-only cues. Its slice said to end the bullet with a bare `(D17).`.
`test_sheet_opm_labels_name_their_plan` in `pipeline/jp/tests/test_opm_sync.py` scans the whole OPM for a D label with no plan date in its parenthesis, and a bare label fails it.

The worker wrote `(plan 2026-12-16 sheet-upload-and-extraction, D17)`. Two plans dated 2026-12-16 each hold a D17 row: lessons-and-learning-tree (Voices) and sheet-upload-and-extraction (Picture-only cues). The slug removes the doubt.
Two audit seats accepted this as the smallest change that meets both slice lines.

Rule: a slice that tells a worker to cite a decision label must name the plan, with its date and slug. Two plans can share a date and a label number.
Left as is: the Python and JS validator texts (`pipeline/jp/lean.py` and `firebase/sheet_functions/lean.js`) cite a bare `(D17)`. They are the contract text the model reads, and `lean.test.js` pins the two copies together, so a change there belongs to a contract task.
The drawn Item Mining box in `docs/opm-sheet-extraction.gen.js` still says "copy what the page prints" with no picture-cue exception. The sync tests compare bold names and open questions only, so they cannot catch that lag.

Grounding: not read at the landed tip. No rung reached it: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. The claims rest on audit rationale at pin f302aae. Verify still present before acting: Grep `_bare_plan_labels` in `pipeline/jp/tests/test_opm_sync.py`.

> archived 2026-12-23: resolved — moved to archive
