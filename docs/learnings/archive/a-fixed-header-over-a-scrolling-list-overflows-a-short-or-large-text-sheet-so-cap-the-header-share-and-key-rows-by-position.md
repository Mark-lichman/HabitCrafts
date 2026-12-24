---
name: a-fixed-header-over-a-scrolling-list-overflows-a-short-or-large-text-sheet-so-cap-the-header-share-and-key-rows-by-position
description: "A header above an Expanded list in a height-capped panel overflows on a landscape phone or a large text scale unless it has a height cap."
metadata:
  type: project
  keywords: [TreePanelWidget, RenderFlex overflow, header cap, kTreePanelHeaderShare, ConstrainedBox, SingleChildScrollView, short viewport, text scale, duplicate keys, GlobalKey, tree-row, ensureVisible]
  provenance: code-verified
  slug: a-fixed-header-over-a-scrolling-list-overflows-a-short-or-large-text-sheet-so-cap-the-header-share-and-key-rows-by-position
  phase: 3
  tags: [gotcha, flutter, layout, lessons-and-learning-tree]
  created: 2026-12-17
---

Task 24 moved the tree panel's gains above the item list and let the list scroll on its own. The header (title, pill, newest gains) sat in a plain `Column` outside any scroll.

The header measured about 205 px at 1x text. The phone sheet caps the panel at 0.8 of the view height. On a landscape phone the list kept under one row. At a larger text scale the header exceeded the cap and `RenderFlex` overflowed, because a non-flex child is not shrunk. The old panel scrolled as a whole, so this was a new edge.

Fix at the tip: the header sits in a `ConstrainedBox` capped at `kTreePanelHeaderShare` (0.5) of the height, with its own `SingleChildScrollView`. The list is `Flexible`. Two tests use a 400x360 view at 1.0x and 1.5x text scale. They expect no exception and the current row inside `tree-items`.

Second gotcha, same file. A lesson can list one item id twice, because `Lesson.items` has no uniqueness rule. Rows keyed by item id then throw "Duplicate keys" in debug and test builds, and the one `GlobalKey` for the now row is duplicated. Rows now key by position (`tree-row $n`), and only the first row with the current id takes the now key.

Upward reveal gap: the audit noted that no test covered scrolling back up to an early row after a misses round. The fix status of that Nit is not confirmed here.

Rule: in a panel with a finite height, cap every non-scrolling section at a share of it. Test it at a short height and a large text scale. Key list rows by position when the source may repeat an id.

Grounding: Read on the `_refinery` worktree whose HEAD equalled the landed tip 2d789d3 (rung 2). Verify still present before acting: Grep `kTreePanelHeaderShare` and `tree-row` in `lib/quiet_room/tree/tree_panel_widget.dart`.

> archived 2026-12-23: resolved — moved to archive
