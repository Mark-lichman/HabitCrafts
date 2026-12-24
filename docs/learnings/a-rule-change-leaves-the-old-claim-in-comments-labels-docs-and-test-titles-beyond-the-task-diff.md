---
name: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
description: After New moved to studied lessons only, the old intake wording stayed in several places
metadata:
  type: project
  keywords: [shaky deleted, MasteryStatus.fromName, opm-lesson-extraction.md, test_opm_sync, daily intake, starts from the first lesson, kNotQueuedLine, stale copy, comment lag, SeedLessons.isEmpty, seed confirm copy, japanese-lessons.md, straggler, phase-close sweep, old rule wording, side-event kind list, studied lesson comment, emulator list comment, verify command in docs, standards.md, loadString grep, two-hinted reset, typed mirror, extraction_schemas.py, MasteryState, kOneTemplateLine, phaseClose, retired_two_hinted_reset_comment_test, guard test scope, StudyAttempt.spoken_close, directory scan]
  provenance: code-verified
  slug: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
  phase: 1
  tags: [docs, copy, plan-mismatch, cascading-impact]
  created: 2026-12-02
---

The learning-mastery rule changed in phase 1: with no goal, New draws only from studied (ticked) lessons. Clear all seeds nothing.
The old claim was "unticked items arrive through the daily intake" and "Clear all starts from the first lesson". Each task fixed the claim in the file its slice named. The audits then found the same claim in files outside each diff.
The same lag hit a second change: after the studied lesson became a side event, lists of side-event kinds in comments (`jp_sync.dart`, `jp_store_sqlite.dart`) and the backfill wording in `relaunch.dart` and `test/seed_test.dart` kept the old set. The phase-close polish task swept these.

State at the landed tip `822e214`:
- Fixed by late-fix tasks: `kNotQueuedLine` now says "Not in your daily lesson yet. It joins once its lesson is studied or a goal uses it." The seed-section lines in `docs/japanese-lessons.md` and the seed confirm copy match the rule. The `SeedLessons.isEmpty` doc is true.
- Still live: `lib/components/pages/quiet_room_mastery/drill_recorder.dart` line 10 names "the daily intake". Six lines in `docs/japanese-lessons.md` still name Keep-sharp, Warm-up or `kNewPerDay`. The plan gives those to the doc rewrite task, so no Phase 1 task owns them.
- Also noted, not changed: `kNotQueuedShort` on the topic page still says "queue". It promises no arrival.

Phase 2 recurrence (landed tip `4406a0d`): the Learning rule became 3 credits in write, say and hear and 1 in pick. The phase-close polish task swept four phrases but never grepped the old count, "four clears".
- Still live: `lib/components/pages/quiet_room_mastery/attempt.dart` line 245 ("Whether a grade can count toward the four clears") and `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart` line 49. Task 22 lists the speak widget comments. Its Done-when grep excludes `attempt.dart`, so no later check catches that file.
- Sweep by the old number and the old constant name too, not only by phrases. Verify still present before acting: Grep `four clears` under `lib`.

Phase 3 recurrence (landed merge `efbdc75`, read at its second parent `508225b`): the phase-3 polish task fixed `attempt.dart` and `local_day.dart`, so `four clears` no longer matches there. It still missed the same claim under other spellings.
- Still live: `lib/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart` line 49 ("never counts toward the four clears"). `lib/components/pages/quiet_room_mastery/session_widget.dart` line 11 ("the 4th that counts") and line 662 ("not the fourth clear"). The audit asked for all three and they were not absorbed.
- Also live: `docs/opm-lesson-extraction.gen.js` and `docs/opm-lesson-extraction.drawio` hold "four clears". `pipeline/jp/tests/test_opm_sync.py` binds those files with the markdown spec, so a one-file edit breaks it. No task owns them.
- Sweep by every spelling: "four clears", "4th", "fourth", "4 clears". A grep of one phrase proved too narrow in phases 2 and 3.
- Do not call a removed screen row "removed" in a comment edit until you grep the other screens. The signed-in Today screen still draws its own 14-dot row (see [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]]).

Phase 4 recurrence (landed tip `759715d`): seeded tasks and late-fix tasks swept the four-clears wording. A grep for `(4|four) clears` over `lib`, `test`, `docs/*.js` and `docs/japanese-lessons.md` now finds no hit at the tip.
- The sweep still left stragglers between rounds: a comment in `mastery_rule.dart` that described the old rule as history matched Task 22's Done-when grep, so it had to be reworded. A history comment is still a hit for the gate. Word it without the old phrase.
- Test titles and header comments lagged too, for example a regain test titled "without the four-clears line" after the line became the three-checks line. Rename the title with the label.
- A new source-absence test (`RegExp(r'(4|four) clears')` over the file) guards the swept file. Do not also pin a presence check on a sentence that a later task rewrites.
- Other old-rule terms (`kRegainClears`, keep-sharp, warm-up) stayed in `mastery_rule.dart`, `plan_builder.dart` and docs, left to Task 22. Check that task's grep arms, not only the clears arm.

Phase 5 recurrence (landed merge `7c84b60`, read at its second parent `3bf9852`): Task 19 moved the Storage emulator into the rules-tests run (`--only auth,functions,firestore,storage`) and the lesson loader onto `CourseSource`. Both left old claims in files outside the diff.
- The emulator list was restated in three places: the `.github/workflows/ci.yml` job comment, line 4 of `firebase/rules-tests/delete_cascade.test.js`, and `docs/standards.md` ("proves the Firestore rules"). The polish task fixed the CI comment first and its note said no other comment restated the list. Two seats then found the other two. All three read right at the tip now.
- Account-delete comments in `firebase/custom_cloud_functions/delete_all_user_data.js` now name `users/<uid>/course/` and `jp_course`. The code was already right. Only comments lagged.
- Resolved in phase 6 (landed tip `af7da29`): the verify command at `docs/standards.md` ("Verify a lesson file has one loader") now greps `readFile\(kCourseLessonsFile\)` and expects `1`. Task 20 changed it. The only match in `lib` is `lib/quiet_room/lesson_catalog.dart`. Before that fix it grepped `loadString(.assets/lessons/jp_lessons.json`, printed `0`, and taught a check that could not pass. Verify still present before acting: Grep `kCourseLessonsFile` in `docs/standards.md`.
- Lesson: a doc's verify command pins a mechanism (a call name), not a rule. When a task changes the mechanism, grep `docs` for the old call name. A name grep over the diff misses it.
- When a polish note says "no other site restates X", grep X's distinctive words across `lib`, `test`, `docs`, `firebase` and `.github` before trusting it. It was wrong here.

Phase 6 recurrence (landed tip `4d9f9f9`): Task 22 removed the old Learning and Mastery constants (`kHintedInARowReset`, `kTemplatesNeeded`, `kRegainClears`, `kRegainGapDays`) and rewrote both lesson docs. Its Done-when scan matched the constant names and phrases it listed, so it printed 0. Claims in other words survived and were marked `absorb` with `phaseClose: true`. The phase held on Task 33, so no sweep ran.
- Still live: six comments call the spoken-close mark "neutral for the two-hinted reset": `attempt.dart` lines 14 and 366, `drill_recorder.dart` line 84, `probe_widgets.dart` lines 41 and 260, `session_widget.dart` line 67 (all under `lib/components/pages/quiet_room_mastery`). The new rule never resets on a hint. `attempt.dart` line 366 also points to `mastery_rule.dart`, which no longer says it.
- Still live: `kOneTemplateLine` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` reads "One question kind only, so no second kind is needed." Under the new rule no second kind is ever needed. The line shows on no shipped item, because every shipped kind has a say card.
- Still live: the typed mirror `pipeline/extraction_schemas.py`. `MasteryStatus` lists `SHAKY` and has no `WAITING`. `MasteryState.clears` says "Counting clears in the current run, 0 to 4". No plan task owns the file and no test reads it. Task 33 (the OPM redraw) did not land, and its audit listed the mirror as outside its three-file list. Task 6 had already updated the `DayPlan` mirror with a guard test, so a guard test for `MasteryState` is the matching fix.
- A sibling case sits inside the redraw itself: after Task 33 changed the Show English rule to "help in pick and hear, free in write and say" (see [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]]), the audit found the SD5 box still reading "Show English: free". It also found "counting clear" in SD5 next to "credit" in SD6. A model with two diagrams of one rule needs both redrawn.
- Rule: when a task removes a constant, grep the removed rule's concept words ("reset", "second kind", "clears") as well as the constant names. Add each typed mirror of a redrawn model to the Files list.

Design-update phase 2 recurrence (landed tip `ae7431d`, read at its second parent `8d3ec59`): Task 15 added the word tap as a third source of hinted and edited the hinted row of the grades table in the `attempt.dart` header. The edit re-wrapped the row and left the retired clause in the same cell.
- Still live: the "neutral for the two-hinted reset" clause at `attempt.dart` lines 15 and 367, `drill_recorder.dart` line 84, `probe_widgets.dart` lines 41 and 267, and `session_widget.dart` line 82. This is the Phase 6 list above, with the line numbers moved. `docs/opm-lesson-extraction.md` line 311 says the old reset is gone with the old rule.
- A late-fix audit routed the `attempt.dart` pair as `absorb` (`phaseClose: false`) and named the other four sites for the phase-close sweep. The phase 2 polish task fixed other comments and left these. Its sweep greps were about Today's retired elements, not about "two-hinted".
- Lesson: a polish task sweeps the phrases of its own phase. Old-rule phrases from an earlier phase need their own grep arm, or an owner. Verify still present before acting: Grep `two-hinted` under `lib`.

Design-update phase 3 recurrence (landed merge `393f724`, read at its second parent `5f6668a`): seeded task `seed-2` finally owned the "two-hinted" sweep. It removed the clause from the five Dart sites and added `test/retired_two_hinted_reset_comment_test.dart`. A Grep for `two-hinted` over `lib` now finds nothing.
- The test scans one directory, `lib/components/pages/quiet_room_mastery`, so it cannot see the typed mirror. Two audit seats and a second round all found `StudyAttempt.spoken_close` in `pipeline/extraction_schemas.py` still citing "neutral for the two-hinted reset". Late-fix `p3-latefix-1` reworded it. The description now reads "A hinted spoken close with no hint and no lesson review first (PIN-10; plan 2026-11-06, ASK-2)." Grep `two-hinted` finds only the guard test, `test_opm_sync.py`, `docs/opm-lesson-extraction.md` and old plans and learnings.
- Still live at the tip, and unchanged since phase 6: `MasteryState.clears` ("Counting clears in the current run, 0 to 4") and `MasteryStatus` with `SHAKY` and no `WAITING`, both in `pipeline/extraction_schemas.py` (lines 576 to 588). The late-fix audit noted this as drift it did not add, and named it a schema decision outside its slice.
- Lesson: a guard test that scans the directory of the swept files is a floor, not a sweep. Point its scan at every typed mirror of the model too, or list the mirror in the slice. The phrase survived three phases because each sweep was scoped to a directory.
- A seeded task with the phrase as its subject closed in one fix round. The earlier "polish" sweeps that grepped other phrases never would have.

Navigation-and-journeys phase 8 recurrence (landed tip `d5b65bf`, read at the `_refinery` worktree whose branch ref equals its second parent `aec5b43`, rung 2): Task 12 deleted `MasteryStatus.shaky` from `lib/components/pages/quiet_room_mastery/mastery_rule.dart`. An unknown cached name now reads as learning through `MasteryStatus.fromName`. The old claim lived in two places the plan's End state 8 grep never reaches.
- End state 8 greps `lib`, `test` and `docs/japanese-lessons.md` only. `docs/opm-lesson-extraction.md` OPL sentence 2 still said a cached shaky state folds as mastered. A cascading-impact audit seat found it, and late-fix `p8-latefix-1` rewrote it. The fix also added a guard in `pipeline/jp/tests/test_opm_sync.py` that reads the Dart enum and the `orElse` arm, with a case that proves it can fail (`test_opm_status_guard_can_fail`). Use that shape: the code is the oracle, not a phrase list.
- Still live at the tip: `MasteryStatus` in `pipeline/extraction_schemas.py` lists `SHAKY` and has no `WAITING`, and `MasteryState.clears` still says "Counting clears in the current run, 0 to 4" (line 588). Three audits named it, one as `absorb` with `phaseClose`, and the late-fix pass and the polish pass both left it as a schema decision. It has survived every run since phase 6 of the learning-mastery plan. Verify still present before acting: Grep `SHAKY` in `pipeline/extraction_schemas.py`.
- Lesson: when a plan deletes a value, put the typed mirror in the Files list of one task, or the delete's End state grep needs a `pipeline` arm. A `phaseClose` absorb that the phase passes over as "outside the slice" stays open until a task owns the file.

Why the plan missed it: the doc rewrite task greps only old-rule terms, and its terms did not match these phrases. Each task slice listed files, not phrases.
Rule: when a task changes a rule, grep the old claim by its distinctive phrases across `lib`, `test` and `docs`, then list every hit in the slice or the phase-close sweep.
A user-visible label constant counts as copy. Its test pins the old string, so change both.
Related: [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], [[lesson-doc-must-hold-no-bare-counts]] and [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].

Grounding: Grep on the `_refinery` worktree of this run, whose HEAD equals the landed tip `822e214` (rung 2). Verify still present before acting: Grep `daily intake` under `lib` and `Keep-sharp` in `docs/japanese-lessons.md`.
Design-update phase 3 grounding: the `_refinery` worktree of that run, branch ref equal to `5f6668a` (rung 2). Verify still present before acting: Grep `Counting clears` in `pipeline/extraction_schemas.py` (found at line 588) and `two-hinted` under `lib` (expect no hit).
Phase 6 grounding: read at the `_refinery` worktree whose branch ref equals `4d9f9f9` (rung 2). The `two-hinted` comments, `kOneTemplateLine` and the `Counting clears` field were found as quoted. Verify still present before acting: Grep `two-hinted` under `lib` and `Counting clears` in `pipeline/extraction_schemas.py`. The Task 33 audit lines come from the audit log, because Task 33 is not on the landed tip.
