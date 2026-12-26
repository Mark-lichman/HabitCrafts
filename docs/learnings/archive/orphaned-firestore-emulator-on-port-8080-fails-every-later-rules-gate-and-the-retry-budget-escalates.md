---
name: orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates
description: A leftover emulator on port 8080 blocked every later rules gate
metadata:
  type: project
  keywords: [port 8080, Firestore Emulator, port taken, java.exe orphan, rules-tests, gate_failed environment, environment-proceed, hard escalate, dep-failed, taskkill, sibling gate, concurrent merge, held:escalation, port 8086]
  provenance: agent-unverified
  slug: orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates
  phase: 1
  tags: [war, gate, environment, firebase, windows, recurrence]
  created: 2026-12-01
---

Rule: port 8080 is the fixed Firestore emulator port in `firebase/firebase.json`, and sibling task gates share it. A gate that dies can leave an orphaned `java.exe` emulator listening on 8080 (or 8086), with a dead parent. Every later rules gate (`npm --prefix firebase/rules-tests test`) then fails with "port taken", after flutter, pytest and node tests all pass.

Cost: the engine allows one environment-proceed retry. The second environment failure hard-escalates, and dependents fail. In learning-mastery-build phase 1 this held the phase three times, leaving up to nine approved tasks unmerged. The permission classifier denied the worker's `taskkill` as destructive, so workers could not clear it.

Evidence (agent-unverified): each orphan's `--rules` path pointed into a sibling task's worktree (seed-2, then p1-seed-15). Stopping the orphan and re-running the gate went green, so the cause was the port, not task code. In one run the port freed on its own between gates.

**Why:** No step frees the port before concurrent merges start. Recording the lesson once did not stop it from recurring.

**How to apply:**
- Before a fresh dispatch, find the process that listens on 8080 and 8086 and check its parent. If the parent is dead, stop it by hand, then confirm the port is free.
- Trust the stamped gate log over a worker's "could not run" note. Do not leave an approved task unmerged for a port that has freed.
- Classify it as environment. A base re-run cannot tell it apart from baseline debt.

Related: [[rules-delete-cascade-test-timed-out-once-while-adc-needed-reauth]] and [[a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict]] are other environment-class gate failures.

> archived 2026-12-26: resolved — moved to archive
