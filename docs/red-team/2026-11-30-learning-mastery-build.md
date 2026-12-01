# Red Team: Build the Learning and Mastery Pathways into the app (2026-11-30)
**Verdict:** ADJUDICATED — every blocker from rounds 1 and 2 is patched in the plan; round 2's patches were not re-run by a probe.
**Rounds:** 2

## Attack surface
Spine: claims-vs-reality, executable-proof, coverage-vs-source, consistency-placeholders, dependency-feasibility, intent-vs-plan. Bespoke: event-compat-sites, test-plan-alignment. Executed in sandbox: executable-proof (fresh clones of `C:/Projects/hc-build`).
Drift-guard probes (Lead-run): unguarded-new-mirror vacuous (no WAR engine mirrors); default-flip-old-absent applied to Task 22 (old-rule terms must be absent, tolerant grep); guard-split-deps-edge vacuous (Task 22 owns its guard and the docs); touched-doc-fact-coverage resolved by de-mirror (Task 22 docs point at constants and the spec).
Fallback: none.

## Executed proof
- Round 1: 8 of 8 probes on target, 28 blockers, 13 needing a decision.
- Round 2: 8 of 8 probes on target, 11 blockers, 4 needing a decision, 24 minors.
- Lead check after round 2: the new Task 22 grep finds 88 old-rule hits today and the new End state 20 log finds 23 commits, so both guards detect what they must remove.
- Escape guard: exit 0 after both rounds.

## Findings
### Major (round 1, all patched)
- Speech: `judge()` already matches kanji forms, and say cards are scored by Azure. Resolution: D5, Task 9 rewritten (Azure keeps say cards, #88 fix in extraction and listen timing).
- Course material outside `assets/lessons`. Resolution: D4 lists 9 paths; End states 12 and 20 check all of them.
- Goals arrived after the daily lesson that reads them. Resolution: D14, new Task 23 in Phase 1, no-goal fallback.
- Unknown event kinds lost their wire name and broke store switches and export. Resolution: D3, Task 1 files and slice widened.
- Storage rules untestable without the Storage emulator. Resolution: Task 19 adds it.
- Spec rules with no task (big-goal setup, pause or drop, Do it again, Level up, whole goal complete, then-and-now, points baseline, Learning rules 5 and 6). Resolution: D15, new Task 24, Tasks 8, 9, 17 and 23 widened.
- End states not individually claimed or checkable. Resolution: End states rewritten (22 in all), each claimed by a task.
### Major (round 2, all patched)
- Phase 1 would break compile in later-phase callers. Resolution: Task 3 keeps deprecated shims and adds the `waiting` case to every switch; Task 6 moves every `PlanSection` caller.
- End state 20 checked 3 of 9 paths. Resolution: full D4 list.
- Task 22 grep missed other spellings. Resolution: tolerant pattern, legacy wire values exempt (D18).
- No task claimed End state 21. Resolution: Tasks 15, 16, 17, 24.
- `masteryAfter` not tolerant of unknown values. Resolution: `mastery_rule.dart` in Task 1.
- `tool/replay_report.dart` did not exist. Resolution: built in Task 3.
- `jp_sync_test.dart` missing from Task 1. Resolution: added.
- No End state for a lesson that draws from stored goals. Resolution: End state 5 widened.

## Resolutions applied (grill decisions)
- Say card engine → keep Azure (Mark) → D5, Task 9.
- Course material paths → all lesson-derived files (Mark) → D4, Tasks 20 and 21, End states 12 and 20.
- Goals before the lesson → goal model in Phase 1 (Mark) → D14, Task 23.
- Where goals live → `users/{uid}/jp_goals`, retire `goals` (Mark) → D7, Tasks 14 and 18.
- Missing goal scope → add it (Mark) → D15, Tasks 17 and 24.
- Sentence variety → defer to issue #146 (Mark) → D16, Non-goals.
- Daily numbers → 10 items, 3 checks a day, Mastered about 1 day in 3 (Mark) → D17.

## Adjudications
- 3 surprise checks a day supersedes "a cap per day" with no number — D17, Task 4 — operator-ratified (2026-11-30)
- 10 items a lesson supersedes "about 10 items" — D17, End state 5 — operator-ratified (2026-11-30)
- Legacy wire values stay readable supersedes "remove every old-rule term" — D18, Task 22 — AI-declared
- New pauses after about 15 minutes, no backlog rule, supersedes the test plan's "backlog over 6 checks" — D17 — AI-declared
- The fold does not keep old-rule Mastered supersedes "old Mastered items stay Mastered" — Task 3, A1 — AI-declared

## Residual risk
- 24 round 2 minors are patched or noted; round 2's patches were not re-run by a probe (ADJUDICATED).
- A4: a device that misses the Phase 0 release keeps unknown events but shows no change from them.
- Disk space: the dev machine has about 35 GB free; a WAR run makes many worktrees.
