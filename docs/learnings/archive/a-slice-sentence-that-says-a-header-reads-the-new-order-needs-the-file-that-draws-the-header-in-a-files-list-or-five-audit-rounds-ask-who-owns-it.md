---
name: a-slice-sentence-that-says-a-header-reads-the-new-order-needs-the-file-that-draws-the-header-in-a-files-list-or-five-audit-rounds-ask-who-owns-it
description: "Task 12's slice said the practice header reads the board order, but no Files list named the pill's file."
metadata:
  type: project
  keywords: [probeStateLabel, probe_widgets, kBoardFormatOrder, inBoardOrder, AttemptFormat.values, format order, #489, practice header, Files list, owner, state pill, End state 9]
  provenance: code-verified
  slug: a-slice-sentence-that-says-a-header-reads-the-new-order-needs-the-file-that-draws-the-header-in-a-files-list-or-five-audit-rounds-ask-who-owns-it
  phase: 5
  tags: [resolved, plan-mismatch, files-list, sheet-upload-and-extraction]
  created: 2026-12-20
---

End state 9 says one format order holds everywhere (#489). Task 11 made `kBoardFormatOrder` in `progress_marks.dart` and sorted the item page by it.
The probe state pill (`probeStateLabel` in `probe_widgets.dart`) looped `AttemptFormat.values`, so it read Pick, Hear, Say, Write.
Task 12's slice said the practice header reads the order from Task 11. Its Files list named `right_answer.dart`, `session_widget.dart` and one test, and `session_widget.dart` draws no format row. Nine pinned pill strings in five test files also had to change.

Task 11 audit seats raised this as an ask in five rounds, as Minor, with a fork: add `probe_widgets.dart` to Task 12's Files, or leave the pill. Task 12's own seat found nothing to hold. Task 12 landed with mapped tests `probe_widgets_test`, `lesson_page_test`, `topics_widget_test` and `mastery_debug_test`.
At the tip `probeStateLabel` loops `kBoardFormatOrder`, so the ask is resolved by Task 12 itself.

Pattern: when a slice says "X reads the order", grep the file that draws X and the tests that pin its strings, and put both in the Files list. An unowned surface costs one ask per audit round per task.
Related: [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]], [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].
A related case did not conflict: Task 11 edited `test/your_tree_test.dart`, which Task 13 owned, with a no-op constant swap. Task 13 had `deps: [11]`, so it rebased onto the edit and pin transfer was clean.

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Grep `kBoardFormatOrder` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` (found at lines 113 and 180).

> archived 2026-12-23: resolved — moved to archive
