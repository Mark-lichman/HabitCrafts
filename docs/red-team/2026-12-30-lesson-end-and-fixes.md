# Red team: Lesson end that shows the tree grow, and four fixes

**Verdict:** ADJUDICATED
**Rounds:** 1

- Plan: `docs/plans/2026-12-30-lesson-end-and-fixes.md` at `a904f5e` (artifact kind: impl-plan)
- Source of truth: the plan's own Part 1 decision record
- Escape guard: exit 0 against the pre-run snapshot

## Attack surface

11 probes, all on target, none dropped: 6 spine lenses and 5 bespoke probes (anchor-check, footprint-completeness, default-flip-old-absent, baseline-repro, merged-pair-derivation). 3 executed, 8 analyzed.

## Executed proof

- The baseline tests the Done-when lines name pass at `a904f5e`: `sheet_lesson_page_test.dart`, `quiet_room_today_tonight_test.dart`, `lesson_end_test.dart`.
- The Task 3.1 doc clause, as first written, passed before any change, so it proved nothing.
- `lessonMovedOf` in `tonight_card.dart` calls `skillStatus` over skill `itemIds` outside Task 2.1's file list.

## Findings and resolutions applied

| Finding | Resolution (operator-ratified 2026-12-30) |
|---|---|
| Task 2.1 misses state readers: `tonight_card.dart` `lessonMovedOf`, `starter_tree.dart`, and the `goalTreeOf` callers | Task 2.1 widened, done-card ready case added to its test (PIN-7) |
| The four "items past Learning" doc lines were both changed and kept, and the doc check was vacuous | All four change to "grown", OPM generators and diagrams included. The check uses `(items|patterns) past Learning` (PIN-8) |
| End state 1 was judged, though a command can decide it, and no task recorded the rulings | Task 2.2 writes the rulings. End state 1 is a grep check (PIN-9) |
| The merge rule also runs on uploaded sheets | The alias covers every sheet, with an uploaded-sheet test case (PIN-10) |
| OPM `.md` edits without their `.gen.js` sources | Task 1.1 lists the generators and diagrams and regenerates them |
| "First visit" in Task 3.2 was ambiguous | Defined as no part done in this visit |

All blockers were patched and stamped adjudicated, not re-run.

## Residual risk

- The Task 3.1 test must match without regard to case and must skip comments (now in the slice).
- The Task 4.1 file list depends on the rulings. It is checked again at the Phase 1 checkpoint.
- The Task 3.3 test copies the tap path from `test/lesson_launch_test.dart`.

## Adjudications

| Row | Ruling | Provenance |
|---|---|---|
| ADJ-1 | Task 2.1 covers every state reader of skill and goal items (PIN-7) | operator-ratified (2026-12-30) |
| ADJ-2 | The four pill-count doc lines change to "grown" (PIN-8) | operator-ratified (2026-12-30) |
| ADJ-3 | Task 2.2 records the rulings, End state 1 is a check (PIN-9) | operator-ratified (2026-12-30) |
| ADJ-4 | The alias covers course and uploaded sheets (PIN-10) | operator-ratified (2026-12-30) |
