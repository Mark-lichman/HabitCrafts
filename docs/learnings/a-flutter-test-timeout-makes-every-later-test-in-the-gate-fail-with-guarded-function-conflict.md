---
name: a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict
description: One 10 minute test timeout in a long gate run fails later widget tests that pass alone
metadata:
  type: project
  keywords: [TimeoutException, Test timed out after 10 minutes, Guarded function conflict, flutter test gate, widget test cascade, gate stall, environment class, mastery_debug_test, flaky gate, TMPDIR]
  provenance: agent-unverified
  slug: a-flutter-test-timeout-makes-every-later-test-in-the-gate-fail-with-guarded-function-conflict
  phase: 1
  tags: [war, gate, environment, flutter, flaky]
  created: 2026-12-02
---

Plan learning-mastery-build, phase 1, task seed-16, second merge gate. The flutter test stage ran about 170 minutes of wall clock, not the usual 45 seconds.
The first failure was `test/mastery_debug_test.dart`, 'the page an unreadable import says so and changes nothing': "Test timed out after 10 minutes".
Then 14 more failures followed in `mastery_debug_test`, `quiet_room_japanese_test`, `quiet_room_grammar_test`, `quiet_room_lesson_test` and `quiet_room_practice_test`. Each said 'Guarded function conflict. You must use "await" with all Future-returning test APIs.'
That message is the symptom of a test that was still pending when the next one started. It is a cascade from the first timeout, not 15 separate defects.

Evidence that it was not the task: the same five files passed alone at the task tip with a fresh `TMPDIR` (+174, all passed). They also passed at the integration tip in the refinery. The task diff touched only the plan builder wire fields and one wire test.
The worker classed it environment. A stall of this size points to the machine, for example a hung pump or a busy disk, though I have no primary evidence of the cause.

Second case, same phase, task seed-13 (environment-proceed gate): one test hung, `test/welcome_back_test.dart` 'Start opens the Review session on the return plan', "Test timed out after 10 minutes". Nothing else failed.
The file alone passed (8 of 8) at the task tip with a fresh `TMPDIR`. A second full `flutter test --timeout 120s` at the task tip passed (1561 tests). The base also passed.
That was the second environment-class failure for the task, so it hard-escalated although the hang did not reproduce. Cause unknown: a hang under full-suite load is a guess, not proven.

Rule: when a gate shows one 10 minute timeout followed by "Guarded function conflict" failures, read only the first failure. Re-run the named files alone before you blame the diff.
Note the retry budget: the engine counts this as an environment failure, so a second one hard-escalates the task, as in [[orphaned-firestore-emulator-on-port-8080-fails-every-later-rules-gate-and-the-retry-budget-escalates]].

Absence-note: this is a gate-log observation from the merge report. I did not read the log file. Verify before acting: check `gate.log` of the failing gate for the first `[E]` line.
