---
name: rules-delete-cascade-test-timed-out-once-while-adc-needed-reauth
description: Hypothesis, the delete cascade rules test hit its 60 s cap twice and passed on a fresh rerun
metadata:
  type: project
  keywords: [delete_cascade.test.js, CASCADE_TIMEOUT_MS, invalid_rapt, invalid_grant, ADC reauth, gate_failed environment, flaky rules test, deleteAllUserData, emulator, socket hang up, environment-proceed]
  provenance: agent-unverified
  slug: rules-delete-cascade-test-timed-out-once-while-adc-needed-reauth
  phase: 0
  tags: [war, gate, hypothesis, flaky, firebase, recurrence]
  created: 2026-11-19
---

Hypothesis note, not a confirmed root cause.

Occurrence 1 (plan phase 2, Task 13 gate): `after account delete, a device that recreates users/{uid} still cannot write study data (PIN-13)` in `firebase/rules-tests/delete_cascade.test.js` failed.
The error was "timed out after 60000 ms" with the cascade state `{"profile":false,"marker":true,"jp_events":2,"jp_days":1,"devices":2}`.
That matches `CASCADE_TIMEOUT_MS = 60000` in the test file.

Occurrence 2 (plan learning-mastery-build, phase 0 land gate): the same test failed the same way.
The cascade state was `{"profile":false,"marker":false,"jp_events":2,"jp_days":1,"devices":2}`. The marker was false this time.
The emulator log showed the emulated function killed with "socket hang up", and a notice that Application Default Credentials were detected.
Phase 0 changed no file under `firebase/`.

Evidence for an environment cause, across both:
- Occurrence 1 logged a call to the real Google token endpoint and `invalid_grant ... invalid_rapt`, which means local Application Default Credentials needed reauth.
- A rerun in a fresh shell and TMPDIR passed. Occurrence 1 took 53.7 s of the 60 s cap. Occurrence 2 passed 25 of 25 at the merge tip.
- Occurrence 2 re-ran the segment at the phase base in a fresh TMPDIR and it passed 25 of 25. That rules out a base failure and a phase regression.
- The engine classed both as `environment` and re-landed with a green gate.

Ruled out: a task regression, and a base failure.
Not ruled out: a real race in the cascade, or a slow function cold start under the emulator. A second hit makes a race more likely than a one-off credential lapse.
The marker flag differs between the two hits, so the stalled step is not always the same.

If it recurs a third time, raise the cap or stub the credentials, and read the emulator log for "socket hang up" before blaming code.
Check `gcloud auth application-default login` state first.

Verify still present before acting: `CASCADE_TIMEOUT_MS` in `firebase/rules-tests/delete_cascade.test.js` @ phase 0 (tip 65daea5).
