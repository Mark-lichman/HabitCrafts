---
name: orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates
description: A dead sibling gate left an emulator on port 8080 and blocked every task merge, twice in phase 1
metadata:
  type: project
  keywords: [port 8080, Firestore Emulator, port taken, java.exe orphan, rules-tests, gate_failed environment, environment-proceed, hard escalate, dep-failed, taskkill, sibling gate, concurrent merge, held:escalation, port 8086]
  provenance: agent-unverified
  slug: orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates
  phase: 1
  tags: [war, gate, environment, firebase, windows, recurrence]
  created: 2026-12-01
---

Plan learning-mastery-build, phase 1. It happened twice in the same phase, so treat it as a standing hazard of this machine.

First run: task 2 passed audit but never merged. Its gate failed twice at the last stage, `npm --prefix firebase/rules-tests test`.
The log read "Port 8080 is not open on localhost, could not start Firestore Emulator" then "port taken". Every earlier stage was green: flutter, pytest and the node tests.

Evidence from the merge reports, not re-read by me: a `java.exe` ran the Firestore emulator jar on 127.0.0.1:8080. Its parent process was gone. Its `--rules` path pointed into the sibling worktree of task seed-2.
Port 8080 is the fixed Firestore port in `firebase/firebase.json`. Sibling task gates share it, so a gate that dies leaves the next gate without a port.
Refute pass: the merge of task 5 stopped that one process and re-ran the whole gate. It went green, exit code 0. So the failure was port occupancy, not task code.

Cost: the engine allows one environment-proceed retry. The second environment failure hard-escalates. Task 2 escalated, and tasks 3, 4 and 6 failed as dependents.
The phase then held with the fold rewrite, the check scheduler and the daily lesson unlanded. End states 2 to 7 stayed unverified.
The worker could not clear the port. The permission classifier denied `taskkill` as destructive.

Second run (recurrence, same phase, seed tasks): java.exe PID 49068 held 8080 from about 10:00. Its `--rules` path was the p1-seed-15 worktree and its parent was dead. A second orphan held port 8086 for p1-seed-16.
Seed-7, 8, 9, 12, 13, 14 and 16 each passed flutter, pytest and node tests, then failed the rules step twice. Each hard-escalated. Seed-15 ended as an error because its worker could not stop the orphan. Seed-17 escalated on the same cause.
Nine approved tasks stayed unmerged and the phase held. The echo of the first run's lesson did not prevent it: no step frees the port before concurrent merges start.
Hypothesis, not proven: the orphan came from the seed-15 task's own gate, which died and left its emulator. Workers did not check the process list for a leak before they started.

Third run (relaunch, same phase): java.exe PID 38304 held 8080 from 3:48 PM and was still listening more than 2 hours later. Its `--rules` path was again the p1-seed-15 worktree and its parent PID was dead.
Seed-7, 8, 9 and 13 each failed the rules step twice and hard-escalated. Seed-12 escalated at pin transfer. A base re-run of the rules gate at the integration base failed the same way, which ruled out the task diffs.
Seed-14, 15, 16 and 17 then merged with a green rules step (`# pass 25`, `# fail 0`), so the port had freed between gates. The seed-15 and seed-16 workers had reported that the rules tests could not run. The refiner's captured gate log said otherwise, and the log rules.
Rule: trust the stamped gate log over a worker's "could not run" note, and do not leave an approved task unmerged for a port that frees on its own.
Open question: the orphan seems to appear when a task's own gate ends early. No step checks the process list before concurrent merges start.

Do this before a fresh dispatch: find the process that listens on 8080 and 8086 and check its parent. If the parent is dead, stop it by hand, then confirm the port is free.
A base re-run cannot tell this apart from baseline debt. The workers classified it environment without one, and that was right.
Related: [[rules-delete-cascade-test-timed-out-once-while-adc-needed-reauth]] is another environment-class rules-gate failure. [[a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict]] is a third.

Verify still present before acting: `"port": 8080` in `firebase/firebase.json` @ phase 1 (read at the refinery worktree rung, integration tip 51e2c2e). The process claims are agent-unverified.
