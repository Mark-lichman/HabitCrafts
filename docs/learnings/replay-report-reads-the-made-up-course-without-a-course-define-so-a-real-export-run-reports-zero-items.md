---
name: replay-report-reads-the-made-up-course-without-a-course-define-so-a-real-export-run-reports-zero-items
description: The test plan runs the replay report with only EXPORT, so a real export reads the made-up catalog
metadata:
  type: project
  keywords: [replay_report, tool/replay_report.dart, --dart-define=COURSE, EXPORT, learning-mastery-test-plan, replayLog, items the catalog does not know, vacuous pass, pre-merge check, Mastered 0]
  provenance: code-verified
  slug: replay-report-reads-the-made-up-course-without-a-course-define-so-a-real-export-run-reports-zero-items
  phase: 6
  tags: [doc-cascade, operator-step, open-defect, vacuous-pass]
  created: 2026-12-05
---

Task 27 pointed `tool/replay_report.dart` at the made-up course when `--dart-define=COURSE` is absent. The tool header documents the define.
`docs/testing/learning-mastery-test-plan.md` step 2 of section 4 still gives only `--dart-define=EXPORT=<path>`. A person who follows it replays Mark's real export against a catalog that holds none of his item ids.
`replayLog` skips attempts for items the lookup does not know. The report then shows items 0 and Mastered 0, which satisfies the pass rows "every item has a state" and "Mastered under the new rule is 0" with no real check. The only warning is one line, `items the catalog does not know: N`.

Fix, from four seats: add `--dart-define=COURSE=<folder that holds jp_grammar.json and jp_lessons.json>` to the doc command, and change the pinned command string in `test/replay_report_test.dart` in the same commit. That test pins the exact EXPORT-only text, so the doc and the test must move together.

Status at the landed tip: still open. Every seat marked it `absorb` with `phaseClose: true`, meaning the phase-close sweep would take it. The phase held, so the sweep never ran. A default input that changes from real to made-up turns a failing check into a passing one, so test the "unknown items" count as a failure, not a note.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]].

Grounding: read at the `_refinery` worktree whose branch ref equals the landed tip 4ba73de (rung 2). At that tip `tool/replay_report.dart` reads `COURSE` and line 83 of the test plan has no COURSE define. Verify still present before acting: Grep `replay_report` in `docs/testing/learning-mastery-test-plan.md`.
