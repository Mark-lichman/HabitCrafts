# Red Team — Add a sheet: crop it, check it beside its page, and retake one bad page (2027-01-01)
**Verdict:** ADJUDICATED — every blocker is patched, and some patches were read against the plan but not tested again by a probe
**Rounds:** 2

Plan: `docs/plans/2027-01-01-sheet-upload-flow.md`. Artifact kind: `impl-plan`.

## Attack surface
Spine: `claims-vs-reality`, `executable-proof`, `coverage-vs-source`, `consistency-placeholders`, `dependency-feasibility`, `intent-vs-plan`. Bespoke: `anchor-check`, `footprint-completeness`, `trial-replay`, `gate-states`, `final-run-protection`, `retake-contract`, `default-flip-old-absent`, `screens-feasibility`. Executed in sandbox: `executable-proof`, `trial-replay`, `gate-states`, `default-flip-old-absent`.

| Pass | Scope | Probes | Result |
|---|---|---|---|
| 1 | the whole plan | 14 | 2 pass, 12 fail |
| 2 | the patched plan | 7 | 5 fail, 2 warn |
| 3 | only the faults of pass 2 and their patches | 7 | 6 pass, 1 warn (Minor) |

The gate input holds the newest result of each of the 14 probes. All 14 were on target. Five failed probes ran in pass 1 only: `claims-vs-reality`, `coverage-vs-source`, `intent-vs-plan`, `anchor-check`, `footprint-completeness`. Their findings are patched and stamped `adjudicated`, which is why the verdict is not CLEARED.

## Executed proof
- `trial-replay`: TRIAL-3, the one trial that a probe can replay, gave its recorded output again.
- `gate-states`: pass.
- `default-flip-old-absent`, pass 3: the phrase check caught the two old runbook lines, a phrase split over a line break, and a phrase in capitals.
- Escape guard: exit 0 after each pass. No probe called the paid model, and the eval spend did not change.

## Findings
### Critical
- No task made the model report a page that it cannot read. Resolution: Tasks 1.1, 1.4 and 2.1 (PIN-39).
- The final run refused a restart after every answer was saved, so it had no way to write its report. Resolution: Task 1.3 refuses only after the committed report covers the deciding group.
- The reread callable accepted a material that is not a sheet, so paid rereads had no limit. Resolution: Task 1.4 checks the kind first, with a test.

### Major
- The iPhone build had no runner on a PR. Resolution: backstop (PIN-38).
- The draft, the Read screen and the progress field had no complete owner. Resolution: Tasks 3.1, 3.3 and 3.4.
- End states 9 and 12 were too weak or named a file that is not committed. Resolution: both reworded.
- The final run was blocked by today's report. Resolution: Task 1.3.
- Task 3.1 missed the counts file, and the step strip had no screen to import it. Resolution: Files updated, and the strip moved to Task 3.2.
- The new validator rule broke the `empty` tests of `extract.js`. Resolution: Task 1.1 owns both files and makes the empty check first.
- The reread result did not name its page source. Resolution: Tasks 1.4 and 3.1.
- Looks right was on after a reopen during a reread. Resolution: Task 3.3 reads the live reservation.
- A pair had no stable names for its two entries. Resolution: a key on each entry of a pair, Task 1.1.
- A failed retake lost its new reason and source on a reopen. Resolution: the count document holds both, Task 1.4.
- The app had no named place to read the tries left. Resolution: `users/{uid}/jp_usage/sheet-{id}`, Tasks 1.4 and 3.1.

### Minor
- The server had no fixed order for the result file and the end of the reservation. Resolution: Task 1.4 saves the file first, and Task 3.1 reads the count document first.
- The limit on calls with no answer, and the phrase check of the docs, were not exact. Resolution: Tasks 1.4 and 4.1.

## Resolutions applied (grill decisions)
- No readable page → the sheet opens on the failed page, and Looks right stays off → PIN-35
- Retake still not readable → it counts as one of the 2 → PIN-36
- Which sheets set the 90% box score → the 4 new hidden sheets alone → PIN-37
- iPhone build → one run by hand before the merge → PIN-38
- PDF on the Pages screen → one row, and Remove takes the whole PDF away → PIN-40
- Count of a sheet with no readable page → one of the 20 monthly reads → PIN-41

## Adjudications
- "A sheet with no readable page goes to `review`" supersedes "a sheet with no readable page fails as `no-pages`" (an empty folder still fails as `no-pages`) — PIN-35 — operator-ratified (2027-01-01)
- "A retake that is still not readable counts as one of the 2" supersedes an open count rule — PIN-36 — operator-ratified (2027-01-01)
- "The 4 deciding sheets alone set the 0.90 box score" supersedes a score over all 16 sheets — PIN-37 — operator-ratified (2027-01-01)
- "The Lead starts `ios-compile.yml` by hand one time, before the merge" supersedes "the CI build workflows, on the PR" for iPhone — PIN-38 — operator-ratified (2027-01-01)
- "A PDF is one row, and Remove takes the whole PDF away" supersedes an open rule — PIN-40 — operator-ratified (2027-01-01)
- "A sheet with no readable page counts as one of the 20 reads" supersedes "if no page reaches the model, do not count the read" — PIN-41 — operator-ratified (2027-01-01)
- "The model lists an unread page, and the server adds pages it cannot open" supersedes an open owner — PIN-39 — AI-declared

## Residual risk
- The patches of the five pass 1 probes named above were checked by the Lead's reading only.
- The fix for the last Minor finding came after pass 3, and no probe tested it.
- Assumptions A1 to A9 stay open until the checks that the plan names.
