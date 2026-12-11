---
name: a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own
description: Task 6 was told to use Task 5 chips but Task 5 shipped none, so QrChoice sits in a screen file
metadata:
  type: project
  keywords: [QrChoice, chips, FilterChip, ChoiceChip, shared controls, quiet_room_controls, plan slice, downstream task, Task 5, Task 6, mechanism latitude]
  provenance: code-verified
  slug: a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own
  phase: 2
  tags: [plan-mismatch, quiet-room, shared-controls]
  created: 2026-12-10
---

The Task 6 slice said to restyle big goal setup "with the Task 5 controls: its Save, its date picker and its chips".
Task 5 shipped `QrPrimaryButton`, `QrSecondaryButton`, `QrQuietLink`, `QrHeading` and `showQrDayPicker` in `lib/quiet_room/quiet_room_controls.dart`. It shipped no chip.
The Task 6 file list excluded that file, so Task 6 could not add one there.
Task 6 built a public `QrChoice` inside `lib/quiet_room/goals/big_goal_widget.dart`, with a 48 px target and selected semantics. The mechanism latitude allowed it, so no issue was filed.

Costs that stay:
- Small goal setup (`lib/quiet_room/goals/goal_setup_widget.dart`) still draws its own `FilterChip` and `ChoiceChip` in the stock theme, so the two setups draw chips differently.
- A later screen that needs a choice chip imports a screen file or writes its own. Task 8 can import `QrChoice`.
- The controls file header does not list `QrChoice`.

Rule: when a slice names a control from another task, grep that task's slice for it. If it is absent, either add it to the earlier task or let the later task put it in the shared file.

Verify still present before acting: Grep `class QrChoice` in `lib/quiet_room/goals/big_goal_widget.dart` @ phase 2, read at the landed tip cbca8c0 (rung 2).
