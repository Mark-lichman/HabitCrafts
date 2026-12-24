---
name: a-listening-skill-adds-to-listening-alone-so-a-listed-words-or-kanji-root-can-have-no-adder-and-the-i-did-it-lines-disagree
description: "Resolved in phase 5, a listening item counts toward its own kind and Listening, and the roots row lists only roots with an adder."
metadata:
  promoted: dev/2026-12-11-onboarding@phase-4
  type: project
  keywords: [addsOf, itemCoresOf, addsLine, plusOneLines, Listening root, roots row, no adder, Kanji root, board 22, listening skill, 398, 431, ruling 4A, ruling 5B, I did it celebration]
  provenance: code-verified
  slug: a-listening-skill-adds-to-listening-alone-so-a-listed-words-or-kanji-root-can-have-no-adder-and-the-i-did-it-lines-disagree
  phase: 5
  tags: [goals, tree, resolved, onboarding]
  created: 2026-12-13
---

Resolved in phase 5 (Task 24, #431). In phase 4, `addsOf` sent every item of a listening skill to Listening alone, so a listed root could have no adder and the I did it lines said Words.
The operator ruled on 2026-12-13, and the code follows both rulings.

- Ruling 5B: `itemCoresOf` in `lib/quiet_room/goals/goal_tree_widget.dart` counts an item toward its own kind (Words for a word, Grammar for any other) and, in a listening skill, toward Listening too. One item adds to two core skills.
- Ruling 4A: the roots row lists the core skills that some skill adds to (a non-zero `addsOf` count). Kanji never shows, because no `ItemKind` is a kanji.
- The I did it celebration follows. `plusOneLines` in `lib/quiet_room/goals/self_assessment_widget.dart` now draws a Listening line, and the rest note under it covers that line too.
- Fallback while item kinds are unknown: `goalTreeOf` with no `kindOf` lists the roots the skills name, less Kanji. A hand-made skill that names Words with no item can list a root with no adder in that state only. `test/goal_tree_test.dart` pins the fallback.

Rule: when a change re-routes how a kind of item is counted, grep every reader of the old split (tree adds line, celebration lines, roots row) and say in one place which readers follow the new rule.
Two small slips rode along in Task 24 and the audits caught both: a doc line widened past 100 columns, and a test name that covered only half its assertion. A rename of a rule needs a re-read of each sibling doc and test title.
Related: [[the-i-did-it-celebration-lists-one-conversation-point-where-the-ffassess-board-lists-three-lines]], [[the-core-skill-kanji-row-has-no-count-because-item-kind-has-no-kanji-and-the-plan-bars-a-model-change]], [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `itemCoresOf` in `lib/quiet_room/goals/goal_tree_widget.dart` and `Listening` in `lib/quiet_room/goals/self_assessment_widget.dart`.

> archived 2026-12-23: resolved — moved to archive
