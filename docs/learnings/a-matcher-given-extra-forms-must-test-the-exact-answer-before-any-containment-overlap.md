---
name: a-matcher-given-extra-forms-must-test-the-exact-answer-before-any-containment-overlap
description: Passing a card's speech forms into judge() demoted a correct kana answer to close until the exact check moved first
metadata:
  type: project
  keywords: [judge, speech_service, kanjiForms, wordKanjiForms, close vs correct, overlap loop, containment, kana equality, context card, L07_08, regression from widening input, Judgement.close]
  provenance: agent-unverified
  slug: a-matcher-given-extra-forms-must-test-the-exact-answer-before-any-containment-overlap
  phase: 2
  tags: [speech, regression, ordering, plan-faithfulness]
  created: 2026-12-03
---

When a task widens what a matcher receives, audit what the new input does to answers that were right before.

Phase 2, Task 9: the practice screen began passing each word card's published `speech` forms to `SpeechService.judge`.
Eight context cards (for example `L07_08`, kana かけます, context でんわを) carry only a context form, 電話{でんわ}を かけます, with no word-alone form.
The learner said exactly the card kana, かけます. The form needs the context, so the exact form match failed. The kanji-form overlap loop then found かけます inside 電話をかけます and returned `close`.
Before the change these cards passed no forms, so the kana equality check returned `correct`. The practice screen tallies `close` as help, so a right answer lost its clean credit.
Two audit seats found it at round 3. The tests missed it because the only published-card tests covered `L17_29`, which also has a word-alone form.

Fix, landed in round 3: `judge` compares the normalised transcript to the expected kana and returns correct before the form-overlap loop.

Rule: in a judge, order the checks exact match, then kana equality, then containment or overlap. Add a test that feeds the plain expected answer to every card shape, including a card that has only a context form.
Audit finding resolved in a fix round before land: recorded as pattern, not live instance.
Related: [[a-deprecated-shim-keeps-old-consumers-compiling-while-they-read-the-old-meaning]].

Locate-cue: the ordering guard sits in `lib/components/pages/quiet_room_practice/speech_service.dart` in `judge`. Verify still present before acting.
Grounding: the `_refinery` worktree of this run had HEAD equal to the landed tip (rung 2).
