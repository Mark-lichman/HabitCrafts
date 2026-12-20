---
name: the-item-page-play-button-splits-a-table-row-title-at-the-first-colon-but-an-own-sheet-table-title-is-the-caption-alone
description: "The play button takes a table title after its first colon, but an own-sheet table title has no row part."
metadata:
  type: project
  keywords: [itemSpokenText, _tableRowText, play button, item_detail_widget, tableRow, own sheet, ownSheetItems, item.label, sheetId, kJapaneseText, ja-JP voice, table title]
  provenance: code-verified
  slug: the-item-page-play-button-splits-a-table-row-title-at-the-first-colon-but-an-own-sheet-table-title-is-the-caption-alone
  phase: 5
  tags: [open, item-page, own-sheet, sheet-upload-and-extraction]
  created: 2026-12-20
---

The item page play button (#494) says `itemSpokenText(item)`. It returns null, so no button draws, when the text holds no Japanese (`kJapaneseText`).
For a course table row the title is '<table title>: <row>' (built in `item_catalog.dart`). Five audit rounds on task 11 moved the button from `item.title` to the row text alone, so the ja-JP voice never reads the English table title. A test pins it.

The split applies to every `ItemKind.tableRow`. An own-sheet table item has a different title. `ownSheetItems` in `lesson_builder.dart` sets `title: item.label` and `sheetId`, and the label is the table caption with no row part.
So a caption such as '助数詞: counters' says 'counters', which has no Japanese, and the button vanishes. A caption such as 'Counters: 個, 本' drops its first part. No harm results, but own-sheet items are the purpose of the plan.
The round 6 audit proposed the fix: split only when `item.sheetId == null`, and add a test with `ItemDef(kind: tableRow, sheetId: 's1', title: 'Counters: 何')`. The last audit round did not mention it again, and the tip has no `sheetId` read in the helper. The phase landed with it open. How often a real sheet caption holds ': ' is not measured.

Pattern: when a helper parses a title by its shape, check every source that builds that kind of item. Related: [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]], [[a-plain-grammar-heading-must-reach-every-reader-of-item-title-and-the-search-index-but-never-the-audio]].
Also the seed line reads `item.lesson`, which own-sheet items never set, so their seed row names no lesson.

Grounding: rung 2, the `_refinery` worktree of the phase 5 run, whose reflog tip is the landed tip. Verify still present before acting: Read `itemSpokenText` and `_tableRowText` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` (lines 161-171) and `ownSheetItems` in `lib/quiet_room/lessons/lesson_builder.dart` (title at line 248).
