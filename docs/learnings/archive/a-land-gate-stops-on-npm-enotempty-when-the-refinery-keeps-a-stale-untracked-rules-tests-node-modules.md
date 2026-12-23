---
name: a-land-gate-stops-on-npm-enotempty-when-the-refinery-keeps-a-stale-untracked-rules-tests-node-modules
description: "The phase 3 land gate stopped on npm ENOTEMPTY in firebase/rules-tests/node_modules, and removing that untracked directory let the rerun pass."
metadata:
  type: project
  keywords: [ENOTEMPTY, npm ci, firebase/rules-tests, node_modules, land gate, refinery, stale untracked directory, rerun, gate artifact, land-phase]
  provenance: agent-unverified
  slug: a-land-gate-stops-on-npm-enotempty-when-the-refinery-keeps-a-stale-untracked-rules-tests-node-modules
  phase: 3
  tags: [gate, refinery, npm, windows, design-update]
  created: 2026-12-09
---

Hypothesis note from the land-phase detail, not re-run by the servitor. Referent not re-checked: the `_refinery` worktree no longer shows the failed run, so verify before acting.

At the design-update phase 3 land, the first full gate run in the dispatch stopped on an `npm` `ENOTEMPTY` error in `firebase/rules-tests/node_modules`. The refinery tree held a stale untracked `node_modules` from earlier gate runs. The land worker removed that untracked directory and re-ran the whole gate into a fresh artifact. The second run exited 0 at the merge commit `393f724`.

Earlier task merges in the same phase had needed a provision re-run because the tree marker was stale. The land gate runs the same full gate as each task merge, so a leftover install tree can fail the land after every task merge passed.

If a land gate fails on `ENOTEMPTY` or a half-removed `node_modules`:
- Read the gate log for the npm path first.
- Remove only the untracked `node_modules` named in the error, never a tracked path.
- Re-run the full gate into a new artifact. Do not splice the two logs.

Related: [[land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools]], [[orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates]].

Grounding: the cause is the land worker's own account in the audit log, not a servitor read. Rung 2 reached the `_refinery` worktree at `5f6668a`, which is the content of the landed tip, but the failed run left no trace there.

> archived 2026-12-23: resolved — moved to archive
