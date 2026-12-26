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

A `Semantics(button: true, label: ..., excludeSemantics: true)` node replaces every child semantic. The child `InkWell` tap action is then not exposed. A screen reader announces a button and has no action to fire.

Rules:
- Put the same callback on the `Semantics` node as on the `InkWell`.
- Test it with `tester.ensureSemantics()` and a `hasTapAction` check, for an open and a closed state. A `find.bySemanticsLabel` check reads only the label, so it cannot fail on this trap.
- A plan slice that adds a tappable icon should name the `hasTapAction` check. The trap recurred in a new widget after it was fixed elsewhere.
- `containsSemantics` is deprecated in the pinned Flutter and gives an info only. `ci.yml` runs `flutter analyze` with `--no-fatal-infos`.

Fixed everywhere it was found: every `excludeSemantics: true` site now sets `onTap` on the node, with the comment "excludeSemantics drops the InkWell's own tap action, so the Semantics carries it." The sites are `_cell` in `lib/quiet_room/quiet_room_controls.dart`, `QrChoice` in `lib/quiet_room/goals/big_goal_widget.dart`, `ProgressDotsInfoButton` in `lib/quiet_room/progress_dots_info.dart`, and the grade pills and word card in `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart`. The "Hear it" speaker sits outside the card's excludeSemantics node, overlaid with `Positioned` in a `Stack` and padded by `_speakerReserve` (#378), so no dead tap strip is left.

Ink side effect of moving the speaker: [[an-iconbutton-moved-onto-an-opaque-container-needs-a-transparent-material-under-material-2-or-its-ink-is-hidden]].
Related: [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]], the same trap that a green widget test does not run the arm that matters.

Verify still present before acting: Grep `excludeSemantics` in `lib/` and check each hit sets `onTap`.
