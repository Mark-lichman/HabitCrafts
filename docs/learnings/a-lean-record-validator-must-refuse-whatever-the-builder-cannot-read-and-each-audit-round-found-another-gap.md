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

`course_upload.py` refuses a lean file when `errors()` in `pipeline/jp/lean.py` names a broken record. The claim is that `errors()` names every record `build()` cannot read. Three audit rounds each found a hole in that claim:

1. A braced reading in Latin letters, such as 水{mizu}を. Fixed: `_brace_errors` and `_sentence_errors` refuse a brace body that `is_kana` rejects.
2. A space inside a braced reading, such as 水{み ず}を. `KANA_EXTRA` in `pipeline/jp/common.py` holds the ASCII space and U+3000, so `is_kana` passes it. `_tiles` then splits on whitespace and cuts the brace in two. No whitespace-in-reading refusal shows in `lean.py` or `ruby.py` on main, so this gap may still be open. Recheck before relying on it.
3. A tile ending in a braced は, such as 母{はは}。, read as a particle. Fixed: `_ends_with_particle` checks the printed phrase, so a は inside braces is a reading.

Pattern: a permissive "is it kana" character class also admits separators. A later whitespace split or surface-versus-reading step then breaks on valid-looking data.

Rule: when a builder splits, joins or re-reads text, add each of its steps as a refusal case in the validator's broken-record test. Add the builder's own round-trip as a check (tiles join back to the plain text).

Settled since: ruling (b), 2026-12-17, reads a `phrase` item's closing は as the particle, so こんにちは is konnichiwa.

Verify before acting: Grep `_brace_errors` and `_ends_with_particle` in `pipeline/jp/lean.py`, and `KANA_EXTRA` in `pipeline/jp/common.py`.
