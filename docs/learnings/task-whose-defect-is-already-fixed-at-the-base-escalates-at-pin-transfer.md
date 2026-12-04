---
name: task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer
description: A task with zero commits escalates as empty-unmatched at pin transfer, though the audit approves it
metadata:
  type: project
  keywords: [pin transfer, empty-unmatched, already merged, zero commit task, seed-1, no-op task, held:escalation, docs/japanese-lessons.md, JpStoreWeb, plan staleness, seed-10, seed-11, PLAN-DEFECT]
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

Rule: before dispatching a fix task, grep the named defect at the current base.
If it is gone, drop the task from the plan.
If an empty task does land in a run, the operator closes it by hand.
A seed list written from a survey goes stale between the survey and the dispatch. Re-check each seed against the base that the run starts from.

Verify still present before acting: `JpStoreWeb` sentence in `docs/japanese-lessons.md` (line 224) @ phase 3 (read on the integration tip 6273976, refinery worktree). The `counted` expression above was read on the phase 1 refinery worktree at tip 51e2c2e.
