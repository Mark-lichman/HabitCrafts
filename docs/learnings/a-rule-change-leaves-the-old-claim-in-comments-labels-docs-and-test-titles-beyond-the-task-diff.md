---
name: a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff
description: After New moved to studied lessons only, the old intake wording stayed in several places
metadata:
  type: project
  keywords: [daily intake, starts from the first lesson, kNotQueuedLine, stale copy, comment lag, SeedLessons.isEmpty, seed confirm copy, japanese-lessons.md, straggler, phase-close sweep, old rule wording, side-event kind list, studied lesson comment]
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

Why the plan missed it: the doc rewrite task greps only old-rule terms, and its terms did not match these phrases. Each task slice listed files, not phrases.
Rule: when a task changes a rule, grep the old claim by its distinctive phrases across `lib`, `test` and `docs`, then list every hit in the slice or the phase-close sweep.
A user-visible label constant counts as copy. Its test pins the old string, so change both.
Related: [[japanese-lessons-doc-storage-prose-is-owned-by-no-task]], [[lesson-doc-must-hold-no-bare-counts]] and [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].

Grounding: Grep on the `_refinery` worktree of this run, whose HEAD equals the landed tip `822e214` (rung 2). Verify still present before acting: Grep `daily intake` under `lib` and `Keep-sharp` in `docs/japanese-lessons.md`.
