---
name: a-words-file-stores-kanji-as-a-list-so-a-string-branch-reading-it-is-dead-until-a-fixture-carries-the-real-shape
description: "The words file stores kanji as a list, so a kanji-is-String branch never runs and a fixture without the key hides it."
metadata:
  type: project
  keywords: [parseSampleHoldings, sample sheet, kanji list, JpWord.fromJson, _strings, dead branch, test fixture shape, material step, kana example, onboarding sample]
  provenance: code-verified
  slug: a-words-file-stores-kanji-as-a-list-so-a-string-branch-reading-it-is-dead-until-a-fixture-carries-the-real-shape
  phase: 5
  tags: [onboarding, fixtures, pattern, resolved]
  created: 2026-12-14
---

The sample list in onboarding shows example words from a sample's words file. Task 14 first tested `item['kanji'] is String` to pick the shown word.
The shipped words file stores `kanji` as a list of strings. `lib/quiet_room/lesson_catalog.dart` reads it with `_strings(json, 'kanji')`, so the String branch never ran.
Every example fell back to the kana, which is right for a learner who knows no kanji, so the screen looked correct.
The test fixture had no `kanji` key at all, so nothing ran the branch and nothing pinned the kana choice.

The fix has two parts. `parseSampleHoldings` in `lib/quiet_room/onboarding/material_step.dart` now takes the example word from the kana alone.
The fixture in `test/onboarding_flow_test.dart` now carries `'kanji': ['水']`, and the test asserts the kanji text is absent.

Rule: when code reads a field of a shipped file, copy the field's real shape into the fixture, including fields the code should ignore. A fixture that leaves a key out proves nothing about the branch that reads it.
Related: [[an-end-state-naming-one-real-sentence-needs-a-test-that-reads-the-shipped-asset-not-a-made-up-fixture]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `parseSampleHoldings` in `lib/quiet_room/onboarding/material_step.dart` and `kanji` in `test/onboarding_flow_test.dart`.

> archived 2026-12-23: resolved — moved to archive
