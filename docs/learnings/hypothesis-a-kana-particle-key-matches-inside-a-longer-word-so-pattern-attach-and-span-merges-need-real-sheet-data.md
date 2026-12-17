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
- Pattern attach: `_fromLean` attaches an example to a pattern when `e.plain.contains(p.key)`. A one-kana key such as に or の matches inside a word like にほんご. The example then gets a fill-the-key try, and `_blankKey` falls back to blanking the key inside that word. A test pins this fallback, so the fix is not mechanical.
- Span merge: `_span` marks a word as used when any form of two or more characters is a substring of an example. A kana verb みます matches inside のみます. Overlapping pattern spans merge, and a block past 45 tries stands as one lesson, by design. One chance hit at each end of a 30-word sheet could give a lesson of about 40 minutes against the 15 minute ceiling.

Audit ruled both follow-ups (barrier: underspecified). The right rule needs real extracted sheets. Candidate: match kana-only forms on a whole phrase tile or a tile ending in the form, and keep substring matching for kanji forms.

Related fix that did land: an example holding two keys now feeds a fill try for each pattern, not only the first in sheet order.

Rule: when the first real extracted sheet arrives, measure lesson length and attach counts before trusting the made-up fixtures.

Grounding: landed tip not readable (cwd on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings pinned at 56e2283 and 506200b. Named constructs not re-read at the tip. Verify before acting: Grep `_span` and `_blankKey` in the builder.
