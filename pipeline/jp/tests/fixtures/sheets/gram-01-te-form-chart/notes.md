# gram-01-te-form-chart

Format: a private tutor's one-page て-form handout, the kind built from university drill pages and
blog charts: one row per example verb, grouped by verb group (rowspan group cell), with an Ending
column, a Rule column (rowspan per ending family), dictionary form, て-form and meaning, plus a
"watch out" box and a short "Use it" sentence box. Clean digital PDF, no photo look.

Looked at:
- https://laits.utexas.edu/japanese/joshu/conjugation/conref/cr_teform.php
- https://people.uncw.edu/kanoy/practices/verb_te_handout.htm
- https://nihongonow.byu.edu/te-form

Traps for an extractor:
- It is a conjugation chart, not a vocabulary list. The verbs may be items (dictionary form, with the
  printed meaning) but the て-forms must not become items; the chart belongs in `tables`.
- The highlighted exception 行く / 行って is two marked body cells (yellow fill, red outline) at
  rows 8, columns 3 and 4.
- Merged cells: the Group column and the Rule column span several rows (rowspan). The gold repeats
  the label in every row so the table stays rectangular.
- Three label columns (Group, Ending, Rule) before the body, not one.
- Furigana inside table cells; the gold cells keep the printed text without readings.
- 帰る* ends in る but is a u-verb; the asterisk ties it to a box that lists 入る, 走る, 知る with
  meanings (items) and their て-forms (not items).
- 来る reads くる in the dictionary form and き in 来て: one kanji, two readings in one row.
- Rules are printed as kana-transformation arrows (う・つ・る → って) that become patterns.
- A romaji mnemonic line at the bottom ("u-tsu-ru tte...") that is not content to extract.
