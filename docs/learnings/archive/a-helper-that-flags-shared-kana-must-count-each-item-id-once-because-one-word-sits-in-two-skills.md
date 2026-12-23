---
name: a-helper-that-flags-shared-kana-must-count-each-item-id-once-because-one-word-sits-in-two-skills
description: "A shared-kana check keyed on the title alone marks a lone word as shared when the same word sits in two skills"
metadata:
  type: project
  keywords: [sameKanaOf, shared kana, itemListLabel, starter tree, listening skill, duplicate item, dedupe by id, English in brackets, homophone label]
  provenance: code-verified
  slug: a-helper-that-flags-shared-kana-must-count-each-item-id-once-because-one-word-sits-in-two-skills
  phase: 2
  tags: [starter-tree, labels, pattern, dedupe]
  created: 2026-12-12
---

`sameKanaOf` returns the kana that two or more different words share. The starter tree feeds it every skill's tools across the whole tree.

In the Pass an exam template, the listening skill holds word items of lessons 26 to 50. The same words also sit in the word-sheet skill of their lesson. One word then appears twice in the input.

A check that tests only `seen.add(item.title)` reads that one word as two words with one kana. The lone word then prints as `みます (to see)` with bracketed English, against the helper's own rule that a single word keeps its plain kana.

Fix, present at the landed tip: track item ids first and skip an id already seen, then test the title. The audit found the defect in a fix round and the fix landed before the phase closed.

Rule: when a helper counts distinct things for a label rule, dedupe by id before it compares a display key. The same item can sit in two parents.

Test note: add a case that feeds the same item twice and expects an empty set. `test/item_label_test.dart` is the file.

Verify still present before acting: Grep `ids.add(i.id)` in `lib/quiet_room/item_label.dart` (found at line 77 @ phase 2).

Grounding: landed tip 5291fc3, read through the refinery worktree whose HEAD equals the tip (rung 2). Whether the repeated-item test landed was not checked.

> archived 2026-12-23: resolved — moved to archive
