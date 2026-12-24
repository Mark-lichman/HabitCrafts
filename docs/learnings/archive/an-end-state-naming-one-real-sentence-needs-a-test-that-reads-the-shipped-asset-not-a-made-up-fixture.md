---
name: an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture
description: The headache sentence test passed on made-up data while the shipped form lacked the kanji 痛
metadata:
  type: project
  keywords: [speech_dictionary, publish.py, speech_spellings.json, jp_speech, 頭が痛いんです, made-up fixture, oracle, end state proof, shipped asset, draft_speech, kanji source, pytest published file]
  provenance: code-verified
  slug: an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture
  phase: 2
  tags: [speech, tests, oracle, plan-faithfulness, pipeline]
  created: 2026-12-03
---

End state 10 of the learning-mastery plan names one sentence: 頭が痛いんです must match あたまが いたいんです through its speech-only kanji form.
At the first audit pin of Task 9, the unit tests passed on a hand-built row and a made-up vocabulary that held いたい with the kanji 痛い. The published `jp_grammar.json` read 頭{あたま}が いたいんです。 with no 痛.
Cause: `speech_dictionary` in `pipeline/jp/publish.py` took kanji only from vocabulary words with exactly one `kanji` spelling. The real vocabulary held いたい only inside the phrase いたいです, with no `kanji` field. So 痛 could never be drafted.
Three audit seats raised it as Major. The worker had chained from the Done-when command, not from the shipped data.

Fix: a small reviewed table, `pipeline/jp/speech_spellings.json`, now feeds `speech_dictionary` through `speech_spellings()`. The published-file tests in `pipeline/jp/tests/test_speech_kanji.py` and the published-course group in `test/speech_service_test.dart` read the shipped assets.

Rule: when an end state names a specific real sentence, one test must read the shipped file for that sentence. A fixture that adds the missing data proves the code, not the product.
Plan note: `pipeline/jp/catalog.py` lists no source row for `speech_spellings.json`. The Task 19 and 20 slices must repoint the published-file tests, since they read `assets/lessons`, a path the plan removes.
Related: [[a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it]], [[tests-must-not-pin-state-a-later-task-flips]].

Locate-cue: `pipeline/jp/speech_spellings.json` and `speech_spellings` in `pipeline/jp/publish.py` at phase 2. Verify still present before acting.
Grounding: the `_refinery` worktree of this run had HEAD equal to the landed tip (rung 2).

> archived 2026-12-23: resolved — moved to archive
