---
name: a-plain-grammar-heading-must-reach-every-reader-of-item-title-and-the-search-index-but-never-the-audio
description: A grammar title shown in plain English needs one shared helper at every display site
metadata:
  type: project
  keywords: [itemHeading, plainGrammarHeading, ItemDef.title, ふつうForm, plain form, grammar heading, topic_index, SearchHit, search index, teach card audio, display-only mapping]
  provenance: code-verified
  slug: a-plain-grammar-heading-must-reach-every-reader-of-item-title-and-the-search-index-but-never-the-audio
  phase: 3
  tags: [display, sibling-sweep, search, cascading-impact]
  created: 2026-12-04
---

Plan Task 13 says grammar headings show plain English names, for example "plain form (ふつう)" in place of "ふつうForm".
`ItemDef.title` for a grammar item is the raw pattern. The task applied `plainGrammarHeading` on only the grammar screen and the lesson page rows.
The item page, the topic page and Topics search hits still showed the raw term, so one point had two names in one flow.

Fix, landed as late-fix `p3-latefix-1`: a shared `itemHeading(ItemDef)` in `lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart` maps a grammar item through `plainGrammarHeading` and leaves other kinds alone. The sites that import it now include the item page, topic page, Topics list, Discuss list, debug page, welcome-back, the session end card and the teach card title.
Do not change `item.title` itself. The teach card sends the raw pattern to audio, so the fix must be display-only.

Still live at the landed tip (read at `508225b`, the second parent of landed merge `efbdc75`): `lib/components/pages/quiet_room_mastery/topic_index.dart` indexes only `item.title` (line 554) and builds `SearchHit` with `item.title` (line 371).
A search for "plain form" finds no grammar point, though the row it would match shows that name. The audit asked for one more indexed field, `itemHeading(item)`, and the polish pass did not land it.

Rule: when a task changes how a field is shown, grep every reader of the field. Give the display sites one shared helper, add the shown text to the search index, and keep speech and stored ids on the raw value.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Verify still present before acting: Grep `String itemHeading` in `quiet_room_grammar_widget.dart` and `_addItemField(item.id, item.title)` in `topic_index.dart` @ phase 3. Read on the `_refinery` worktree of this run, whose HEAD was `508225b` (rung 2). The landed merge has the same source tree by the audit log.

> archived 2026-12-23: resolved — moved to archive
