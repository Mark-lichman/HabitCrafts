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

Rule: any step that runs an npm script must install that package's lockfile first.
If it does not, the script silently resolves a global binary of another version.

The case: `firebase/rules-tests/package.json` pins `firebase-tools` 13.35.1, which runs on Java 17.
A step that runs the bare `npm --prefix firebase/rules-tests test` with no `node_modules` reaches the global firebase CLI, which needs Java 21.
It fails with "firebase-tools no longer supports Java version before 21". Installing JDK 21 is not the fix.

Fixed: the WAR land gate now runs `npm ci --prefix firebase/rules-tests` (and installs each functions codebase) before the suite. CI does the same in `.github/workflows/ci.yml`, job `firestore-rules-tests`.

Still open: the end-state check runner is a second command path, and it still runs the bare script. Seen four times across three plans (jp-web-sync phase 1, learning-mastery-build phase 5, sheet-upload-and-extraction phase 1 and its rerun).
Each time the gates were green and the rules end-state row stayed `unverified`, not `unmet`.
The fix belongs in the end-state check runner, which lives in the WAR plugin, not this repo. Until then, give any end-state check that names an npm script the same `npm ci` clause, or expect the rules row to stay `unverified` in every phase that lands a rules task.

Related: [[recovery-relaunch-can-hold-on-pin-transfer-finish-by-hand]], [[end-state-check-naming-a-later-phase-test-stays-unverified]].
