---
name: a-grammar-fill-cue-drops-any-part-that-holds-an-accepted-answer-so-the-plain-title-can-give-way-to-the-goal
description: The free cue on a fill card hides a title or goal that contains the answer, so it can show less than the plan example
metadata:
  type: project
  keywords: [fillCueOf, fill card cue, grammar point title, never the answer, itemHeading, catalog goal, めいし＋なら, kFillCueKey, fill_card_cue_test, cue leaks answer]
  provenance: code-verified
  slug: a-grammar-fill-cue-drops-any-part-that-holds-an-accepted-answer-so-the-plain-title-can-give-way-to-the-goal
  phase: 1
  tags: [fill-card, hint, copy, design-update]
  created: 2026-12-08
---

Task 13 added a free cue line under "Fill in the missing part" on grammar fill cards. A blank can take more than one right answer, so the cue says which point the card practices.
`fillCueOf` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` builds it from the plain heading (`itemHeading`) plus the catalog goal, for example "plain form (ふつう)＋んです（explanation）: explain a reason". The plan's example was shorter, "〜んです: giving a reason", and the audit accepted the difference.
The rule that wins over the plan example: the cue never gives the answer away. `fillCueOf` squashes spaces and drops any part that contains the answer or an accepted form. A heading that holds the answer, such as めいし＋なら (which asks なら), gives way to the goal alone. If both parts hold it, the cue is null. A particle cloze is not a grammar point and gets no cue.
Test: `test/fill_card_cue_test.dart` runs every grammar fill card through `standardProbeBuilder` and asserts the cue names the point and holds no answer. It covers the heading-gives-way path and the particle case. "Show grammar hint" stays a paid hint.
Rule: when a free line is built from catalog text, test it against every item's answers, not one fixture. A heading can spell the answer.
Related: [[a-plain-grammar-heading-must-reach-every-reader-of-item-title-and-the-search-index-but-never-the-audio]].

Grounding: Read on the `_refinery` worktree, HEAD equal to the landed tip `77b94af` (rung 2). Verify still present before acting: Grep `fillCueOf` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart`.
