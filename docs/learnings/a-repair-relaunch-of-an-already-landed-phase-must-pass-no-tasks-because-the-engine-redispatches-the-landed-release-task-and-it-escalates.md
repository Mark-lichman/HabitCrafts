---
name: a-repair-relaunch-of-an-already-landed-phase-must-pass-no-tasks-because-the-engine-redispatches-the-landed-release-task-and-it-escalates
description: "A repair relaunch that passes the whole phase DAG re-runs the landed task and ends held."
metadata:
  type: project
  keywords: [repair relaunch, recovery relaunch, held:escalation, tasks empty, seeded rows, redispatch landed task, release task, phone install, green CI, hand land]
  provenance: agent-unverified
  slug: a-repair-relaunch-of-an-already-landed-phase-must-pass-no-tasks-because-the-engine-redispatches-the-landed-release-task-and-it-escalates
  phase: 6
  tags: [war, relaunch, process, two-trees-and-design-gaps]
  created: 2026-12-30
---

Fact: after all six phases landed, PR 669 CI failed. The Lead relaunched phase 6 as a repair run (runId f366e2b5-46f0-4006-9561-86b785a75efe) and passed the full phase DAG, including task 6.1.

Task 6.1 was already landed. The engine ran it again. It escalated because the phone install waits for green CI. The run ended `held:escalation` even though both repair tasks (seed-2, seed-3) merged at integration 57867ab.

Rule: at a repair relaunch of an already-landed phase, pass `tasks: []` plus the seeded repair rows. Do not pass the landed task.

Recovery used: the operator ruled on the mask change (adjudication row 41), and the Lead landed 57867ab by hand as b6a1412 on the working branch. The full gate, dart format and `tool/check_standards_counts.sh` were green on b6a1412.

Evidence level: the sequence comes from the Lead's report. I did not re-read the engine. This is a process note, not a code referent.

Related: [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]], [[two-carried-rows-for-one-fix-in-twin-files-become-two-tasks-and-one-escalates-empty]].
