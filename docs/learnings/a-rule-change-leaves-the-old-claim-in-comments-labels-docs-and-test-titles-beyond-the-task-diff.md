---
name: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
description: After New moved to studied lessons only, the old intake wording stayed in several places
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-4
  type: project
  keywords: [daily intake, starts from the first lesson, kNotQueuedLine, stale copy, comment lag, SeedLessons.isEmpty, seed confirm copy, japanese-lessons.md, straggler, phase-close sweep, old rule wording, side-event kind list, studied lesson comment, emulator list comment, verify command in docs, standards.md, loadString grep]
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
- Still live: the verify command at `docs/standards.md` ("Verify a lesson file has one loader") greps `loadString(.assets/lessons/jp_lessons.json` and expects `1`. The loader now calls `readFile(kCourseLessonsFile)` in `lib/quiet_room/lesson_catalog.dart`, so the command prints `0` and the doc teaches a check that cannot pass. The audit marked it absorb, phase-close. The polish task fixed line 233 of the same file but not this line.
- Lesson: a doc's verify command pins a mechanism (a call name), not a rule. When a task changes the mechanism, grep `docs` for the old call name. A name grep over the diff misses it.
- When a polish note says "no other site restates X", grep X's distinctive words across `lib`, `test`, `docs`, `firebase` and `.github` before trusting it. It was wrong here.

Why the plan missed it: the doc rewrite task greps only old-rule terms, and its terms did not match these phrases. Each task slice listed files, not phrases.
Rule: when a task changes a rule, grep the old claim by its distinctive phrases across `lib`, `test` and `docs`, then list every hit in the slice or the phase-close sweep.
A user-visible label constant counts as copy. Its test pins the old string, so change both.
Related: [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], [[lesson-doc-must-hold-no-bare-counts]] and [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].

Grounding: Grep on the `_refinery` worktree of this run, whose HEAD equals the landed tip `822e214` (rung 2). Verify still present before acting: Grep `daily intake` under `lib` and `Keep-sharp` in `docs/japanese-lessons.md`.
