# Red Team — docs/plans/2026-12-16-lessons-and-learning-tree.md (2026-12-16)
**Verdict:** ADJUDICATED — every blocker is patched in the plan, and no patch was re-run by a probe
**Rounds:** 1

## Attack surface
Spine: claims-vs-reality, executable-proof, coverage-vs-source, consistency-placeholders, dependency-feasibility, intent-vs-plan. Bespoke: anchor-check, phase-disjointness, drift-guard-spine, backstop-legitimacy, default-flip-old-absent, trial-replay. Executed in sandbox: executable-proof, default-flip-old-absent, trial-replay.
Fallback: none.

The run used a clean clone of `main` at `2c79e06`, with the plans, the roadmap and the OPM edits copied in as one local commit. The escape guard came back clean (exit 0). Coverage was 12 of 12 probes on target, none dropped.

## Executed proof
- End state 10 and Task 14 greps, as first written → both red at base. With one listed doc left unrenamed, End state 10 went green while Task 14 stayed red.
- The `daily lesson` pattern → misses `DailyLessonCard`, `_dailyLesson`, `daily-lesson` and `test/daily_lesson_test.dart`.
- TRIAL-1 record → its numbers match `docs/opm-sheet-extraction.md`, except the tiles figure. The record gives lean tiles matching full tiles in 21 of 27, not 33 of 33.
- After the patch, the new End state 10 grep shows 189 hits at base, and the new End state 16 grep shows 9. Both are red at base, as they should be.

## Findings
### Major
- [Major] Task 14 Files missed `home_page_widget.dart` and 19 test files that say daily lesson → Files now lists every grep hit at base and is marked a floor. Resolution: patched.
- [Major] End state 10 left out `docs/testing`, which Task 14 checks → both now share one grep over `lib test docs`, minus history folders. Resolution: patched.
- [Major] The grep missed code names and the old test file path → pattern widened to `daily[ _-]?lesson`, and code names are renamed. Resolution: patched (grill 1).
- [Major] No task owned opening a lesson from home or Your tree → Task 11 adds the lesson route and the pill tap, Task 13 wires the home card with deps [11], and new End state 15 tests both. Resolution: patched (grill 3).
- [Major] The lean contract had two readers with no shared test → Task 4 reads Task 3's fixture in place and gets deps [3]. Resolution: patched.
- [Major] The pathways doc restates check windows, day totals and tick counts → Task 2 replaces them with pointers to code, and new End state 16 fails if they come back. Resolution: patched (grill 2).
- [Major] TRIAL-1 lacked replay fields and gave the wrong tiles figure → rows marked settled, not replayable from the repo, with the record named, and the figure corrected. Resolution: patched.
- [Major] Task deps did not match the code each task uses → same-phase edges added (Task 4 on 3, Task 13 on 11). Edges across phases are covered by phase order and noted. Resolution: patched.

### Minor
- Backstop rows lacked a consequence for a miss, and row 2 overlapped End state 6 → row 1 files a follow-up issue on a miss (grill 4), and row 2 covers only the look. Resolution: patched.
- The breakpoint latitude clashed with a 1000 px test → End state 6 reads the breakpoint constant and tests 1000 px and 1280 px. Resolution: patched.
- `GLOSSARY.md`, `docs/adr/` and `docs/design/` do not exist → Task 2 creates them, and the ADR is 0001. Resolution: patched.
- The OPM text had no sync test → Task 1 extends `test_opm_sync.py`. Resolution: patched.
- Version form `1.4.0-typing+47` → Task 15 keeps the tag form and names no version in the release notes. Resolution: patched.
- Task 1's source edits sat uncommitted in a worktree → the slice names branch `plan/sheet-extraction-opm`. The edits must be committed there before `/war` runs. Resolution: patched, with a commit pending.

## Resolutions applied (grill decisions)
- Rename code names too? → Rename all → End state 10, Task 14.
- Rule numbers in docs → point to code → Task 2, End state 16.
- Who owns opening a lesson → Task 11 route, Task 13 home card → Tasks 11 and 13, End state 15.
- A phone lesson off the target → ship and file a follow-up issue → backstop row 1.
- Mark, mid-run: 10 to 15 minutes is a guideline target, not a rule → D2, End states 2 and 14, Task 4, backstop row 1, glossary line.

## Adjudications
- "aimed at the 10 to 15 minute target" supersedes "lessons of 10 to 15 estimated minutes" — D2, End state 2, Task 4 — operator-ratified (2026-12-16)
- End state 10 grep `daily[ _-]?lesson` over `lib test docs` minus history folders supersedes `daily lesson` over four paths — End state 10, Task 14 — operator-ratified (2026-12-16)

## Residual risk
- The evidence join for issues #426, #425 and #329 did not run, because the sandbox clone has no GitHub remote. Unverified, not a gap.
- Three binding guardrails (no clock in the fold, unknown kinds kept, no course material in the repo) have no End state of their own. Existing suites cover them.
- End state 14 stays a backstop by design: it needs a person and a phone.
- TRIAL-2 lives on the design canvas and cannot be replayed from the repo.
