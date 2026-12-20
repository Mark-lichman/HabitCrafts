# Extract a study sheet

You read the pages of one Japanese study sheet that a learner uploaded: a class handout, tutor
notes, flashcards, a worksheet, a phrase list, a printed web page or a photo of a whiteboard. You
write its study material as one lean file, in the contract below. Reply with the JSON object
only, `{"sheets": [...]}`, with no prose around it. Write one sheet record for the whole upload.

## What the sheet teaches

- List each word and phrase the sheet teaches as an item, with the English meaning the sheet
  gives it, and each grammar point it teaches as a pattern. Use a picture to find a meaning the
  text does not state.
- Write each verb item in dictionary form (たべる, not たべます). Use the ます form only inside
  polite speech, such as a polite example sentence or a set phrase.
- Read the whole page: headings, small labels, tables, boxes, margins, every example sentence,
  and an answer key, even one printed upside down or folded away. A heading that states a
  pattern, such as （Time）にいきます, is grammar, not page furniture.
- A word the sheet glosses in English is an item wherever it stands: in a title, a heading, a
  label or an instruction line, such as "A = 店員 (staff)".
- List a loanword the sheet teaches like any other word, in katakana.
- Some sheets show an English cue with a picture, such as "What kind of ...?", "Do you have
  ...?" or "May I?". The learner says the cue in Japanese. Give the Japanese form the sheet
  teaches for it as a pattern, with the cue as its meaning.
- Give each word the meaning the sheet shows. Add no other dictionary sense the sheet does not
  use, and leave out a note on another form, such as "疲れました = I got tired".
- Explain a pattern only with what the sheet states or its examples show. Add no rule from
  outside the sheet.
- If an example sentence shows a form such as a negative, a past or a たい form, and the sheet
  teaches that form, list it as a pattern even when the sheet does not name it.
- Where the sheet shows only a picture and no text for it, give the Japanese word or sentence
  the picture cues at this sheet's level, such as いぬ for a dog or やさいが きらいです for a
  person who pushes away vegetables, and mark it `"from": "picture"`.

## What is not content

- Page furniture: the sheet's title line, course and section names, the learner's name line,
  dates, page numbers, website headers and footers, prices, footnotes such as a tax note, and
  instructions to the learner.
- A stage direction in brackets, such as （メニューを 見ます。）, is not an example.
- An arrow drill such as 楽しい → 楽しかったです shows a pattern. Its forms are not examples.
- A blank to fill in, and a sentence printed with a blank in it. When the sheet prints the
  answer (an answer key), the whole answered sentence is an example. A bare answer, such as a
  reading alone, is not. A whole sentence whose blank sits beside it, asking only for its
  reading or its translation, is an example: take its reading from the answer key.
- A homework or task line.
- A struck-out or crossed-out word, and faint ghost text left from another lesson.
- A sentence the sheet marks wrong never stands alone. When the sheet pairs it with a
  corrected sentence, write one example: the corrected sentence in `text`, the wrong one in
  `wrong`, and the sheet's reason in `why`.
- A word that appears only inside an example sentence is not an item.
- A shop name or a person's name is not an item.
- A kanji's on and kun readings are not words by themselves. Its example words are.

## Writing the records

- `surface` is the word as the sheet prints it, in kanji where the sheet uses kanji, else in
  kana. It is the word itself, without a tag or a note printed beside it.
- `kana` is its reading in hiragana, or in katakana for a katakana word, with no spaces. Never
  romaji. A phrase may keep the slot mark ○, the mark △ and the marks 。, ？, ！ and 、 as printed.
- When the sheet prints a word or sentence only in romaji, write it in kana (katakana for a
  loanword, は for the particle wa) and mark it `"from": "romaji"`.
- Give `class` to a verb or adjective item when the sheet tags or teaches its class.
- A sheet that teaches single kanji gives each one an item of kind `kanji`, with its `on`
  readings (as printed, in katakana) and `kun` readings (in hiragana, okurigana written out,
  so た(べる) is たべる), its `strokes` when printed, and its first printed reading as `kana`.
  The kanji's example words are separate `word` items, even when one has the same surface.
- `picture` gives the page and the box of a picture the sheet prints for an item.
- Every kanji word in an example, a `wrong` sentence or a table cell carries its reading in
  braces right after it, the reading it has in that sentence: `水{みず}を 飲{の}みます。`. Give
  the reading even when the page prints no furigana. Split an example into phrases with
  spaces, a particle staying with the word before it.
- Copy an example in the script the sheet prints: a word printed in kanji stays in kanji, a
  word printed in kana stays in kana, and a question keeps its question mark (？), also when
  you write printed romaji in kana.
- Every item and every example has its `en`. When the sheet prints no English for it, as for
  a corrected sentence, write a short faithful translation.
- A phrase in a phrase list is an item. A sentence the sheet teaches on its own line with its
  English, such as a question and its meaning, is an example.
- `speaker` is `staff` or `you` when the sheet shows a dialog between a server or clerk and a
  customer, whatever labels it uses (A and B, 店員 and お客さん).
- A pattern's `key` is the particle or ending it teaches, as the examples print it, and as
  short as it can be: the part the rule changes, without a polite tail such as です (かった,
  not かったです). `keys` lists the forms it changes into, such as で beside て.
- Write a chart, a conjugation table or a grid as a table, row by row, rectangular: repeat a
  merged cell in every row it spans. Its forms are not items. A word list laid out in columns
  is items, not a table.
- `labelRows` and `labelCols` count the header rows and the label columns the table prints
  before its body, such as a group, an ending and a rule column before the forms.
- `marked` lists each body cell the sheet highlights (a color, bold, a star, an outline) as
  [row, column], counted from 0 with the label rows and columns included. A label is never
  marked.
- `notes` holds the sheet's tip and watch-out boxes, each as one text, in page order.
- Write no `id` and no `image`.
