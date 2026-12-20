---
name: land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools
description: A refinery check that runs the rules npm script without npm ci reaches the global Java 21 firebase CLI
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-5
  type: project
  keywords: [land gate, gate_failed, introduced, firebase-tools, Java 21, JDK 17, rules-tests, npm ci, lockfile, global binary, node_modules, refinery provision, held:land-failed, end-state check, unverified row]
  provenance: agent-unverified
  slug: land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools
  phase: 5
  tags: [war, gate, firebase, hypothesis]
  created: 2026-11-19
---

Phase 1 of jp-web-sync landed both tasks but held with `held:land-failed` (`gate_failed`, class `introduced`).
Nothing was pushed, and the base branch stayed at 47045f2.

Evidence:
- The failing step was `npm --prefix firebase/rules-tests test`.
- Its error was "firebase-tools no longer supports Java version before 21". The refiner host has JDK 17 only.
- The failure reproduced on a second run with a fresh TMPDIR.
- The base has no `firebase/rules-tests` directory, so that gate step is vacuously green there. A first emulator-backed test therefore turns an unseen gap into an "introduced" failure.
- The same suite ran green in the task 2 gate (`# pass 21`, `# fail 0`).

Resolved cause (supersedes the earlier hypothesis): the `_refinery` worktree never ran `npm ci` in `firebase/rules-tests`.
The pinned `firebase-tools` 13.35.1 (works on Java 17) was absent, so `npm` ran the GLOBAL firebase CLI 15.30.2, which needs Java 21.
Ruled out: a code defect (the suite is green with the pinned binary) and a flaky run (it reproduced).
Fix that worked: the gate clause now runs `npm ci --prefix firebase/rules-tests` and `npm install --ignore-scripts --no-save` in each functions codebase before the suite.
The Lead then completed the land by the escalation-completion recipe: merge 6ee0ee3, gate green (flutter 1031, pytest 521, rules 21/21), land-advance exit 0.

Rule: a gate step that runs an npm script must install that package's lockfile first.
If it does not, the script silently resolves a global binary of another version. Installing JDK 21 on the host was not needed.
The same cause turned End state 5 and 17 check artifacts red (`unverified`, not `unmet`), so those rows stay open until a rerun.

Phase 5 recurrence (learning-mastery-build): the land gate and the task gate were green (`# pass 45`, `# fail 0`, `storage` in the `--only` list). The separate end-state check artifact for the goals and course rules row (End state 13) ran the bare `npm --prefix firebase/rules-tests test` and ended on the same Java 21 error.
At the end of the run the refinery tree held no `firebase/rules-tests/node_modules` with `firebase-tools` (Glob found none), while `firebase/rules-tests/package.json` pins `firebase-tools` 13.35.1. So the end-state check is a second command path that the gate's install clause does not cover.
The gate audit marked the row `unverified`, not `unmet`, and used the task gate log as soft corroboration only. The row still needs a rerun that installs the pin first.
Rule for an end-state check that names an npm script: give it the same `npm ci` clause the gate has, or the row stays `unverified` however green the gate is.

Recurrence in plan sheet-upload-and-extraction phase 1: the task gate and the integrated-tip gate were green (`# pass 73`, `# fail 0`). End state 1 ran the bare `npm --prefix firebase/rules-tests test` as an end-state artifact at the landed tip 85407d0 and ended `exit_code: 1` on "firebase-tools no longer supports Java version before 21".
All three gate-audit seats attested End state 1 `unverified`, not `unmet`, and cited the green gate log as corroboration only. No `firebase/` file differed between the gate head and the tip.
This is the third plan to show it, so the fix belongs in the end-state check runner, not in each plan. Until then, expect the rules row to stay `unverified` in every phase that lands a rules task.

Fourth sighting, same plan, the rerun of phase 1: End state 1 again ran the bare rules script at tip 7896f3a and ended on the Java 21 error. The task 2, task 16 and integrated-tip gates were green (`# pass 73`, `# fail 0`). The gate audit again attested `unverified`, not `unmet`.

Related: [[rules-test-ci-job-installs-function-codebases-without-lockfile-or-token-limits]], [[recovery-relaunch-can-hold-on-pin-transfer-finish-by-hand]], [[end-state-check-naming-a-later-phase-test-stays-unverified]].
Grounding: phase 1 read at the refinery worktree attached to `integration/jp-web-sync/phase-1`, tip 74c4260 (rung 2). Phase 5 absence read at the `_refinery` worktree of the learning-mastery run (HEAD 3bf9852); the red log itself comes from the gate audit text, not a read by this servitor.
