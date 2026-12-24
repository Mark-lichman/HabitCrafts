---
name: an-iconbutton-moved-onto-an-opaque-container-needs-a-transparent-material-under-material-2-or-its-ink-is-hidden
description: An IconButton under an opaque Container fill loses its splash, hover and focus ink in a Material 2 theme
metadata:
  type: project
  keywords: [IconButton ink, InkResponse, splash, focus indicator, hover, useMaterial3 false, transparent Material, opaque Container, BoxDecoration color, keyboard focus, Hear it speaker]
  provenance: code-verified
  slug: an-iconbutton-moved-onto-an-opaque-container-needs-a-transparent-material-under-material-2-or-its-ink-is-hidden
  phase: 4
  tags: [flutter, widget, accessibility, quiet-room]
  created: 2026-12-10
---

The app theme sets `useMaterial3: false` (`lib/main.dart`, light and dark). In that mode `IconButton` builds a bare `InkResponse` (`icon_button.dart` in the Flutter SDK). It paints its ink on the nearest ancestor `Material`.
Flutter paints ink first and children after. If an opaque `BoxDecoration(color: ...)` sits between the button and that `Material`, the fill covers the splash, hover and focus highlight.
Tap, tooltip and semantics still work. A keyboard user on web who tabs to the button sees no focus indicator.

Phase 4 Task 11 hit this. It moved the word card's "Hear it" speaker out of the card's own transparent `Material` and into a `Row` inside the outer `Container` with `color: t.surface`. The audit found the lost ink, and the landed code wraps the button in `Material(color: Colors.transparent, child: IconButton(...))`, as `_gradePill` already does.
The wrapper adds no semantics node, so the `Hear it` semantics test stays valid.

Rule: when a change moves an `InkWell` or `IconButton` under a filled `Container`, give it its own transparent `Material`. A widget test does not show missing ink, so the audit reading is the guard.

Verify still present before acting: Grep `Colors.transparent` near `Hear it` in `lib/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart` @ phase 4, read on the `_refinery` worktree at the landed tip (rung 2).
Related: [[a-semantics-with-excludesemantics-over-an-inkwell-drops-the-tap-action-unless-the-semantics-sets-ontap]].

> archived 2026-12-23: resolved — moved to archive
