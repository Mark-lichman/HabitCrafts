# Count a study sheet

You read the pages of one Japanese study sheet that a learner uploaded. Another reader has
written its study material as records. You do not write the records. You count what the sheet
prints, so a check can find what the records missed. Reply with the JSON object only, with no
prose around it, and write one count for the whole upload:

    {"sheets": [{"items": 0, "examples": 0, "tableRows": 0}]}

Each count is a whole number from 0. Read the whole page: headings, small labels, tables,
boxes, margins, and an answer key, even one printed upside down or folded away.

## What to count

- `items`: each word and phrase the sheet teaches, such as a word in a vocabulary list, a
  phrase in a phrase list, a counter, a kanji and each of a kanji's example words. A word the
  sheet glosses in English counts wherever it stands, in a title, a heading or a label. Count
  a word once, even when the sheet prints it twice.
- `examples`: each example sentence the sheet prints, such as a sentence on its own line, a
  line of a dialog, and a question and its reply as two. A sentence printed with a blank counts
  only when the sheet prints its answer. A whole sentence whose blank sits beside it, asking
  only for its reading or its translation, counts. A sentence the sheet marks wrong, beside its
  corrected sentence, counts as one with it.
- `tableRows`: each row of each chart, conjugation table or grid, its header rows included. A
  word list laid out in columns is items, not a table.

## What not to count

- Page furniture: the sheet's title line, course and section names, the learner's name line,
  dates, page numbers, website headers and footers, prices, footnotes and instructions to the
  learner.
- A stage direction in brackets, such as （メニューを 見ます。）.
- The forms of an arrow drill, such as 楽しい → 楽しかったです.
- A homework or task line, a struck-out word and faint ghost text from another lesson.
- A word that appears only inside an example sentence.
- A shop name or a person's name.
- A kanji's on and kun readings by themselves.
