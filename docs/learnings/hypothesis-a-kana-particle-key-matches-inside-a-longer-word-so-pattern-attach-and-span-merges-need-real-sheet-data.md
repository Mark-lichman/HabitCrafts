---
name: hypothesis-a-kana-particle-key-matches-inside-a-longer-word-so-pattern-attach-and-span-merges-need-real-sheet-data
description: "Hypothesis: substring matches on one-kana keys may mis-attach examples and merge lessons on a real sheet, unchecked on real data."
metadata:
  type: project
  keywords: [_span, substring match, particle key, fillKey, _blankKey, attach example, kana word in word, lesson merge, one long lesson, real sheet, follow-up, barrier underspecified]
  provenance: agent-unverified
  slug: hypothesis-a-kana-particle-key-matches-inside-a-longer-word-so-pattern-attach-and-span-merges-need-real-sheet-data
  phase: 1
  tags: [hypothesis, lessons, follow-up, lessons-and-learning-tree]
  created: 2026-12-17
---

Hypothesis, not a confirmed defect. No real course sheet is in the repo, so both cases below are unmeasured.

Two substring rules in `lib/quiet_room/lessons/lesson_builder.dart` may misfire on real data:
- Pattern attach: `_fromLean` attaches an example to a pattern when `_keyOf(e, p.allKeys)` finds a key. `_keyOf` prefers a phrase tile that ends in the key, but falls back to `e.plain.contains(key)`. A one-kana key such as に or の can still match inside a word like にほんご through that fallback. `_blankKey` keeps the same fallback and blanks the first match in the sentence. A test pins this fallback, so the fix is not mechanical.
- Span merge: `_span` and `_uses` mark a word as used when any form of two or more characters is a substring of an example. A kana verb みます matches inside のみます, and overlapping pattern spans merge into one block.

Mitigated: a merged block past `_maxTries` no longer stands as one long lesson. `_splitBlock` (#568) splits it so each pattern keeps only the words its own texts use. A chance substring hit can still tie patterns into a larger block than intended.

Audit ruled both follow-ups (barrier: underspecified). The right rule needs real extracted sheets. Candidate: match kana-only forms on a whole phrase tile or a tile ending in the form, and keep substring matching for kanji forms.

Related fix that did land: an example holding two keys now feeds a fill try for each pattern, not only the first in sheet order.

Rule: when the first real extracted sheet arrives, measure lesson length and attach counts before trusting the made-up fixtures.

Verify before acting: Grep `_keyOf`, `_blankKey`, `_uses`, `_span` and `_splitBlock` in the builder.
