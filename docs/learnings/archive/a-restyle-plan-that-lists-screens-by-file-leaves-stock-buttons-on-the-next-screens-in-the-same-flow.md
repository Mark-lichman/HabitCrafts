---
name: a-restyle-plan-that-lists-screens-by-file-leaves-stock-buttons-on-the-next-screens-in-the-same-flow
description: Phase 2 moved goal setup, tree and quest log to Quiet Room controls and left three screens one tap away with stock buttons
metadata:
  type: project
  keywords: [stock Material buttons, FilledButton, OutlinedButton, TextButton, skill_detail_widget, self_assessment_widget, milestone_reminder, Quiet Room controls, restyle, backstop row 1, End state 6]
  provenance: code-verified
  slug: a-restyle-plan-that-lists-screens-by-file-leaves-stock-buttons-on-the-next-screens-in-the-same-flow
  phase: 2
  tags: [plan-mismatch, quiet-room, coverage, backstop]
  created: 2026-12-10
---

The starter-tree plan said "the goal screens show no stock date picker, no blue link and no back arrow on a tab page" (End state 6).
The tasks listed only setup, tree, quest log and big goal setup. The End state 6 tests cover only those screens.
Three goal screens one tap from the tree still draw stock Material buttons in the theme blue:
- `lib/quiet_room/goals/skill_detail_widget.dart` (2 buttons: I did it, Practice them now)
- `lib/quiet_room/goals/self_assessment_widget.dart` (8 stock button sites)
- `lib/quiet_room/goals/milestone_reminder.dart` (2 buttons)

Four audit seats raised it. No task owned the files, so it was a note, not a hold. It lands on backstop row 1, the phone look.
The phase seat marked End state 9 unverified, because no artifact shows the phone.

Ruled by the operator (Mark, 2026-12-10): skill detail, self assessment and the milestone reminder keep stock buttons in this plan. They move to the Quiet Room controls in the next plan.

Rule: when an End state says "the goal screens", grep the whole flow for `FilledButton`, `OutlinedButton`, `TextButton` and `showDatePicker` under `lib/quiet_room/goals/`. Assign every hit to a task or to a named later cleanup.
A test that counts stock buttons per screen cannot find a screen the plan did not name.

Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]], the same gap for a rule change.

Verify still present before acting: Grep `FilledButton|OutlinedButton|TextButton` in `lib/quiet_room/goals/` @ phase 2, read on the `_refinery` worktree at the landed tip cbca8c0 (rung 2: 12 hits in those 3 files, none elsewhere).

> archived 2026-12-14: resolved — moved to archive
