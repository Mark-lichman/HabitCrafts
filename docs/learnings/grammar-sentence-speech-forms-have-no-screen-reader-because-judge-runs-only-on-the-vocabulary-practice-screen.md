---
name: grammar-sentence-speech-forms-have-no-screen-reader-because-judge-runs-only-on-the-vocabulary-practice-screen
description: End state 10 says the practice screen judges 頭が痛いんです, but no screen passes a sentence form to judge()
metadata:
  type: project
  keywords: [speechForms, GrammarExample, PracticeItem, listenOnce, judge, practice screen, grammar speak drill, Azure, End state 10, device check 4, sentence_speech, plan wording gap]
  provenance: code-verified
  slug: grammar-sentence-speech-forms-have-no-screen-reader-because-judge-runs-only-on-the-vocabulary-practice-screen
  phase: 2
  tags: [speech, plan-mismatch, consumer-gap, operator-decision]
  created: 2026-12-03
---

Plan mismatch, still open at the phase 2 landed tip.
End state 10 and the deferred device check 4 say the practice screen accepts 頭が痛いんです. The practice screen judges vocabulary cards only. Its deck is illustrated words, loaded in `quiet_room_practice_widget.dart`.
`GrammarExample.speechForms` and `PracticeItem.speechForms` in `lib/quiet_room/lesson_catalog.dart` are read only by tests. The grammar speak drill scores sentences through Azure and never calls `judge`. `docs/japanese-lessons.md` says so.
The only `listenOnce` caller passes `card['kana']` and `wordKanjiForms(card)`.
The headache card `L17_29` reads いたいです with context あたまが. It judges 頭が痛いです correct through its word forms. The sentence with ん is unverified there, which is never wrong.
So the sentence case holds at the `judge` seam and in the shipped data, not on a card a learner can reach.

Four audit seats rated it Minor or Nit and left it to the operator. Open question: reword End state 10 and device check 4 to 頭が痛いです, or add a sentence path to a screen.
Before running device check 4 on 頭が痛いんです, expect `unverified` on the headache card.
Related: [[an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture]], [[web-say-it-cards-gate-on-web-speech-but-score-by-azure-recording]], [[not-quite-card-is-reachable-only-in-tests]].

Locate-cue: grep `speechForms` under `lib` and expect only `lib/quiet_room/lesson_catalog.dart` and a header comment in `lib/components/pages/quiet_room_practice/speech_service.dart`. Verify still present before acting.
Grounding: the `_refinery` worktree of this run had HEAD equal to the landed tip (rung 2).
