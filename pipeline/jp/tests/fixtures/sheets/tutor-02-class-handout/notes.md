# tutor-02-class-handout

## Real-world format
A first-year university class handout built around a Genki-style chapter: a header with course,
section and a Name line; a two-column vocabulary list with 漢字 / かな / English columns, verbs
in dictionary form tagged (ru) / (u), and an empty kanji cell for words usually written in kana;
one boxed grammar point with a te-form conjugation chart and numbered examples; a practice section
with blanks and a cue verb in parentheses; a separate dashed answer-key box at the bottom.
The content (lesson number, title, words, sentences) is original.

- https://uwm.edu/language-resource-center/?p=1702 (Genki chapter vocab: kanji / kana / English)
- https://laits.utexas.edu/japanese/joshu/vocabulary/vocablist/vocab.lessons_text.htm (column layout per lesson)
- https://people.uncw.edu/kanoy/102/Chapter_1_Kanji.htm (university chapter handout with practice tables)

## Traps for an extractor
- **Practice A blanks.** ドアを ____ ください。（閉める） and five more are exercises, not examples.
  Their answers in the key (閉めて, つけて, 書いて ...) are bare te-forms: not items, not examples.
- **Answer key B is full sentences** (急いでください。 電気を 消してください。). These are examples:
  the key is the only place the page prints them.
- **Words outside the vocab list.** 言う (exercise cue), 話す (example 3), 読む and 行く (chart),
  ちょっと and いす: none is in the vocabulary table, none is an item.
- **Empty kanji cells.** ドア, ゆっくり, すみません and つける have a blank 漢字 cell; surface is the
  kana. ドア is katakana in the kana column.
- **Kanji with mixed kana.** もう一度 / もういちど.
- **(ru) / (u) tags** in the English cell: verb class, not part of the meaning.
- **A conjugation chart**, not a word list. Its first column repeats u-verbs six times; one cell
  (行く → って) is shaded as the exception and is the only `marked` cell.
- **Furigana only in the grammar box**; the vocab and exercise lines print no ruby.
- **Header noise**: JPN 101, Section 3, 第6課, Name line.

## Contract gaps found
These were found against contract v1. Contract v2 (plan 2026-12-16-sheet-upload-and-extraction,
D13) closed the first two, and gold now uses them:
- **Verb class** (ru / u / irregular) is an item's `class`. Gold gives every verb its class.
- A pattern lists its alternatives in `keys`: gold's てください pattern has `keys: ["でください"]`,
  so 急いでください holds it. `warnings()` (D19) stays quiet only because the key sits inside a
  phrase (開けてください), not on a phrase boundary.
- The te-form chart's first two columns (Verb type, Dictionary form ends in) are labels:
  `labelCols: 2`.
- Still open: no record for an **exercise with its answer** (cue verb, blank, answer). The key's
  te-forms are lost.
