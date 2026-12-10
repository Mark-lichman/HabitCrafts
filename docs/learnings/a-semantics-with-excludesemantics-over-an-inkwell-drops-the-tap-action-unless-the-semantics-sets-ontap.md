---
name: a-semantics-with-excludesemantics-over-an-inkwell-drops-the-tap-action-unless-the-semantics-sets-ontap
description: A Semantics node with excludeSemantics over an InkWell hides the tap action unless the node sets onTap
metadata:
  type: project
  keywords: [excludeSemantics, Semantics onTap, InkWell, screen reader, TalkBack, tap action, containsSemantics hasTapAction, day picker, QrChoice, accessibility]
  provenance: code-verified
  slug: a-semantics-with-excludesemantics-over-an-inkwell-drops-the-tap-action-unless-the-semantics-sets-ontap
  phase: 2
  tags: [accessibility, semantics, quiet-room, widget]
  created: 2026-12-10
---

A `Semantics(button: true, label: ..., excludeSemantics: true)` node replaces every child semantic. The child `InkWell` tap action is then not exposed.
A screen reader announces a button and has no action to fire.
Phase 2 Task 5 found this on the Quiet Room day picker cell. The fix was `onTap: open ? () => ... : null` on the `Semantics` node itself.
Task 6 then wrote `QrChoice` with the same `onTap` on its `Semantics` node from the start.

Rules:
- Put the same callback on the `Semantics` node as on the `InkWell`.
- Test it with `tester.ensureSemantics()` and a `hasTapAction` check, for an open and a closed cell.
- `containsSemantics` is deprecated in the pinned Flutter and gives an info only. `ci.yml` runs `flutter analyze` with `--no-fatal-infos`.

Live instances at the phase 2 tip (no `onTap` on the node): `_gradePill` and the word card in `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart` (two `excludeSemantics: true` sites). The audits called these out of the task diff and left them.
Ruled by the operator (Mark, 2026-12-10): fix both lesson-screen wrappers in Phase 3 as a seeded task.
Fixed shape: `lib/quiet_room/quiet_room_controls.dart` (`_cell`) and `lib/quiet_room/goals/big_goal_widget.dart` (`QrChoice`).

Related: [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]], the same trap that a green widget test does not run the arm that matters.

Verify still present before acting: Grep `excludeSemantics` in `lib/` @ phase 2, read on the `_refinery` worktree at the landed tip cbca8c0 (rung 2).
