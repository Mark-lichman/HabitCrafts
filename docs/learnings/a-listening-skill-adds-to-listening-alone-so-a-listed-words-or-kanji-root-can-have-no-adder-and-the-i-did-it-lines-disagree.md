---
name: a-listening-skill-adds-to-listening-alone-so-a-listed-words-or-kanji-root-can-have-no-adder-and-the-i-did-it-lines-disagree
description: "Since 398 a listening skill adds to Listening alone, so a listed root can have no adder and the I did it lines still say Words."
metadata:
  type: project
  keywords: [addsOf, addsLine, plusOneLines, Listening root, roots row, no adder, Kanji root, board 22, listening skill, 398, open ask, I did it celebration]
  provenance: code-verified
  slug: a-listening-skill-adds-to-listening-alone-so-a-listed-words-or-kanji-root-can-have-no-adder-and-the-i-did-it-lines-disagree
  phase: 4
  tags: [goals, tree, plan-mismatch, open-ask, onboarding]
  created: 2026-12-13
---

Task 11 fixed #398: `addsOf` in `lib/quiet_room/goals/goal_tree_widget.dart` sends every item of a skill whose roots hold Listening to Listening, and to nothing else.
The plan slice said a root the tree lists always has a skill that adds to it. Three gaps remain at the landed tip. All three are parked as open asks, and no ruling exists.

1. Roots with no adder. `goalTreeOf` lists the union of every skill's roots. `addsOf` credits only Listening, Words, Grammar and Conversation.
   The Read-a-book kanji skill (`extraRoots: {CoreSkill.kanji}` in `lib/quiet_room/goals/starter_tree.dart`, no items) lists Kanji, and `ItemKind` has no kanji member, so nothing adds to it.
   A tree whose only Words-bearing skill is a listening skill also lists Words with no adder. Real trees usually hold a sheet skill beside it, so this is narrow.
   The invariant test passes only because its fixture keeps a word-sheet skill beside the listening skill.
2. Alone or both. Counting a listening item toward its own kind as well fixes gap 1 for Words and Grammar. It makes one item count toward two roots in the adds line. Kanji stays unbacked either way.
3. Celebration lines. `plusOneLines` in `lib/quiet_room/goals/self_assessment_widget.dart` still maps a word to Words and any other kind to Grammar, with no Listening branch.
   So the tree reads "adds 3 Listening" and the I did it celebration for the same skill reads "+3 Words". The polish pass fixed only its doc comment, which now says the list still splits by kind.
   The 2026-12-09 ruling made the celebration's Words and Grammar lines a ruled surface, so changing it needs an operator ruling.

Rule: when a change re-routes how a kind of item is counted, grep every reader of the old split (tree adds line, celebration lines, roots row) and say in one place which readers follow the new rule.
Related: [[the-i-did-it-celebration-lists-one-conversation-point-where-the-ffassess-board-lists-three-lines]], [[the-core-skill-kanji-row-has-no-count-because-item-kind-has-no-kanji-and-the-plan-bars-a-model-change]], [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `4b6f24b`, the second parent of the landed merge `503b475` (rung 2). Verify still present before acting: Grep `CoreSkill.listening` in `lib/quiet_room/goals/goal_tree_widget.dart` and `plusOneLines` in `lib/quiet_room/goals/self_assessment_widget.dart`.
