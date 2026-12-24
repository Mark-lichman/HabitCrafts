---
name: hypothesis-a-new-rules-test-file-that-loads-the-storage-ruleset-races-course-rules-under-parallel-node-test
description: "Hypothesis, a second rules test file that loads storage rules may unload them under course_rules.test.js."
metadata:
  type: project
  keywords: [rules-tests, storage emulator, no Storage ruleset is currently loaded, node --test, parallel, storage/unauthorized, course_rules, initializeTestEnvironment, gate failed]
  provenance: agent-unverified
  slug: hypothesis-a-new-rules-test-file-that-loads-the-storage-ruleset-races-course-rules-under-parallel-node-test
  phase: 3
  tags: [onboarding, rules-tests, hypothesis, gate]
  created: 2026-12-12
---

This is a hypothesis, not a proven cause.

What happened: the Task 7 branch added `firebase/rules-tests/materials.test.js`.
The land gate then failed twice on `course_rules.test.js` with `storage/unauthorized`.
The emulator log said "no Storage ruleset is currently loaded".
The failing tests were "the owner reads and writes their own course" in run 1, and that test plus "another signed-in user can neither read nor write them" in run 2.
At the phase base the rules suite was green (49 of 49). At the task tip a fresh shell run once passed (58 of 58).
The first gate failure was first classed `environment`. The re-run failed again and was reclassed `introduced`.

Evidence for the guess:
- `firebase/rules-tests/package.json` runs `node --test` with no concurrency flag, so test files run in parallel against one emulator.
- At the phase 3 landed tip, only `course_rules.test.js` passes a `storage:` block to `initializeTestEnvironment`.
- The new file also loads the same storage rules in its `before()` hook (per the gate report).

Update at the phase 3 landed content: the relaunch made the rules suite serial, and the gate passed.
- `firebase/rules-tests/package.json` now runs `node --test --test-concurrency=1 --test-reporter=tap`.
- The integrated-tip gate log shows the rules suite at 58 of 58, `# fail 0`, with both `course_rules` storage tests ok. Task 7, 19, 20 and 9 gate logs show it green too.
- This is evidence that serial runs cure the failure. It is still not proof of the cause, because no one ran the two files apart to isolate the race.
- Keep `--test-concurrency=1`. A new rules test file that loads a ruleset must not remove it.

Not done: no one ran the two files apart to isolate the race. The gate report calls the race a diagnosis from logs.

If this recurs:
- Run `course_rules.test.js` and the new file separately before changing either one.
- If they pass apart, serialize the files with `--test-concurrency=1`, or drop the `storage:` block from the new file.
- Do not treat a first red on this step as environment noise. It reproduced in a fresh shell.

Absence-note (first write, stale): `materials.test.js` was not at the earlier tip because Task 7 had not landed. Task 7 landed later in phase 3, and the new file's content is still unread here. Grounded by rung 2 (refinery worktree HEAD on the phase branch at the landed tip).
Related: [[orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates]], [[land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools]].

> archived 2026-12-23: resolved — moved to archive
