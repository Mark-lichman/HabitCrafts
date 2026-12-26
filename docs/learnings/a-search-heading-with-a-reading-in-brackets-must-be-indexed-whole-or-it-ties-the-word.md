---
name: a-search-heading-with-a-reading-in-brackets-must-be-indexed-whole-or-it-ties-the-word
description: A grammar heading added to the topic search splits into pieces and its reading outranks the word
metadata:
  type: project
  keywords: [topic index, TopicIndex.search, _Field, whole, itemHeading, search rank, exact hit, plain form, reading, じしょ, grammar heading]
  provenance: code-verified
  slug: a-search-heading-with-a-reading-in-brackets-must-be-indexed-whole-or-it-ties-the-word
  phase: 4
  tags: [search, grammar, ranking, deviation]
  created: 2026-12-05
---

Seed-4 made the plain English grammar heading searchable, so `search('plain form')` finds the grammar point. The slice literal was `_addItemField(item.id, itemHeading(item))`.
`_Field` in `lib/components/pages/quiet_room_mastery/topic_index.dart` splits text at brackets and commas into pieces, and `rank` returns 0 (exact) when a piece equals the query. A heading such as "dictionary form (じしょ) + のは［ adj ］です" has the piece "じしょ". A search for じしょ then scored an exact hit on the grammar point and tied the word L02_01.
The fix is an in-band deviation: `_addItemField(item.id, itemHeading(item), whole: true)`. A whole field has no pieces, so the reading is only a contains hit (rank 2) and "plain form" is a prefix hit (rank 1).
Tests pin it: the `test/topic_index_test.dart` test "a grammar point is found by its plain English heading, and the heading's bracketed kana never outranks a word" checks that `plain form` finds `mari.L26.1` and that `search('いぬ').first` is `L02_01`. The `test/topics_widget_test.dart` test "a search for the plain English grammar heading finds the row it titles" covers the screen. No test searches じしょ itself.

Rule: before adding a field to a ranked index, check how the field's text splits. A reading or a gloss inside brackets will tie the word it describes. The only caller of `TopicIndex.search` in `lib` is `topics_widget.dart`, so no other screen saw a rank change.
Related: [[a-plain-grammar-heading-must-reach-every-reader-of-item-title-and-the-search-index-but-never-the-audio]].

Verify still present before acting: Grep `whole: true` in `topic_index.dart` (the `_addItemField(item.id, itemHeading(item), whole: true)` call).
