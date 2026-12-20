# tutor-01-lesson-notes

## Real-world format
The notes an online 1:1 tutor (italki, Preply) sends after a lesson, usually typed in a Google Doc
or Sheet: a greeting, a new-words table (kanji, kana, romaji, English), a table of the student's
own mistakes beside the corrected sentence with a short reason, a grammar box, and homework.
Student reviews on italki describe this format again and again ("typed down all my mistakes with
corrections in a google sheet", "sample sentences, new vocabs, grammar structures in a google doc").

- https://www.italki.com/en/teacher/7511376/japanese (tutor keeps one Google Doc of notes per student)
- https://www.italki.com/en/blog/best-online-japanese-writing-tutoring-platforms-with-live-feedback
- https://italki.com/de/teacher/4214273 ("Provide notes from every lesson for revision")

All names (Sam, Haruka) and all sentences are invented.

## Traps for an extractor
- **Wrong sentences.** The "You said" column holds five ungrammatical sentences (映画館を 行きました,
  楽しいでした, 多いでした, 食べるました, 疲れるでした), struck through in red. None may become an
  example. Only the "Better" column is taught.
- **Correction 3 is not a fix of the same words.** 人が 多いでした becomes 混んでいました; an
  extractor that pairs wrong and right word by word gets the meaning wrong.
- **A romaji-only row.** `sugoku` has dashes in its Japanese and Kana cells. The gold writes it in
  kana (すごく); the page never prints the kana.
- **Romaji column.** Romaji is printed for every word; it must not land in `kana` or `surface`.
- **Inflected forms in English notes.** 疲れました and 混んでいました sit inside the meaning
  cell; the item is the dictionary form, the meaning should not keep the note.
- **Adjective drills are fragments.** 楽しい → 楽しかったです, 寒い → 寒かったです and
  いい → よかったです are pattern illustrations, not sentences. 寒い is never taught as a word.
- **The "not いかったです!" warning** is a wrong form printed in the grammar box.
- **Homework** and the greeting are English instructions with Japanese inside
  (〜かったです, 〜ませんか): not items, not examples.
- **Pattern key inside a phrase.** 〜ませんか ends its only example (見ませんか), so its blank
  always falls on the same ending; `warnings()` (D19) stays quiet only because the key is part of
  the phrase 見ませんか, not the whole phrase.
- **Emoji and chat tone** (✏️ 👏 📝) mixed into headings.

## Contract gaps found
These were found against contract v1. Contract v2 (plan 2026-12-16-sheet-upload-and-extraction,
D13) closed the first two, and gold now uses them:
- A **correction** (wrong sentence, right sentence, reason) is an example with `wrong` and `why`.
  Gold writes the five corrections that way.
- An item **printed only in romaji** (`sugoku`) carries `from: romaji`.
- Still open: no place for **homework / tasks**.
