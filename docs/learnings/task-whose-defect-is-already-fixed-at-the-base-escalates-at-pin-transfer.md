---
name: task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer
description: A task with zero commits escalates as empty-unmatched at pin transfer, though the audit approves it
metadata:
  type: project
  keywords: [pin transfer, empty-unmatched, already merged, zero commit task, seed-1, no-op task, held:escalation, docs/japanese-lessons.md, JpStoreWeb, plan staleness, seed-10, seed-11, PLAN-DEFECT, regression pin test, carried late defect, stale slice literal, merge-base --is-ancestor, escalation-completion land, operator ruling, test half, late-fix:rejected, p3-latefix-7]
  provenance: code-verified
  slug: task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer
  phase: 3
  tags: [war, pin-transfer, escalation, plan-mismatch, jp-sync]
  created: 2026-11-20
---

Task seed-1 asked to fix the web store sentence in `docs/japanese-lessons.md`. The fix was already in the base.

The worker added no commit, and the three-dot diff was empty.
The auditor approved with a Nit: the doc already names `JpStoreWeb` and the browser's IndexedDB at line 224.
The pin transfer then refused it.
The probe said `empty-unmatched`: the task tip was an ancestor of the integration tip, with zero task commits and no patch id.
The engine escalated the task, and it counts toward `held:escalation` for phase 3 though nothing is wrong with the code.

Cause: the plan slice was written from a defect list that phase 2's late-fix rounds had already closed.
See [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], which records the same sentence as fixed with an empty late-fix diff.

Recurrence, phase 1 of plan learning-mastery-build: seed tasks seed-10 and seed-11 carried defects from a survey list. Commit 31fdc5d "early-answer hazard text, counted checks, Waiting tests (#268)" had already fixed both at the base.
The workers saw it before they wrote code. They made no commit and escalated as PLAN-DEFECT, the right call. Seed-10 asked for the `counted` flag on a right surprise check. Seed-11 asked for Waiting tests in four screens.
Seed-2 hit the same probe from the other side: its tip was already in the integration branch through an earlier merge, so the three-dot diff was empty and the pin transfer said "already merged".
Both fixes were visible at the integration tip: `next.checks > state.checks` in `itemDetailOf` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`.

Second recurrence, phase 1 rerun: at least six late-fix tasks (p1-latefix-6 to 9, 11 and 12) found their defect already gone at the integration tip. Their branch tip equalled the integration tip. The audit pin said resolved, the verdict was `late-fix:at-tip`, and nothing escalated. A late-fix task that adds no commit closes cleanly. Only a regular task with zero commits hits the pin transfer refusal. A late-fix slice can also name a mechanism that a later operator ruling replaced. See [[studied-set-writes-must-not-turn-off-lessons-the-screen-never-showed-and-backfill-must-use-the-old-seed-time]].

Third recurrence, phase 2 of plan starter-tree: seed-1 carried the defect "Watch stays closed after a same-account sign-out and sign-in until a source read". Commit 5319906 from phase 1 task 1 was an ancestor of the base. The worker found `LessonCatalog._keepWatching()` and a passing test, made no commit and escalated as PLAN-DEFECT. The phase held with `held:escalation` though both real tasks landed and the integrated gate was green.
The seed text came from a hypothesis lesson, not a survey. See [[hypothesis-a-firestore-listener-refused-at-sign-out-stays-closed-for-the-same-account-until-a-source-read-restarts-it]]. That lesson said the late-fix diff was unread, so the plan carried the defect forward.
A seed built from an unresolved hypothesis note needs the same grep at the base before dispatch.

Resolution of that run: the Lead checked with git grep that base 7512015 held commit 5319906 (`LessonCatalog._keepWatching`, test 'reopens the watch' in `test/course_live_sync_test.dart`) and ruled seed-1 (#360) dropped. Tasks 5 and 6 (merged at cbca8c0) landed by an escalation-completion land: merge 51a828e, gate green. #360 was closed as already fixed.
This is the second time a Checkpoint 1 ruling seeded a fix-now task for a defect that task 1's own re-entry had fixed before land.
Rule: before seeding a carried late defect, check whether a later commit in the same phase already fixed it.

Rule: before dispatching a fix task, grep the named defect at the current base.
If it is gone, drop the task from the plan.
If an empty task does land in a run, the operator closes it by hand.
A seed list written from a survey goes stale between the survey and the dispatch. Re-check each seed against the base that the run starts from.

Fourth recurrence, phase 3 of plan lessons-and-learning-tree: late-fix tasks p3-latefix-2 and p3-latefix-3 had branch tips equal to the integration tip, because p3-latefix-1 had already fixed the same docs. The audits said resolved, the verdict was `late-fix:at-tip`, and nothing escalated. Their slices named wording that differed from what shipped (J15 title 'sheets' not 'lessons', test plan step 8). A guard test in `test/library_tree_test.dart` pinned the shipped step 8 text, so the audits kept it. Several late-fix slices drawn from one audit list overlap, so group them or check the base before dispatch.

Fifth recurrence, phase 7 of plan lessons-and-learning-tree: the phase's four seeds came from a carried late-defect list, and two were already fixed at base 402f4dc.
- seed-2 (comment on `SeedLessons.isEmpty` in `lib/components/pages/quiet_room_mastery/seed.dart`): commit 53d2dec was an ancestor of the base. The worker made no commit and escalated as PLAN-DEFECT. The phase landed seed-1, 3, 4 and 5 and held with `held:escalation`.
- seed-3 (onboarding welcome says "Then your first lesson"): `lib/quiet_room/onboarding/onboarding_widget.dart` line 292 already read "Then your first practice." from b618182 (#475). This worker did not escalate. It added one `testWidgets` pin in `test/onboarding_flow_test.dart`, and the task landed with three Nit notes.
So a no-op seed has two exits: a zero-commit task escalates, and a task that adds a regression pin lands. The slice also named `test/onboarding_test.dart`, which does not exist. The welcome-step tests live in `test/onboarding_flow_test.dart`.
Rule: when a carried-defect list feeds a seed phase, grep each named literal at the base before dispatch. The rule above ("grep the named defect at the current base") applies to every list, including a list the previous phase's servitor wrote.
Resolution of phase 7 (2026-12-18): the operator ruled to close #479 as already fixed and land the phase by the escalation-completion land. The Lead merged tip dcc751f with --no-ff onto the dev branch (merge 8bb36a4). The resolved gate ran green and the land-advance push and sync-follower both exited 0. This is the third clean escalation-completion land, after the starter-tree run, so the path is routine: rule the empty seed dropped, close its issue, land the real tasks.
Check before seeding: run `git merge-base --is-ancestor <fix-commit> <base>` for each carried late defect. Exit 0 means the fix is already in the base, so drop the seed. Here `git merge-base --is-ancestor 53d2dec 402f4dc` would have exited 0 and saved the escalation.
Grounding: read in the `_refinery22` worktree, which was on `integration/lessons-and-learning-tree/phase-7` with the branch ref equal to landed tip dcc751f (rung 2). Verify still present before acting: Grep `No lesson ticked` in `lib/components/pages/quiet_room_mastery/seed.dart`, and `Then your first practice` in `test/onboarding_flow_test.dart`.

Sixth recurrence, phase 6 of plan sheet-upload-and-extraction: late-fix tasks `p6-latefix-1`, `p6-latefix-4` and `p6-latefix-6` had branch tips equal to the integration tip. Commits `7be53b2` (Task 12), `e446e5e` (`p6-latefix-2`) and `400deb0` (`p6-latefix-5`) had already fixed their defects. Each audit pin said resolved, each verdict was `late-fix:at-tip`, and nothing escalated or held the phase. The slice line numbers had drifted (slice 359, shipped 362; slice 127-129, shipped 135-139), so grep the named construct, not the line. Half of the six late fixes were no-ops because they came from overlapping audit findings of one task. Group late-fix rows that name one file, or check the base before dispatch.

Verify still present before acting: `JpStoreWeb` sentence in `docs/japanese-lessons.md` (line 224) @ phase 3 (read on the integration tip 6273976, refinery worktree). The `counted` expression above was read on the phase 1 refinery worktree at tip 51e2c2e.

Merged from [[a-late-fix-slice-with-a-code-half-and-a-test-half-hides-the-missing-test-when-the-code-half-is-already-at-base]] (sheet-upload-and-extraction phase 3): an empty late-fix diff proves only the code half of a slice. p3-latefix-7 asked for a production fix and a session-page test. Commit 581fc50 had already landed the fix, so the task added nothing and the test was missing. Two seats rated it Major (`late-fix:rejected`), and a second round added the tests.
Rule: when a slice has a code half and a test half, grep the base for the test as well as the defect before dispatch. Before accepting an empty late-fix audit, check that the slice test exists and calls the default path. Compare behavior, not a slice literal, because the literal can be stale while the behavior is right.

## Other pin-transfer escalations (merged 2026-12-25)
- A fix commit made after the audit pin, such as an ace commit for absorb findings, can escalate as `tree-mismatch` and dep-fail the task's dependents. Before you treat the tip as unaudited, compare the tip SHA with the last audited `headSha`. If they match, land the tip by hand. Merged from [[a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents]].
- A task that edits a file a sibling task owns, or a shared register row next to a sibling's row, conflicts at the sibling's pin-transfer rebase and holds the phase. Name the shared file in the plan file map, sequence the sibling after it, and keep format-only commits off shared files. Merged from [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].
