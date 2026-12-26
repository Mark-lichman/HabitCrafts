---
name: task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer
description: A zero-commit task escalates empty-unmatched at pin transfer, even with an approving audit
metadata:
  promoted: dev/2026-12-18-sheet-upload-and-extraction@phase-6
  type: project
  keywords: [pin transfer, empty-unmatched, already merged, zero commit task, seed-1, no-op task, held:escalation, docs/japanese-lessons.md, JpStoreWeb, plan staleness, seed-10, seed-11, PLAN-DEFECT, regression pin test, carried late defect, stale slice literal, merge-base --is-ancestor, escalation-completion land, operator ruling, test half, late-fix:rejected, p3-latefix-7, tree-mismatch, ace commit, absorb nit, relaunch holds again, standards-enforcement]
  provenance: code-verified
  slug: task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer
  phase: 3
  tags: [war, pin-transfer, escalation, plan-mismatch, jp-sync]
  created: 2026-11-20
---

A plan task whose defect is already fixed at the base adds no commit. The audit approves it, but the pin transfer refuses it.
The probe says `empty-unmatched` (or "already merged" when the task tip is already in the integration branch): zero task commits and no patch id.
The engine escalates the task, and the phase holds with `held:escalation` though nothing is wrong with the code.

First seen in phase 3 of the jp-sync run: seed-1 asked to fix the `JpStoreWeb` sentence in `docs/japanese-lessons.md`, which phase 2's late-fix rounds had already fixed.
It recurred in at least six more runs (learning-mastery-build, starter-tree, lessons-and-learning-tree, sheet-upload-and-extraction, standards-enforcement).
Seed lists drawn from a survey, a carried late-defect list, an unresolved hypothesis note or overlapping audit findings all went stale before dispatch.

Rules:
- Before dispatching a fix task, grep the named defect at the current base. If it is gone, drop the task.
- For each carried late defect with a known fix commit, run `git merge-base --is-ancestor <fix-commit> <base>`. Exit 0 means the fix is in the base, so drop the seed.
- Grep the named construct, not a line number or slice literal. Slice line numbers drift, and a slice literal can differ from shipped wording that a test pins. Compare behavior.
- When a slice has a code half and a test half, grep the base for the test as well. An empty late-fix diff proves only the code half.
- Group late-fix rows that name one file or come from one task's audit findings. A finding the engine routes to a later task's owner also becomes a late-fix row.

Exits:
- A late-fix task with no commit closes cleanly as `late-fix:at-tip`. Only a regular task with zero commits hits the refusal.
- A no-op seed that adds a regression pin test lands normally.
- An escalated empty seed: the operator rules it dropped, closes its issue, and lands the real tasks by an escalation-completion land. This path is now routine.

Related pin-transfer escalations:
- A fix commit after the audit pin, such as an ace commit for an `absorb` Nit, escalates as `tree-mismatch` and dep-fails the task's dependents. Compare the tip SHA with the last audited `headSha`. If it differs, read the commit and land it by hand after the full gate. A relaunch will hold again. In standards-enforcement phase 2, the operator hand-merged Task 8 and the relaunch then cleared the chain. See [[a-done-when-grep-that-counts-a-yaml-key-by-name-also-counts-the-same-key-in-a-different-section-so-the-count-after-the-specced-edit-is-still-two]] for the first hold of that task.
- A task that edits a file a sibling task owns conflicts at the sibling's pin-transfer rebase. Name the shared file in the plan file map, sequence the sibling after it, and keep format-only commits off shared files.

Verify still present before acting: the `JpStoreWeb` sentence in `docs/japanese-lessons.md`, `LessonCatalog._keepWatching` in `lib/quiet_room/lesson_catalog.dart`, "No lesson ticked" in `lib/components/pages/quiet_room_mastery/seed.dart`, and `test/adopted_files_partial_cut_rows_test.dart`.
