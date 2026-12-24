---
name: an-opm-fix-that-sweeps-only-the-named-links-leaves-the-same-link-kind-error-on-sibling-pairs-for-a-guard-that-reads-no-link-kinds
description: Task 9 drew six audit rounds because each OPM fix cleared only the named links and the test reads few link kinds
metadata:
  type: project
  keywords: [OPM, opm-goals.gen.js, opm-goals.drawio, opm-goals.md, consume link, effect link, instrument link, read-only input, object-to-object link, opm_goals_sync_test, sweep, fix round]
  provenance: agent-unverified
  slug: an-opm-fix-that-sweeps-only-the-named-links-leaves-the-same-link-kind-error-on-sibling-pairs-for-a-guard-that-reads-no-link-kinds
  phase: 3
  tags: [docs, opm, audit, sweep, test-guard]
  created: 2026-12-10
---

Task 9 added the starter tree to the goals OPM page: `docs/opm-goals.gen.js` (generator), `docs/opm-goals.drawio` (generated), `docs/opm-goals.md` (OPL sentences) and `test/opm_goals_sync_test.dart`.
It took six commits. Each audit round found the same class of error, a wrong link kind, on a new pair.

The class: a process both consumes and affects one object, a read-only input drawn as consumed, an OPL sentence with no drawn link, and a link joining two objects with no process.
Round 2 removed a consume plus effect pair on Skill Status Judging. Round 4 found the same pair on Starter Tree Reviewing, and the final audits still listed it as an absorb finding.
Round 3 fixed Big Goal, Course and Study Record as read-only. Round 4 found Course Files and Course Cache. Each fix named its titles and did not grep the whole generator.
Every round's "Ignore for now" list named the next round's finding.

Why the test did not catch it: `test/opm_goals_sync_test.dart` checks the fresh-run equality, template ids and labels, the Proposed Skills and Starter Template links, a `readOnly` set of objects, and the bold OPL names. It reads no per-pair rule.
This repeats [[opm-sync-guard-covers-stages-not-edges]] for the goals diagram.

Rule: when a fix removes one wrong link kind, list every `edge(...)` call in the generator and check each one against the rule before commit. A cheap guard is a test that no process and object pair carries both consume or result and effect.
Rerun `node docs/opm-goals.gen.js` and commit the regenerated `.drawio`, or the fresh-run test fails.

Phase 4 update (Task 12, ruling #369): the cheap guard now exists. `test/opm_goals_sync_test.dart` has the test `every procedural link has a process at one end`. It checks every link but an aggregation link, and asserts the consume and result subset is non-empty. Task 12 fixed the three links that joined two objects with no process.
A prose claim outlived its link. `docs/opm-goals.md` said Course Files and Course Cache are drawn only as instrument links, with the reason that reloading copies a file. That reason belonged to the deleted Course Cache to catalog instrument link. The audit absorbed it, and the tip now says Course Cache draws no link out. When a fix deletes a link, grep the prose reasons for it, not only the edges.
The same class returned in the phase 4 polish pass: the new Day Placing clause names Small Goals as an input, and no page draws that link. The audits left it as a deliberate note, because the sync test reads process names and link kinds, not which objects a sentence names. See [[a-doc-clause-that-says-open-skill-must-name-the-locked-skills-the-code-counts]].
Verify before acting: Grep `every procedural link` in `test/opm_goals_sync_test.dart` @ phase 4 (landed tip, rung 2).

The phase 3 audit finding was not re-read: that part is recorded as a pattern, not a live instance. Verify before acting: Grep `edge('consume'` in `docs/opm-goals.gen.js`.
Provenance note: landed-tip grounding failed at rungs 1 to 3 (cwd HEAD is an older branch, the `_refinery` worktree was reaped). Facts come from the pinned audit verdicts for Task 9.

> archived 2026-12-23: resolved — moved to archive
