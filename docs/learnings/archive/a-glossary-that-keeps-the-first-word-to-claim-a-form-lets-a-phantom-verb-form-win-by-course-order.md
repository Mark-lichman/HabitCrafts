---
name: a-glossary-that-keeps-the-first-word-to-claim-a-form-lets-a-phantom-verb-form-win-by-course-order
description: "A form-to-word map that keeps the first claimant shows the wrong English when a phantom form comes earlier in the course."
metadata:
  type: project
  keywords: [WordGlossary, _formTiers, phantom form, ichidan godan ambiguity, i-row masu stem, first claim wins, course order, kaite, gloss lookup, word_gloss.dart]
  provenance: code-verified
  slug: a-glossary-that-keeps-the-first-word-to-claim-a-form-lets-a-phantom-verb-form-win-by-course-order
  phase: 2
  tags: [word-gloss, verbs, ordering, design-update]
  created: 2026-12-09
---

An i-row ます stem such as かい (from かいます, buy) reads as both a godan and an ichidan verb. The dictionary-form code makes forms for both readings, so one reading yields a phantom form: かいて, which is also the real て form of かきます (write).

If `WordGlossary` keeps the first word that claims a form, the winner depends on course order. With かきます before かいます the real form wins. With the order reversed, a tap on かいて shows "buy". The same happens for かえる, whose phantom かえて shadows 変えて.

The Task 15 audit found this as a Minor. It was fixed before land. At the phase 2 tip `934fa09`, `lib/quiet_room/word_gloss.dart` registers forms in tiers (`_formTiers`): each word's own kana first, then the forms of its unambiguous reading, then forms of the other reading, which only fill forms no word claimed. Audit finding resolved in a fix round before land: this is recorded as the fix pattern, with no live instance.

Rule: when a lookup map merges forms from several readings, register the certain forms first and let the ambiguous ones fill gaps only. Test the reverse course order, with the phantom word listed before the real one.
Related: [[verbs-are-written-in-dictionary-form-never-masu-form]], [[a-matcher-given-extra-forms-must-test-the-exact-answer-before-any-containment-overlap]].

Grounding: Grep on the `_refinery` worktree of the design-update run, branch ref equal to the landed tip (rung 2). Verify still present before acting: Grep `_formTiers` in `lib/quiet_room/word_gloss.dart`.

> archived 2026-12-14: resolved — moved to archive
