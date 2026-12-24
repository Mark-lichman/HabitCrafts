---
name: a-chart-with-fixed-label-heights-in-a-fixed-box-overflows-under-the-unclamped-text-scale-so-measure-the-labels
description: "The English trend chart first hard-coded 14 px labels in a 72 px box, and now measures the labels with TextPainter and the ambient TextScaler."
metadata:
  type: project
  keywords: [EnglishTrendChart, text scale, textScaler, TextPainter, fixed height, overflow, CustomPainter, labelHeight, heightFor, rowY, accessibility, big_goal_widget]
  provenance: code-verified
  slug: a-chart-with-fixed-label-heights-in-a-fixed-box-overflows-under-the-unclamped-text-scale-so-measure-the-labels
  phase: 3
  tags: [flutter, layout, text-scale, design-update]
  created: 2026-12-09
---

Task 12 (design-update phase 3) drew the English trend chart with `SizedBox(height: 72)` and a painter constant of 14 px per label. The labels use `qrText` at size 11. An auditor computed about 15.4 px per label at scale 1, and about 92 px for three labels at scale 2.0. At that scale the column overflows the box. From about scale 1.3 the grid lines and dots no longer sit level with the labels. The audit says the app does not clamp the text scale. Only two files in `lib` read `textScaler`, both in the chat overlay and the check-in slider.

The fix landed before the tip (audit-resolved). `EnglishTrendChart` in `lib/quiet_room/goals/big_goal_widget.dart` now has:
- `labelHeight(style, scaler)`, which lays out each row label with `TextPainter` and the ambient `MediaQuery.textScalerOf(context)`.
- `heightFor(label)`, which returns `max(minHeight, rows * label + (rows - 1) * labelGap)` with `minHeight` 72 and `labelGap` 8.
- `rowY(row, height, label)`, which puts each dot level with its label.

Pattern: when a painter draws marks beside `Text` widgets, size the box from the measured label height under the live text scaler. A constant tuned at scale 1 passes every default-scale test and fails on a phone with a large font setting. A test needs a `MediaQuery` with a `TextScaler` above 1 to catch it.

Grounding: Read of `EnglishTrendChart` on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Verify still present before acting: Grep `labelHeight` in `lib/quiet_room/goals/big_goal_widget.dart`.

> archived 2026-12-23: resolved — moved to archive
