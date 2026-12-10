---
name: word-tap-reaches-the-review-session-only-because-practice-now-builds-no-word-gloss-scope
description: "Tap-a-word needs a WordGlossScope above the probe, and only the Review session builds one."
metadata:
  type: project
  keywords: [WordGlossScope, GlossedText, PracticeSessionWidget, Practice now, tap a word, plain Text fallback, Review session, item_detail_widget, scope gap]
  provenance: code-verified
  slug: word-tap-reaches-the-review-session-only-because-practice-now-builds-no-word-gloss-scope
  phase: 2
  tags: [word-gloss, practice, scope, design-update]
  created: 2026-12-09
---

`GlossedText` in `lib/quiet_room/word_gloss.dart` draws plain text when no `WordGlossScope` sits above it. The session host builds that scope at `session_widget.dart` (Task 15, End state 8). `PracticeSessionWidget` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` hosts the same probe widgets and builds no scope.

So at the phase 2 landed tip `ae7431d`, a card in Practice now has no tap on a word. The feature is absent there, not half-wired. Two audit seats found no cascade defect. Late-fix `p2-latefix-1` added a test in `test/word_gloss_test.dart` that scans `lib` for `WordGlossScope(` and expects only the Review session to build one, so a later plan that adds the scope to Practice now must change that test too.

The plan chose this: End state 8 checks the Review session, and Task 15's Files list omits `item_detail_widget.dart`. A later plan must decide whether Practice now gets the taps. If it does, the hinted write must reach that host too, or a tap there would show English and keep the tick.

Rule: a feature carried by an inherited widget reaches only the hosts that build it. List the hosts of a shared probe widget before a plan says "every card".
Related: [[show-english-is-help-in-pick-and-hear-but-free-in-write-and-say]], [[a-word-tap-counts-as-help-but-the-lesson-doc-help-lists-and-grades-table-do-not-name-it]].

Grounding: Grep on the `_refinery` worktree of the design-update run, branch ref equal to the landed tip (rung 2). Verify still present before acting: Grep `WordGlossScope` in `lib/components/pages/quiet_room_mastery/` and expect no hit in `item_detail_widget.dart`.
