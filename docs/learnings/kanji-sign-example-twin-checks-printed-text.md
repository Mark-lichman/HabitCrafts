---
name: kanji-sign-example-twin-checks-printed-text
description: Mari's L33.3 sign example was once printed in kanji and its twin exempted; plan A7 wrote it in hiragana, so no example is exempt now
metadata:
  type: project
  provenance: code-verified
  keywords: [mari.L33.3, kanji twin, ruby, twin_errors, plain_of, publish.py, 立入禁止]
---

Superseded by plan A7 (`docs/plans/2026-11-02-jp-mastery-queue.md`). Mari's L33.3 first example once
quoted the sign 「立入禁止」 verbatim in kanji, so no reading could equal its hiragana text, and a
hard-coded `mari.L33.3` exemption checked that twin against the printed text (`plain_of(ruby)`)
instead. A7 removed the exemption: a reviewed `corrections.json` entry writes the sign in hiragana
(「たちいりきんし」), and the draft matches it.

Now no example is exempt. `check_twin` in `pipeline/jp/publish.py` checks every twin through
`ruby_errors` in `pipeline/jp/ruby.py`, which needs the twin's reading (`kana_of`) to equal the
hiragana field, and `check_draft` fails a kanji first example with `example not kana`. A quote
printed in kanji is fixed by a reviewed correction, not by a per-point exemption.
`test_the_sign_example_is_hiragana_and_no_example_is_exempt` in `pipeline/jp/tests/test_ruby.py` pins it.
