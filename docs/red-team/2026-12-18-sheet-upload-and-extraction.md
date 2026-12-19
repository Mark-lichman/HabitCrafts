# Red Team — sheet upload and extraction (2026-12-18)
**Verdict:** ADJUDICATED — round 2 (after the sheet test set and contract v2): every blocker is patched in the plan and adjudicated, none re-verified by a probe re-run.
**Rounds:** 2

## Attack surface
Spine: claims-vs-reality, executable-proof, coverage-vs-source, consistency-placeholders, dependency-feasibility, intent-vs-plan. Bespoke: anchor-check, file-disjointness, issue-coverage, done-when-runnable. Executed in sandbox: executable-proof, done-when-runnable.
Lead-run: the backstop-legitimacy check, the `judge:` grading rule and the four drift-guard probes.
Fallback: none. Analyzed probes ran on Explore.

The repo under test was a clean clone of `origin/main` at `23b256b` (plan 1 landed), with only this plan file overlaid. The plan's own branch, `plan/sheet-extraction-opm`, is 150 commits behind `main`.

10 probes, all on target, none dropped. 1 pass, 5 fail, 4 warn. The gate counted 18 Major findings (all needing a decision or a patch) and 24 Minors.

## Executed proof
- `git merge-base --is-ancestor d7d4e3b HEAD` → not an ancestor. The lab prompt (`pipeline/jp/lab/`) lives only on `exp/extraction-lab`.
- `.github/workflows/ci.yml` function test job → runs `node --test firebase/speech_functions/*.test.js` with no install and no network. A test that imports npm packages cannot run there.
- Done-when and check commands → each runner and directory exists, or a task creates it. The Python check needs the pipeline test dependencies installed.

## Findings
### Major
- [Major] Task 2 calls "the lab's prompt", but the prompt is not on the base branch. Resolution: Task 2 copies `prompt.md` and `config.js` from `d7d4e3b` (D2).
- [Major] Onboarding's "Add your study sheet" stays a next-update notice (`kSheetUploadReady` false). Resolution: Task 3 sets it true and opens the same upload (D12).
- [Major] Sheet function tests cannot import npm packages in CI's no-install job. Resolution: clients as parameters, fakes in tests, `node --test firebase/sheet_functions/*.test.js` (D16).
- [Major] D6 said voices render at upload, and Task 6 said after Looks right. Resolution: after Looks right (D6).
- [Major] D5 pictures were "optional" with no switch. Resolution: crop the sheet's own pictures, always on, count the cost, no generation (D5).
- [Major] No shared contract between the function and the app tasks. Resolution: Task 2's slice names `lean.json`, the `status` values and `goalIds`.
- [Major] Task 14 deferred #491 and #488 to open decisions. Resolution: D14 and D15.
- [Major] PIN-1 froze the contract while an open decision could grow it. Resolution: D13 freezes it.
- [Major] Task 5 stores goal links after Looks right but did not own the review screen. Resolution: Task 5 adds `sheet_review_widget.dart` and `materials.dart`, across the phase edge.
- [Major] End states left upload progress and onboarding untested, and End state 10 was judged where a command can decide most of it. Resolution: End states 10 (check), 11 (judged, reason stated) and 12.
- [Major] #491 needed `test/quest_log_test.dart`, and #486's History label lives in a file Task 11 owns. Resolution: Task 14 adds the test, and Task 11 owns the History label.

### Minor (auto-noted or patched)
- Task 8's "live base" had no number. Patched: the next patch above `pubspec.yaml`, build number above versionCode 70.
- `index.js` "loads every `*.js`" would load tests. Patched: an explicit list.
- The Storage half of the cascade test is new. Patched into Task 1.
- Task 10 supersedes plan 1 D13. Patched into Notes.
- Tasks 9, 11 and 13 now name the test cases their issues ask for.

## Resolutions applied (grill decisions)
- Onboarding upload → yes, the same flow → D12, Task 3, End state 12.
- Voice trigger → after Looks right → D6, Task 6.
- Pictures → crop the sheet's own pictures, track the cost, no generation → D5, Task 7, End state 7, Non-goals.
- Lean contract → frozen as plan 1 landed it → D13, Open decisions.
- #491 → Progress only, the goal list leaves the page → D14, Task 14.
- #488 → "studied" counts items past Seed → D15, Task 14.
- Lab prompt → copied into Task 2 → D2, Task 2.
- End state 10 → a checklist command plus a judged look check → End states 10 and 11.
- Function tests → stubs, no install → D16, Task 2.

## Round 2 (2026-12-18, after contract v2 and the sheet test set)

**Attack surface:** 12 probes on a sandbox clone of `origin/main` `23b256b` with the plan branch overlaid: the six spine lenses, plus anchor-check, file-disjointness, contract-v2-coverage, eval-bar-soundness (analyzed), and trial-replay and done-when-runnable (executed). 12 of 12 on target, none dropped.

**Executed proof:** TRIAL-2 replayed. All 12 keys pass `lean.errors()` once wrapped as `{"sheets": [key]}`. The 行って choices and the 日 romaji reproduce. The escape guard caught four `__pycache__` files a probe wrote, and they were removed. The guard then passed.

**Findings:** 1 Critical, 17 Major and 21 Minor. In brief:
- Critical: tuning `prompt.md` on all 12 sheets, then grading on the same 12, lets the bar pass by overfitting.
- Major: tests that pin the next-update sheet (`test/onboarding_flow_test.dart`, `test/your_tree_test.dart`) sat in no task.
- Major: no field held a picture's place on the page for Task 7.
- Major: the OPM page cap was missing.
- Major: the new tries do not fit the meaning pick.
- Major: `lesson_model.dart` did not parse the new fields, and marked cells could not carry a reason.
- Major: the eval's match key, empty keys, pooling, vendor check, report staleness and who runs it live were all undefined.
- Major: no end state covered lessons appearing on Your tree.

**Resolutions applied (grill decisions, Mark, 2026-12-18):**
- Hold out four sheets, one per family, and grade the bar on them.
- Add an item `picture` field with `{page, box}`.
- Keep the 4-page cap.
- Add the try kinds `pickReading` and `pickCorrection`.
- The worker runs the live eval with a $10 cap.
- A table try's prompt joins every label column.
- The owner changes status only from review to ready.
- Point the OPM doc at `lean.py` and restate no field there.

All other findings were patched without a ruling: test files added to Tasks 3 and 4, Task 15's model parsing, the eval definitions, the report hashes, end states 15 and 16, and the Minor wording fixes.

**Residual risk (round 2):**
- The live eval spends real money, and a miss on the held-out sheets escalates the task.
- The issue join was verified from the main session, not the sandbox.
- Task 15 edits files that Tasks 6 and 9 own in later phases.

## Adjudications
- Pictures: crop the sheet's own pictures, always on, cost counted, no generation supersedes "Generated pictures, optional, monthly cap, off until Mark sets the cap" — D5 — operator-ratified (2026-12-18)
- Voices render after Looks right supersedes "rendered once per line at upload" — D6 — operator-ratified (2026-12-18)
- The lean contract stays as plan 1 D16 landed it supersedes "whether the lean contract grows a field for contrast meanings is open" — D13 — operator-ratified (2026-12-18)
- The Progress page shows Core skills and Study record, titled Progress, with no goal list supersedes "the Progress page title follows the open decision on #491" — D14 — operator-ratified (2026-12-18)
- "Studied" counts items past Seed supersedes the open decision on #488 — D15 — operator-ratified (2026-12-18)
- Task 8 bumps to the next patch above `pubspec.yaml`, with a build number above versionCode 70, supersedes "the next free patch above the live base" — Task 8 — AI-declared
- Contract v2 (optional fields for romaji and picture origin, verb class, kanji readings, corrections, pattern alternatives, table label columns, notes) supersedes "the lean contract stays as plan 1 D16 landed it" — D13 — operator-ratified (2026-12-18, after the sheet test set)
- Picture-only cues keep A3's rule, marked `from: picture` for review, supersedes "the model copies what the page prints and invents nothing" for picture-only cues — D17 — operator-ratified (2026-12-18)
- Upload ships only when the committed eval report meets the bar — D19 — operator-ratified (2026-12-18), bar values included
- The bar is graded on four held-out sheets, the worker runs the live eval with a $10 cap, supersedes "Tune `prompt.md` until `check` passes" on all 12 — D19 — operator-ratified (2026-12-18, red team round 2)
- An item `picture` field holds the picture's page and box, supersedes "crop each picture the extraction found" with no field — D13 and D5 — operator-ratified (2026-12-18, red team round 2)
- The OPM's 4-page cap holds in Tasks 2 and 3 — operator-ratified (2026-12-18, red team round 2)
- Try kinds `pickReading` and `pickCorrection` supersede "each new try uses the existing pick shape" — D13 — operator-ratified (2026-12-18, red team round 2)
- A table try's prompt joins every label column of its row — D13 — operator-ratified (2026-12-18, red team round 2)
- The owner changes a sheet material's status only from review to ready — Task 1 — operator-ratified (2026-12-18, red team round 2)
- The OPM doc points at `lean.py` for the contract fields — Task 15 — operator-ratified (2026-12-18, red team round 2)
- An eval miss lands Phase 1 with upload off and the run continues, supersedes "if `--final` misses the bar, the task escalates" — D20 — operator-ratified (2026-12-18, before an away day)

## Residual risk
- The Python check in Task 2 and End state 3 needs the pipeline test dependencies installed in the gate shell. Not patched.
- Task 4 may need the lesson manifest or allowlist to admit sheet records. Not patched, so the worker decides.
- Issue numbers were verified from the main session, not from the sandbox, where `gh` had no GitHub remote.
- The branch is 150 commits behind `main`. The plan must reach the working branch's base before `/war`.
- Crop quality on real sheets is a backstop, run by Mark after Phase 4 deploys.
