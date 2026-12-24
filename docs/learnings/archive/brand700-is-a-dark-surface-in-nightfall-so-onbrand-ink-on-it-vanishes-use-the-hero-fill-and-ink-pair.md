---
name: brand700-is-a-dark-surface-in-nightfall-so-onbrand-ink-on-it-vanishes-use-the-hero-fill-and-ink-pair
description: In Nightfall brand700 and onBrand are both dark, so a check drawn that way is near invisible
metadata:
  type: project
  keywords: [Nightfall, brand700, onBrand, heroFill, heroInk, CheckCircles, progress_marks, dark theme contrast, QuietRoomTokens, token pair, check mark invisible]
  provenance: code-verified
  slug: brand700-is-a-dark-surface-in-nightfall-so-onbrand-ink-on-it-vanishes-use-the-hero-fill-and-ink-pair
  phase: 1
  tags: [theme, contrast, tokens, design-update]
  created: 2026-12-08
---

In `lib/flutter_flow/quiet_room.dart` the Quiet Room tokens map differently per palette. In Daylight, `brand700` is the hero blue and `onBrand` is white. In Nightfall, `brand700` maps to `Nightfall.brandHero` (dark `0xFF22303D`) and `onBrand` maps to `Nightfall.canvas` (dark `0xFF14191D`).
Task 4's first `CheckCircles` filled the passed circle with `brand700` and drew the check in `onBrand`. In Nightfall that is about 1.3:1, so a passed check read weaker than a dashed waiting circle. Daylight looked right, so the Daylight tests passed.
Fix, landed: `CheckCircles` in `lib/quiet_room/progress_marks.dart` uses `t.heroFill` with `t.heroInk`, the pair the #319 right-answer card already uses (`lib/components/pages/quiet_room_mastery/right_answer.dart`). `heroInk` is white in both palettes.
Rule: when a fill token is a "hero surface" in one palette, pair it with `heroInk`, not `onBrand`. Add a Nightfall widget test that asserts the icon colour is not the fill colour.

Still faint at the landed tip, left by choice: the filled check circle is about 1.2:1 against the Nightfall surface, and `skillColour` maps listening and conversation about 1.17:1 apart in Nightfall. Both keep a semantics label. Nightfall is not reachable: `lib/main.dart` holds `ThemeMode.light`. The board row 1 phone backstop covers it.
Other `onBrand` uses in `session_widget.dart`, `item_detail_widget.dart` and `probe_widgets.dart` sit on `brand600` fills, so this defect does not apply there.

Grounding: Read and Grep on the `_refinery` worktree, HEAD equal to the landed tip `77b94af` (rung 2). Verify still present before acting: Grep `heroFill` in `lib/quiet_room/progress_marks.dart`.

> archived 2026-12-23: resolved — moved to archive
