# gram-03-adjectives-blog

Format: a learner blog post printed from a browser (print header with date and page title, footer
with URL and page count). Mostly English prose with Japanese in-line, two callouts, a polite-form
conjugation table (Present / Negative / Past / Past negative) split by two full-width section rows
(い-adjectives, な-adjectives), and a "Try reading it" box with a six-sentence passage in vertical
text (writing-mode: vertical-rl), its translation and a vocabulary list beside it.

Looked at:
- https://wp.stolaf.edu/japanese/grammar-index/genki-i-ii-grammar-index/adjectives-genki-i-chapter-5/
- https://www.italki.com/en/blog/japanese-adjectives
- https://www.nihongomaster.com/blog/basic-japanese-adjectives

Traps for an extractor:
- English-heavy: most words on the page are English prose; the Japanese is in-line and short.
  Mistakes printed on purpose (静かくない, いくない) must not become items or examples.
- One table with two full-width section rows (colspan). The gold splits it into two tables; a
  single table with label-only rows would also be faithful.
- Marked cells: the いい row's three irregular forms are highlighted yellow (よくないです,
  よかったです, よくなかったです).
- The きれい row label is highlighted (pink, ⚠): a marked label cell, which the contract refuses.
- きれい and きらい end in い but are na-adjectives: the kind must not be guessed from the ending.
- na-adjectives printed with an optional (な): 静か(な), にぎやか(な), 大好き(な); the surface drops it.
- Vertical text in one box: read top to bottom, right to left, with furigana to the right, and
  sentences that wrap across columns. The translation is a separate numbered list beside it.
- 元気 is glossed "healthy, lively" in prose and "healthy" in the table.
- Blog chrome (print header, site name, read time, comment count, author sign-off, URL footer) is not
  content.
