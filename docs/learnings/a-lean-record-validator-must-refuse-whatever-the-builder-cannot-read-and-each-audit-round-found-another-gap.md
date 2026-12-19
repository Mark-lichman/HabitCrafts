---
name: a-lean-record-validator-must-refuse-whatever-the-builder-cannot-read-and-each-audit-round-found-another-gap
description: "lean.errors() passed records that lean.build() could not read, in three different ways across three rounds."
metadata:
  type: project
  keywords: [lean.errors, lean.build, ruby_errors, KANA_EXTRA, is_kana, brace reading, split on whitespace, tile romaji, closing wa particle, validator builder gap, course_upload refusal]
  provenance: agent-unverified
  slug: a-lean-record-validator-must-refuse-whatever-the-builder-cannot-read-and-each-audit-round-found-another-gap
  phase: 1
  tags: [pattern, pipeline, validation, lessons-and-learning-tree]
  created: 2026-12-17
---

`course_upload.py` refuses a lean file when `errors()` in `pipeline/jp/lean.py` names a broken record. The claim is that `errors()` names every record `build()` cannot read. Three audit rounds on Task 3 each found a hole in that claim:

1. A braced reading in Latin letters, such as 水{mizu}を. `ruby_errors` checks only that a bracket follows a kanji, has a reading and holds no kanji. It never checks the reading is kana. Fix: test each brace body with `is_kana`.
2. A space inside a braced reading, such as 水{み ず}を. `common.KANA_EXTRA` contains the ASCII space and U+3000, so `is_kana` passes it. `_tiles` then splits on whitespace and cuts the brace in two. Fix: refuse any whitespace in a reading.
3. A tile ending in a braced は, such as 母{はは}。. `kana_of` drops the brace boundary, so the tile read as a particle and gave "hawa". Pass the tile rule only when the surface itself ends in は or へ.

Pattern: a permissive character class used for "is it kana" also admits separators. A later whitespace split or surface-versus-reading step then breaks on valid-looking data.

Rule: when a builder splits, joins or re-reads text, add each of its steps as a refusal case in the validator's parametrized broken-record test, and add the builder's own round-trip as a check (tiles join back to the plain text).

Open ruling at land: a set-line item such as こんにちは reads "konnichiha" because items are read as written. Whether a phrase item should apply the tile rule is undecided.

Grounding: landed tip not readable (cwd on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings pinned at 9f950d5, 116dce6 and d1d0fc7. Rounds 1 and 2 were absorbed and the final audit approved with only the space finding listed. Treat as pattern, not live instance. Verify before acting: Grep `_example_errors` in `pipeline/jp/lean.py`.
