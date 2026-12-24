# Red Team — 2026-12-23-standards-enforcement (2026-12-23)
**Verdict:** ADJUDICATED — every blocker is patched into the plan, and the re-run checks were patched again but not re-proved a third time.
**Rounds:** 2

## Attack surface
Spine: claims-vs-reality, executable-proof, coverage-vs-source, consistency-placeholders, dependency-feasibility, intent-vs-plan. Bespoke: anchor-check, baseline-repro, command-diff, plan3-overlap, default-flip-old-absent. Executed in sandbox: executable-proof, baseline-repro, command-diff, default-flip-old-absent. Artifact kind: impl-plan.
Fallback: none. The analyzed probes ran on Explore.
Drift-guard spine probes, Lead-run: unguarded-new-mirror is vacuous (no WAR workflow mirror). default-flip-old-absent ran as an executed probe. guard-split-deps-edge found Tasks 7 and 11 both owning the S13 verify line, and the counts file split across Tasks 4 to 9. touched-doc-fact-coverage found the measured split restated with no guard. All are patched.

## Executed proof
- Round 1: 11 of 11 probes on target, 0 dropped. Gate: BLOCKED, 24 blockers, 13 needing a decision.
- Round 2 (re-verify of executable-proof, command-diff and default-flip-old-absent on the patched plan): 3 of 3 on target. It found 8 remaining check weaknesses, all patched.
- The escape guard was clean after both runs (exit 0 with `--baseline`). Both runs used a scratch clone with the plan committed in it, never the real repo.

## Findings
### Critical
- [Critical] Ratchet baselines measured at `f43cc18` → plan 3 (navigation and journeys, phases 5 to 10 unlanded) deletes and edits the counted files. Resolution: Phase 1 runs now, Phases 2 to 4 wait for plan 3, and Task 9b measures every count at plan 3's landed tip.

### Major
- [Major] "Four trunk painters" ratchet → only one trunk is a `CustomPainter`, and the count picks up chart painters. Resolution: the ratchet is dropped, and duplicate UI is left to review and the simplicity seat.
- [Major] Asset decode count of 4 had no definition → resolved by D9's detector.
- [Major] Catch endings by shell → a brace-matching pass found 13 misses with false positives, not 8. Resolution: a Dart checker on `package:analyzer`, with an S11 answer.
- [Major] No task created the `standards-checks` job or `tool/standards_counts.txt` → Task 4 now owns the job and Task 9b the counts. The circular Task 4 to Tasks 5-9 dependency is split.
- [Major] Task 10's check passed before, after and without the change → it now checks that exactly one `error` entry remains.
- [Major] Task 8 broke `migrate_practice_days.test.mjs:104` and named a rules-tests helper that does not exist → it now adds `_project_guard.js` and lists all seven rules test files.
- [Major] Old-value checks only proved the new value present (Tasks 2, 7, 8, 11) → each check now asserts the old value is gone. Task 2 joins lines first, Task 7 is case-insensitive, and Tasks 8 and 11 cover the whole file.
- [Major] Task 11's check passed with every rule set to "review only" → it now requires at least 6 rules that name a path.
- [Major] Checks for Tasks 1, 3 and 12 could not tell done from not done → each one is rewritten.

## Resolutions applied (grill decisions)
- Timing → split: Phase 1 now, the rest after plan 3 lands → Pivotal constraints, Phase headings, Task 4 deps.
- Detector → Dart script on `analyzer` → Pivotal constraints, Tasks 5 and 6.
- Trunk check → review and the simplicity seat → Pivotal constraints. Removed from Task 7.
- D4, D5, D6 → accepted as proposed → Decisions table.

## Adjudications
- D4: S5 names `lib/quiet_room/` as the shared-logic home — Decisions D4 — operator-ratified (2026-12-23)
- D5: a partial cut inside a kept generated file needs a register row — Decisions D5 — operator-ratified (2026-12-23)
- D6: the roster is correctness, cascading-impact, plan-faithfulness, security, simplicity — Decisions D6 — operator-ratified (2026-12-23)
- D8: fence `devices_page` rather than only register it — Decisions D8 — AI-declared
- D9: the asset-decode detector definition — Decisions D9 — AI-declared

## Residual risk
- Citations drifted by 1 to 2 lines: `material_step.dart:172`, not 170. `SKILL.md:259-260`. Both are patched.
- Task 3 edits an untracked local file, so no clone or CI run can verify it. Its check is manual and local only.
- D9 names `lean_doc.dart` as the lean parser's home, a guess that Task 4 must confirm.
- The `analyzer` dev dependency is new. S11's answer is recorded, but its version pin is left to Task 4.
- The plan has no `## Deferred validations (backstops)` section, and none is needed today.
