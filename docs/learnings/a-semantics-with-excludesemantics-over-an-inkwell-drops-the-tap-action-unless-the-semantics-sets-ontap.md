---
name: a-semantics-with-excludesemantics-over-an-inkwell-drops-the-tap-action-unless-the-semantics-sets-ontap
description: A Semantics node with excludeSemantics over an InkWell hides the tap action unless the node sets onTap
metadata:
  promoted: dev/2026-12-09-starter-tree@phase-4
  type: project
  keywords: [Hear it speaker, dead tap strip, excludeSemantics, Semantics onTap, InkWell, screen reader, TalkBack, tap action, containsSemantics hasTapAction, day picker, QrChoice, accessibility]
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

Phase 3 update (audit-attested, not re-read by the servitor): seeded task seed-2 added `onTap` to both lesson-screen wrappers, with a widget test in `test/quiet_room_lesson_test.dart` for a screen reader tap on the card and the pills. It merged with a gate-green approve at pin `57a18ee`, so the "live instances" above are fixed at the phase 3 tip.
Phase 3 left one gap: the "Hear it" speaker `IconButton` sat inside the word card, and the card keeps `excludeSemantics: true`, so a screen reader could not reach it.
Phase 4 (Task 11, ruling #371) closed it. The speaker is now a sibling of the card in a `Row`, outside the excludeSemantics node, as the grade pills sit. `test/quiet_room_lesson_test.dart` finds it by tooltip or label `Hear it`, because `IconButton` puts its tooltip in `SemanticsNode.tooltip`.
The trade-off stays open as an operator `ask`: the strip under the speaker, about 46 px wide, belongs to no tappable widget, so a tap there no longer turns the card. The fix would build the card body in a `Stack` and overlay the speaker with `Positioned`. No test taps that strip.
Ink side effect of the same move: [[an-iconbutton-moved-onto-an-opaque-container-needs-a-transparent-material-under-material-2-or-its-ink-is-hidden]].
Verified at the phase 4 landed tip. Verify before acting: Grep `Hear it` in `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`.

Phase 5 recurrence (onboarding plan, Task 16): the new `ProgressDotsInfoButton` in `lib/quiet_room/progress_dots_info.dart` wrapped an `InkWell` in `ExcludeSemantics` under a `Semantics` node with `button` and `label` and no `onTap`. Two audit seats caught it, and a late-fix task put `onTap: () => showProgressDotsInfo(context)` and `excludeSemantics: true` on the node, as `big_goal_widget.dart` does.
The task test only used `find.bySemanticsLabel`, which checks the label and not the action, so it could not fail. A new widget still repeats this trap unless the worker reads this lesson, so a plan slice that adds a tappable icon should name the `hasTapAction` check.
Related: [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]], the same trap that a green widget test does not run the arm that matters.

Verify still present before acting: Grep `excludeSemantics` in `lib/` @ phase 2, read on the `_refinery` worktree at the landed tip cbca8c0 (rung 2).
