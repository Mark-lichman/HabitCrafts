# Red Team — HabitCrafts standards hardening (2026-11-28)
**Verdict:** ADJUDICATED — every blocker and decision is patched into the plan; the patches were checked red at base by hand, not by a probe re-run.
**Rounds:** 1

## Attack surface
Spine: claims-vs-reality, executable-proof, coverage-vs-source, consistency-placeholders, dependency-feasibility, intent-vs-plan. Bespoke: trial-replay, dep-resolves, command-diff. Executed in sandbox: executable-proof, trial-replay, dep-resolves, command-diff. Lead-run: the four drift-guard probes, backstop legitimacy, and `judge:` grading.
Fallback: none. Every analyzed probe ran on Explore.

## Executed proof
- trial-replay: TRIAL-1 reproduced at `aaf02b6`. Quiet Room shows 0 errors, 5 warnings and 3 infos under the seam rules.
- dep-resolves: `fake_cloud_firestore` 3.0.2 resolves against the pinned Firebase packages, and a batch-delete test passes. `commit()` has no failure hook of its own. `mock_exceptions` makes it throw.
- command-diff: the End state checks ran at base. End state 10 printed `LESSON_LOADERS=4`, not 3, which exposed the missing fourth loader.
- Escape guard: exit 0 against the pre-run snapshot. No probe residue.
- After patching, the Lead re-ran the rewritten checks at base: `LESSON_LOADERS=4`, `REPORTERROR_COUNT=17` and `REGISTER_MISSING`, all red as expected.

## Findings
### Critical / Major
- [Critical] `jp_lessons.json` is loaded in three files → four: `quiet_room_practice_widget.dart` also loads it, and End state 10 counted a header comment. Resolution: Task 2 and Task 7 now own the fourth file, and End state 10 counts only `loadString` calls.
- [Major] The catch census missed bare `on Type { }` clauses → `plan_builder.dart` and `relaunch.dart` swallow errors silently. Resolution: Task 10 owns both files, and End state 7 and the grep floor match `on Type {`.
- [Major] End state 6 counted comments and non-catch calls → `FlutterError.reportError(` appears in a helper, an `onError` callback and doc comments. Resolution: Tasks 7 to 10 convert every call, and the check skips comment lines.
- [Major] `lib/quiet_room/` sat outside the fence → resolved by decision 2 (PIN-12).
- [Major] End state 9 checked only that the register was named → it now also requires the skill to stop listing `lib/components/` as generated.

### Minor
- Task 3 pointed at imports below the FlutterFlow marker, and none exist there. Patched: imports above the marker stay.
- The line counts in Context were low. Patched to 28,603 of 92,334 lines, with the command.
- Task 5 cited a "D12 staleness rule" that does not exist. Patched to S8.
- `leitner.dart` already had a D13 header. Task 6 now amends it and names `docs/plans/2026-11-02-jp-mastery-queue.md`.
- Task 12's `Done when` had no success token. Patched.
- End state 7 listed "throws", which D8 did not. Aligned: rethrows or throws.

## Resolutions applied (grill decisions)
- Two overlapping registers → A: one register, `adopted-files.md` gains a "Hand-written folders" section (PIN-11) → D10, Task 5, End state 9.
- Hand-written code outside the fence → A: fence `lib/quiet_room/`, and name `lib/flutter_flow/quiet_room.dart` as the one exception (PIN-12) → D3, Task 5, Task 12, End state 3.
- Restated counts drift (touched-doc-fact-coverage) → B: a CI drift check on the seam counts, and `ci.yml` stops repeating counts (PIN-13) → D11, Task 5, new Task 13, End state 11.
- End state 2 judged but commandable → A: `tool/fence_positive_control.sh` (PIN-14) → D12, Task 12, End state 2.
- End state 7 judged → B: stays judged, with the reason written down (PIN-15) → D13, End state 7.
- Backstop row 3 had no accountable runner → B: split the deletes into batches of 500 now, which amends PIN-4 (PIN-16) → D4, Task 3, End state 4. A5 and backstop row 3 are removed.

## Adjudications
- Delete actions split into batches of at most 500 writes supersedes "No 500-write chunking" — D4 / Task 3 — operator-ratified (2026-11-28)
- Authorship register `docs/architecture/adopted-files.md` (one file) supersedes `docs/architecture/hand-written.md` — D10 / Task 5 — operator-ratified (2026-11-28)
- `LESSON_LOADERS` counts `loadString(` calls supersedes a plain path grep — End state 10 — AI-declared
- Fenced folder count 8 supersedes 7 — End state 3 — operator-ratified (2026-11-28)

## Residual risk
- Every fix was adjudicated by hand, not re-proved by a probe. The red-at-base checks above are the evidence.
- End state 7 depends on one careful review pass. Nothing re-checks it after this plan.
- The `standards.md` line split is a dated snapshot, outside the drift check by design.
- `batch_delete_habits.dart` and `batch_delete_group_member_states.dart` (Task 11) are not split into batches of 500. Only the two member-list actions are.
