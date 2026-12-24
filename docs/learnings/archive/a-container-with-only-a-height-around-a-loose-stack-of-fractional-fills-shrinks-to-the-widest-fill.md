---
name: a-container-with-only-a-height-around-a-loose-stack-of-fractional-fills-shrinks-to-the-widest-fill
description: "A bar track built as Container(height) with a loose Stack of fractional fills collapses to the widest fill."
metadata:
  type: project
  keywords: [bar track, Container height, Stack loose fit, FractionallySizedBox, canvasSunken, empty bar draws nothing, StackFit.expand, double.infinity width, progress bar layout, tester.getSize]
  provenance: agent-unverified
  slug: a-container-with-only-a-height-around-a-loose-stack-of-fractional-fills-shrinks-to-the-widest-fill
  phase: 2
  tags: [flutter, layout, progress-bar, tests, design-update]
  created: 2026-12-09
---

Audit finding resolved in a fix round before land: this is recorded as a pattern, with no live instance named.

Task 7 first drew each core-skill bar as `Container(height: 6, color: track)` holding a `Stack` of two `FractionallySizedBox` fills, inside a `Column` with `crossAxisAlignment.start`. The width constraint is loose there. A `Container` with only a height wraps its child. A `Stack` with the default `StackFit.loose` sizes to its widest non-positioned child. Each fractional fill is f times the width, so the track shrinks to the larger fill.

The result: the track never shows past the fill, a 60 percent bar looks solid, and an empty bar has width 0 and draws nothing. The tests only checked that a bar key and its Semantics label existed, so none could fail.

Two fixes are known. The task's fix gave the track `width: double.infinity`. The sibling bar in `lib/quiet_room/goals/goal_tree_widget.dart` uses `SizedBox(height: 6)` around `Stack(fit: StackFit.expand)`.
Test rule: read the bar width with `tester.getSize` and compare it to the row width, with an empty bar in the fixture. The fix round added such a test ("every bar draws a full-width track, the empty ones included").

Provenance note: Task 7 landed in the phase 2 relaunch (landed tip `ae7431d`). At its second parent `8d3ec59`, `lib/components/pages/quiet_room_mastery/core_skills.dart` has `width: double.infinity` at the track, next to a `Stack(`. That confirms the fix is present. The layout reasoning is still an auditor's reading of the Flutter stack and shifted-box sources, so this stays agent-unverified. Verify still present before acting: Grep `double.infinity` in `core_skills.dart` (rung 2, `_refinery` worktree).
Related: [[a-widget-test-that-awaits-a-real-asset-read-needs-a-real-time-poll-not-zero-length-pumps]].

> archived 2026-12-23: resolved — moved to archive
