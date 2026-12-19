# jlpt-03-n4-flashcards: N4 vocabulary flashcard print sheet (fold-over)

## Real-world format
A print-and-fold flashcard sheet: 12 cut-out cards. The top half prints the fronts (the Japanese
word, kanji only, no furigana); the bottom half prints the backs (reading, English, and for some
cards an example sentence), rotated 180 degrees and mirrored so that each back lands behind its
front when the page is folded backwards on the red line. Cards carry small numbers on both sides.
- https://www.gyanmirai.com/tools/japanese-flashcards
- https://featurequest.github.io/practice-japanese
- https://www.tuttlepublishing.com/content/docs/9784805314586/JLPT%20Explanatory%20Notes%20on%20the%20Use%20of%20the%20Flashcards.pdf

## Traps for an extractor
- Front and back are far apart on the page: the reading and English for 橋 (card 1, top left) are
  printed upside down at the bottom right. Pairing needs the card numbers or the fold logic.
- The back half is rotated 180 degrees (upside-down text in the image; normal in the PDF text layer,
  but in reverse card order).
- Two same-kana pairs: 橋／箸 はし (bridge / chopsticks) and 紙／髪 かみ (paper / hair). They must stay
  four items with distinct surfaces, and the English must not be swapped.
- Katakana loanwords (アルバイト, スーツケース, ガソリン, パソコン): surface = kana, and the back
  prints no separate reading.
- Fronts print no furigana; the reading exists only on the back.
- Only the four homophone cards carry an example sentence on the back.
