# jlpt-01-n5-kanji: JLPT N5 kanji study sheet (scanned)

## Real-world format
A JLPT-prep kanji sheet, one row per kanji: the big kanji with its stroke count (画), on'yomi in
katakana (音), kun'yomi in hiragana with okurigana in brackets (訓), an English meaning, 2 to 3
example words with furigana, and practice boxes. A "reading check" drill with an upside-down
answer key sits at the bottom. It imitates a photocopy that was scanned: grey cast, slight tilt.
- https://cotoacademy.com/kanji-practice-worksheet-free-download-jlpt-n5-kanji-unit-1-numbers-pdf/
- https://leanpub.com/jlpt-n5-kanji-japandesk
- https://nihongoichiban.com/tag/jlpt-n5

## Traps for an extractor
- On/kun readings (ニチ, ジツ, ひ, か, まな(ぶ)) are NOT words. Only the example words are word items.
- Kun readings print okurigana in brackets: た(べる), い(く)・おこな(う).
- The kanji 水 and 山 are also example words by themselves (水 みず, 山 やま): same surface, two records.
- Irregular readings an extractor must not "fix": 三日 みっか, 四月 しがつ, 学校 がっこう, 毎月 まいつき.
- The drill underlines the target word and prints no furigana on it; the reading is only in the answer key,
  which is printed upside down.
- Drill blanks are not items. The drill sentences are in gold as examples (with answer-key readings).
- The PDF has no text layer: the CSS grey filter makes Chrome rasterise the page, as a real scan would.
- Stroke counts (4画...) and the practice grid are not items.
