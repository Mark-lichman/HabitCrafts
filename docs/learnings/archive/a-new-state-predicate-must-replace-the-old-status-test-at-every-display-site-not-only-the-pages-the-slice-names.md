---
name: a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names
description: waitsForCheck hid the review day on three screens while five sites still tested status waiting
metadata:
  type: project
  keywords: [waitsForCheck, MasteryState, nextReviewLine, MasteryStatus.waiting, next review day, check date, session verdict, topic page, lesson page, Topics list, Mastered after miss, predicate sweep]
  provenance: agent-unverified
  slug: a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names
  phase: 2
  tags: [mastery, display, sibling-sweep, cascading-impact]
  created: 2026-12-03
---

Task 10 added `MasteryState.waitsForCheck`: Waiting, or Mastered after a miss reset its checks. The item page, the study record rows and the practice verdict used it, so no check date showed.
The first audit pin found five sibling sites that still tested `status == MasteryStatus.waiting`: `nextReviewLine` (shared by the topic page, lesson page and Topics list) and the session verdict.
A Mastered item that missed a check showed "Next review" on those screens, while its item page showed none. That breaks the guardrail that a surprise check date is never shown.
The worker had put it on an Ignore list as out of scope. Every file was already in the task diff, so the audit kept it in scope.
Fix, landed in Task 10 round 1: `nextReviewLine` takes the `MasteryState` and returns null when it waits. All callers pass `stateOf(id)`. The session verdict uses `waitsForCheck`.
Audit finding resolved in a fix round before land: recorded as pattern, not live instance.

Rule: when a task adds a predicate that widens an old status test, grep the old test (`MasteryStatus.waiting`) across `lib` and replace it at each display site. Some uses should stay, for example the label switch, the topic counts and the scheduler.
Plan note: `lib/components/pages/quiet_room_mastery/topic_index.dart` still counts a Waiting item under learning. Its comment named Task 10 as the owner. Verify the comment before acting.
Also: `docs/japanese-lessons.md` still names removed `kClearsToMaster` and `kFinalGapDays`. Task 22 owns it.
Related: [[a-deprecated-shim-keeps-old-consumers-compiling-while-they-read-the-old-meaning]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

> archived 2026-12-23: resolved — moved to archive
