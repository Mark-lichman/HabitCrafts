---
name: an-enforced-by-line-can-name-a-shell-or-node-test-that-no-ci-job-runs-so-ci-stays-green-on-the-drift-it-promises-to-catch
description: "Two standards.md Enforced by lines name tests that only the WAR land gate runs, not CI."
metadata:
  type: project
  keywords: [Enforced by, standards.md, CI gap, standards-checks, test.sh, standards_fence_doc, migrate_practice_days, module_map_placement, land gate, doc drift, S1, S10]
  provenance: code-verified
  slug: an-enforced-by-line-can-name-a-shell-or-node-test-that-no-ci-job-runs-so-ci-stays-green-on-the-drift-it-promises-to-catch
  phase: 2
  tags: [standards-enforcement, ci, docs, enforcement-gap]
  created: 2026-12-25
---

Phase 2 Task 9 gave each of the 13 rules in `docs/standards.md` an `Enforced by:` line.
The lines for S4, S6, S9 and S13 name a check and say the `standards-checks` job in `.github/workflows/ci.yml` compares its count.
The S1 line names `tool/standards_fence_doc.test.sh`. The S10 line names `tool/migrate_practice_days.test.mjs`.
No CI step runs either file. The `standards-checks` job runs only `tool/fence_positive_control.sh` and `tool/check_standards_counts.sh`.
`tool/module_map_placement.test.sh` (added by a late fix) has the same gap.

The WAR land gate does run them. The gate summary for the phase said "Every `*.test.sh` printed its OK line".
So a drift in the S1 paragraph, the S10 script or the module map placement is caught while a WAR run lands, and it is not caught on a plain pull request.
Two audit seats raised this as a Nit, because the lines do not claim CI runs the test and the Done when passed.
It stayed unfixed at land.

What to do next time:
- When a rule's `Enforced by:` line names a test, say where it runs, as the S4 line does.
- If the test should gate every pull request, add one line for it to `tool/standards_counts.txt` or one step to the `standards-checks` job. The job comment says a new check gets a counter line, not a step.
- Do not read "Enforced by" as "CI fails on it" for S1 and S10.

Related: [[a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow]].

Locate-cue: verify still present before acting. Read in the `_refinery` worktree on `integration/standards-enforcement/phase-2` (HEAD `78a76be`, the non-base parent of landed tip `881d1ad`, rung 2 by branch). `docs/standards.md` line 76 names `tool/standards_fence_doc.test.sh`. Grep of `.github/workflows/ci.yml` for `standards_fence_doc`, `migrate_practice_days` and `module_map_placement` finds nothing. The "land gate runs every `*.test.sh`" claim comes from the merge gate summary, not from a read of the gate script.
