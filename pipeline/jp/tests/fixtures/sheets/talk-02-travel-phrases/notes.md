# talk-02-travel-phrases

Format imitated: a free "survival phrases for tourists" printable PDF from a travel blog. A branded header, a
two-column table English | Japanese grouped by situation, a "swap the word" frame, a pronunciation tip box and a
"do not resell" footer. As on many of these sheets, the Japanese column mixes scripts: 8 rows are romaji only,
8 rows are kana only (no kanji, no furigana anywhere).

Looked at:
- https://www.theinvisibletourist.com/japanese-for-tourists/ (phrase list plus free PDF cheat sheet)
- https://www.tofugu.com/japanese/japanese-language-cheatsheet-travelers/ (traveler cheat sheet PDF)
- https://teamjapanese.com/japanese-phrases-for-travelers/ (printable travel phrase sheet)

## Traps
- Romaji only for half the rows: Konnichiwa, Arigatou gozaimasu, Wakarimasen, Toire wa doko desu ka?,
  Mou ichido onegaishimasu, Kaado wa tsukaemasu ka?, Eigo ga hanasemasu ka?, Tasukete!. The extractor must give
  kana it does not see. Gold has to choose script: こんにちは (wa written は), トイレ/カード in katakana, もう (ou).
  This is invention the contract forbids ("copies what the page prints") yet `kana` is required.
- The English is in the LEFT column, Japanese on the right (reverse of most course sheets).
- Section headers (Basics, Getting around …) are not items.
- "Tasukete!" ends in ！, which contract v2 allows in an item's kana, so gold keeps it: たすけて！.
- Every romaji-only line and swap word is marked `from: romaji` in gold (contract v2).
- The swap frame "___ wa doko desu ka?" is a pattern printed in romaji with an underline slot, not ○○.
  The four swap words (eki, hoteru, toire, konbini) are romaji only; ホテル, トイレ, コンビニ must become katakana.
- The pronunciation tip box (long vowels, silent u, は said wa, r as a tap) is teaching content; gold keeps its
  five tips in the sheet's `notes` (contract v2).
- No examples: none of the rows is a sentence with a reply; they are phrase items.
