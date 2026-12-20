---
name: a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice
description: "Own-sheet items merged into the catalog reached the glossary, the Look at the sheet link, probe labels and choice order, each needing its own fix."
metadata:
  type: project
  keywords: [ownSheetItems, withOwnSheetItems, ItemDef.sheetId, WordGlossary.fromCatalog, lessonOpenerFor, ChooseProbe, TypedFillProbe, choiceOrder, DiscussToggle, discuss list, core skills, catalog consumers]
  provenance: agent-unverified
  slug: a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice
  phase: 3
  tags: [pattern, flutter, sheet-upload-and-extraction, partly-open]
  created: 2026-12-20
---

Phase 3 task seed-2 put the items of a learner's own ready sheets into the catalog that the daily plan, session and tree read. Audit then found one consumer after another that the diff never touched.
Each consumer assumed every item was a course item.

Found and absorbed before land, so read them as patterns:
- The daily session showed Look at the sheet on an own-sheet card. `lessonTargetOf` sent it to a course screen that holds no such item, and the tap marked the card reviewed so the answer earned no credit. Fix: pass no opener when `item.sheetId != null`.
- `ownSheetItems` copied each try's choices unrotated, and the lesson tries list the right answer first. The daily card showed the answer at index 0 every time. Fix: apply `choiceOrder` as the lesson screen does.
- `WordGlossary.fromCatalog` took every word item, and an own word's first probe asks with the word itself, so tap-for-English showed the word as its own gloss. A word equal to a course kana also merged into the course gloss. Fix: skip items with a `sheetId`.
- `ChooseProbe` and `TypedFillProbe` print fixed cloze labels ("Choose the missing part", "Fill in the missing part"), but own-sheet tries have no blank. Fix: an optional `label` parameter with a neutral label on own-sheet cards.

Left open at land:
- The Discuss list reads the course-only catalog. A Discuss mark on an own-sheet card shows the raw item id and an untappable row. Operator ask: show the title through the merged catalog, or hide the toggle on own-sheet cards.
- All goals loads core skills over the course catalog alone, while Home loads them over the merged one. A mastered own-sheet hear item counts toward Listening on Home and not on All goals. Operator ask: merge in both, or in neither.
- `TypedFillProbe` still shows the hint "Type in hiragana". The audit could not show a wrong grade, because a kanji answer routes to self-check.

Rule: before merging a new source into `ItemCatalog.items`, grep the readers of `ItemCatalog.load` and of `.items`, and list each one in the plan. Write a test per consumer that mounts the real host with the merged catalog, not only the helper. Four launch sites had no test that pinned the merge, so reverting the merge line in one host kept the gate green.

Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]] and [[a-replay-that-reads-a-course-only-lookup-erases-the-mastery-of-an-uploaded-sheet-item-so-every-replay-site-needs-the-own-sheet-lookup]].

Grounding: the fixed items are audit findings resolved in a fix round before land, recorded as pattern, not live instance. The open items rest on audit rationale. No rung reached the landed tip: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. Verify still present before acting: Grep `sheetId` in `lib/quiet_room/word_gloss.dart` and `lib/components/pages/quiet_room_mastery/session_widget.dart`.
