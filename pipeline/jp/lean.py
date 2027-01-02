"""The lean contract: the records the extraction model writes for a sheet, and what code
builds from them (plan 2026-12-16-lessons-and-learning-tree, Task 3, D16, PIN-16; contract v2,
plan 2026-12-16-sheet-upload-and-extraction, Task 15, D13, PIN-13; parts, unread pages and page
sources, plan 2027-01-01-sheet-upload-flow, Task 1.1).

This docstring is the one place the contract's fields and their values are written down. The
OPM's Raw Items bullet and drawn box (docs/opm-sheet-extraction.md) point here and name none
of them.

The model copies what the page prints and invents nothing, except a picture-only cue, which
the model writes and marks `from: picture` for review (D17). It writes no tiles, no choices and
no flag per table cell (docs/opm-sheet-extraction.md, "Extraction test, 2026-12-16"). A lean
file, `jp_lessons_lean.json`, holds one record per sheet. A field marked ? is optional, and
every v2 field is optional, so a v1 record stays valid:

    {"sheets": [{"id": "L02", "title": "...", "notes"?: [str],
                 "parts"?:   [{"id", "page", "box", "name", "pair"?: [pairKey, pairKey]}],
                 "items":    [{"kind", "surface", "kana", "en", "id"?, "image"?,
                               "from"?, "class"?, "on"?, "kun"?, "strokes"?,
                               "variants"?, "parent"?, "picture"?, "part"?, "pairKey"?}],
                 "examples": [{"text", "en", "speaker"?, "from"?, "wrong"?, "why"?,
                               "part"?, "pairKey"?}],
                 "patterns": [{"pattern", "explain", "key", "keys"?, "part"?, "pairKey"?}],
                 "tables":   [{"title"?, "cells": [[str]], "labelRows"?, "labelCols"?,
                               "marked": [[row, col] or [row, col, reason]],
                               "part"?, "pairKey"?}]}],
     "unread"?: [{"page", "reason", "source"?}],
     "pages"?:  [{"page", "file", "place"}]}

- A sheet's `notes` are its tip boxes, each one text, in page order.
- An item is a word or phrase: its kind, its surface as printed, its reading in kana and its
  English. `id` and `image` join it to the course's word file and its picture, when it has one.
  Its kana may also print the slot mark ○, the mark △ and the marks 。, ？, ！ and 、, so a
  Phrase frame such as ○○をください keeps its form. A `phrase` item reads a closing は or へ
  as wa or e, as a tile does; any other item reads as written.
  - `from` says where its Japanese came from: `page` (the default: the page prints it),
    `romaji` (the page prints only romaji) or `picture` (the page shows only a picture).
  - `class` is a verb or adjective class: `u-verb`, `ru-verb`, `irregular`, `i-adj` or
    `na-adj`.
  - A `kanji` item lists its readings in `on` and `kun`, each a list of kana, and its `kana`
    holds one of them (katakana and hiragana compare as one). A kanji with no `on` and no
    `kun` skips that check and stays valid. `strokes` is its stroke count, a whole number of
    1 or more.
  - `variants` lists the sound changes of a counter or word in kana, such as ぽん and ぼん.
  - `parent` is the surface of the kanji or counter the item belongs to.
  - `picture` is where the sheet prints the item's picture: {"page": n, "box": [left, top,
    right, bottom]}, the page numbered from 1 and the box as fractions of the page, 0 to 1,
    with left before right and top before bottom.
- An example is one string. Its phrases are split by spaces, and each kanji word is followed
  by its reading in braces, as ruby.py writes it: `水{みず}を 飲{の}みます。`. The speaker is
  `staff` or `you` when the page shows a question and its reply. `from` reads as an item's.
  A correction is an example whose `text` is the corrected sentence and whose `wrong` is the
  sentence the page marks wrong, written the same way. `wrong` must print a different sentence
  from `text`. `why` is the page's reason.
- A pattern carries its key: the particle or ending it teaches. `keys` lists the alternatives
  beside `key`, such as で beside て.
- A sheet's `parts` are the blocks each page prints, such as a word list, a dialog or a table: 3
  to 8 parts on a page, or fewer when the page prints fewer blocks. A part has an `id` that
  starts with its page number and a hyphen, such as `1-a`, its `page`, numbered from 1, one
  `box` around the whole block, written as a picture's box is, and a short `name`. No two parts
  share an `id`.
  - Each item, example, pattern and table names in `part` the `id` of the part that prints it.
    Its page is the page of that part. Notes name no part.
  - When two entries of one part stand side by side, so that their English may be swapped, each
    of the two has a `pairKey`, and the part's `pair` lists those two keys. A `pairKey` starts
    with the page number and a hyphen, such as `1-big`. No two entries share one, and it never
    changes once it is written.
- A page you cannot read goes in `unread` with its page number and its reason: `blurry`,
  `too-small` (the text is too small to read) or `unclear` (any other cause). Write nothing else
  for that page: no part, no entry, no note and no guess. If you can read no page, `sheets` is an
  empty list. Give only `blurry`, `too-small` or `unclear`, and no `source`. The server adds the
  reasons `damaged` and `too-large`, and the `source`: `photo`, `picture` or `pdf`.
- `pages` names, for each page, the `file` that holds it and its `place` in that file, from 1.
  Only the server and the app write it, so never write it.
- A table carries its cells, row by row. The first `labelRows` rows and the first `labelCols`
  columns are the labels the page prints, each 1 when not given. Each is a whole number from 1
  that leaves a body: at least one row below the label rows and one column after the label
  columns. A cell may hold a reading in braces after its kanji, as an example does. `marked`
  lists the body cells the page marks, as [row, column], or [row, column, reason] when the
  page says why. A reason is non-empty text.

Code builds, from these records: tiles from an example's spaces, hiragana from its braces
(ruby.kana_of), romaji, word choices from the same sheet, a staff line's meaning choices,
a table try per marked cell that has another choice in its column, a `kanji` item's reading
choices, and a correction's pick between the right and the wrong sentence.
An unknown kind or field passes through untouched, so a later contract stays opaque here.
The build is pure: the same records always give the same tries.

No try gives its answer away (plan 2026-12-16-lessons-and-learning-tree, Task 25, D18 to
D20). lib/quiet_room/lessons/lesson_builder.dart keeps the same rules:
- Two items of a sheet with the same kana and the same surface are one item: the first in
  sheet order, its meanings joined with "; " (D18). With two surfaces they stay two, and a
  word's choices never hold another word of its kana.
- warnings() names a pattern whose key or one of its keys is the fixed tail of every example
  that holds it: the blank would test a fixed phrase, not the part the rule changes (D19). A
  warning never refuses the records.
- A staff line's wrong meanings come from sentences that share a word with it first, then
  the rest of the sheet, each group in sheet order (D20).
- A table try takes its wrong choices from the marked cell's own column only, so a cell of
  another column (an English meaning, a rule) never stands beside the answer (plan
  2026-12-16-sheet-upload-and-extraction, TRIAL-2, D13). Its prompt joins every label cell of
  its row and its column.
- A `kanji` item is never merged with an item of another kind: the kanji 水 and the word 水
  stay two.

A sheet's extraction may miss content it prints (plan 2026-12-19-navigation-and-journeys,
Task 20). With the counts a second, count-only model call reads, warnings() names each count
gap: a sheet that prints more items, examples or table rows than its record holds.
"""

from __future__ import annotations

import copy
import json
import re
from pathlib import Path

from common import is_kana
from ruby import BRACE, HAS_KANJI, kana_of, plain_of, ruby_errors
from vocab_clean import romaji

LEAN_FILE = "jp_lessons_lean.json"
SPEAKERS = ("staff", "you")
# Choices for a word: its own meaning and up to three others from the same sheet.
CHOICES = 4

# Punctuation in romaji, half width.
_PUNCT = {"。": ".", "、": ",", "？": "?", "！": "!", "．": ".", "，": ","}
_PUNCT_TABLE = str.maketrans(_PUNCT)
# A tile's closing particle, read as spoken.
_PARTICLE_END = {"は": "wa", "へ": "e"}
# Marks an item's kana may print beside its kana (ruling (a), 2026-12-17): the slot mark of a
# Phrase frame such as ○○をください, and the sentence marks 。 and ？. Contract v2 (D13) adds
# the mark △ and the marks ！ and 、.
_ITEM_MARKS = "○△。？！、"
# The item kind whose closing は or へ is the particle, as a tile's is (ruling (b), 2026-12-17).
PHRASE = "phrase"
# The item kind that lists its readings in `on` and `kun` (D13).
KANJI = "kanji"
# Where an item's or example's Japanese came from (D13). `page` is the default.
FROM_VALUES = ("page", "romaji", "picture")
# A verb or adjective class (D13).
CLASSES = ("u-verb", "ru-verb", "irregular", "i-adj", "na-adj")
# The label rows and columns of a table when the record gives none (D13).
LABEL_DEFAULT = 1
# The most parts one page holds (plan 2027-01-01-sheet-upload-flow, D5).
MAX_PAGE_PARTS = 8
# Why a page was not read, and how the learner added it (same plan, D39). The model gives only
# the first three reasons. The server gives the rest, and every source.
UNREAD_REASONS = ("blurry", "too-small", "unclear", "damaged", "too-large")
PAGE_SOURCES = ("photo", "picture", "pdf")
# The record lists whose records are a sheet's entries, each with its name in an error.
_ENTRIES = (("items", "item"), ("examples", "example"), ("patterns", "pattern"),
            ("tables", "table"))
# What joins the meanings of two merged items (D18).
MEANING_JOIN = "; "
# The marks a sentence may end with, set aside when its tail is read (as the app's builder).
_END_MARKS = "。、？！"
# A kanji run of a sentence: one word that two sentences can share (D20). The same class as
# the app's builder.
_KANJI_RUN = re.compile(r"[々㐀-䶿一-鿿]+")

__all__ = ["CHOICES", "CLASSES", "COUNT_GAP", "FROM_VALUES", "HAS_KANJI", "KANJI",
           "LABEL_DEFAULT", "LEAN_FILE", "LeanRefused", "MAX_PAGE_PARTS", "MEANING_JOIN",
           "PAGE_SOURCES", "SPEAKERS", "UNREAD_REASONS", "build", "count_gaps", "errors",
           "hiragana", "load", "romaji_of", "warnings"]


class LeanRefused(Exception):
    """The lean records cannot be built as they stand."""


def load(path: Path) -> dict:
    """The lean file at [path], parsed. Refuses a file that is not a JSON object."""
    try:
        value = json.loads(Path(path).read_text(encoding="utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as e:
        raise LeanRefused(f"{path} is not JSON ({e})") from e
    if not isinstance(value, dict):
        raise LeanRefused(f"{path} is not a JSON object")
    return value


# ───────────── checks ─────────────

def _text(value) -> bool:
    return isinstance(value, str) and bool(value.strip())


def _need(record: dict, fields: tuple[str, ...], where: str) -> list[str]:
    return [f"{where}: no '{f}'" for f in fields if not _text(record.get(f))]


def _list(record: dict, field: str, where: str, errs: list[str]) -> list:
    value = record.get(field, [])
    if not isinstance(value, list):
        errs.append(f"{where}: '{field}' is not a list")
        return []
    if not all(isinstance(r, dict) for r in value):
        errs.append(f"{where}: '{field}' holds a record that is not an object")
        return []
    return value


def _int(value) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _number(value) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def hiragana(text: str) -> str:
    """[text] with its katakana folded to hiragana, so ニチ and にち compare as one."""
    return "".join(chr(ord(ch) - 0x60) if "ァ" <= ch <= "ヶ" else ch for ch in text)


def _text_list(record: dict, field: str, where: str, kana: bool = False) -> list[str]:
    """Why [record]'s optional [field] is not a list of text (of kana, with [kana])."""
    if field not in record:
        return []
    value = record[field]
    if not isinstance(value, list) or not all(_text(v) for v in value):
        return [f"{where}: '{field}' is not a list of text"]
    if kana:
        return [f"{where}: '{field}' reading {v!r} is not kana" for v in value
                if not is_kana(v)]
    return []


def _one_of(record: dict, field: str, values: tuple[str, ...], where: str) -> list[str]:
    if field in record and record[field] not in values:
        return [f"{where}: '{field}' is {record[field]!r}, not one of {', '.join(values)}"]
    return []


def _page_number(value) -> bool:
    return _int(value) and value >= 1


def _page_errors(record: dict, where: str) -> list[str]:
    """Why [record]'s `page` is not a page number. [where] ends before the field's name."""
    page = record.get("page")
    return [] if _page_number(page) else [f"{where} 'page' is {page!r}, not a page number from 1"]


def _place_errors(record: dict, where: str) -> list[str]:
    """Why [record] holds no {"page": n, "box": [left, top, right, bottom]}. [where] ends
    before the field's name."""
    errs = _page_errors(record, where)
    box = record.get("box")
    if (not isinstance(box, list) or len(box) != 4
            or not all(_number(v) and 0 <= v <= 1 for v in box)):
        errs.append(f"{where} 'box' is not four fractions of the page")
    elif not (box[0] < box[2] and box[1] < box[3]):
        errs.append(f"{where} 'box' {box} is not left, top, right, bottom")
    return errs


def _picture_errors(picture, where: str) -> list[str]:
    """Why an item's `picture` is not {"page": n, "box": [left, top, right, bottom]}."""
    if not isinstance(picture, dict):
        return [f"{where}: 'picture' is not an object"]
    return _place_errors(picture, f"{where}: picture")


def _part_errors(part: dict, where: str) -> list[str]:
    """Why [part] is not one named box of a page. _pair_errors() looks its pair up."""
    errs = _need(part, ("id", "name"), where) + _place_errors(part, f"{where}:")
    if "pair" in part and not _pair_keys(part):
        errs.append(f"{where}: 'pair' is not two different keys")
    return errs


def _pair_keys(part: dict) -> list[str]:
    """The two keys of [part]'s pair, or none when it has no valid pair."""
    pair = part.get("pair")
    valid = (isinstance(pair, list) and len(pair) == 2 and all(_text(k) for k in pair)
             and pair[0] != pair[1])
    return pair if valid else []


def _link_errors(entry: dict, where: str, parts: dict, unread: set, keys: set) -> list[str]:
    """Why [entry]'s `part` or `pairKey` does not hold. [parts] maps each part id of the
    entry's record to its page (None when the page is not valid), [unread] holds the unread
    pages, and [keys] the pair keys of the file so far, which this adds to."""
    errs = []
    part = entry.get("part")
    page = None
    if "part" in entry:
        if not _text(part):
            errs.append(f"{where}: 'part' is not text")
        elif part not in parts:
            errs.append(f"{where}: names part {part!r}, which its record does not hold")
        else:
            page = parts[part]
            if page in unread:
                errs.append(f"{where}: is on page {page}, which 'unread' lists")
    if "pairKey" in entry:
        key = entry["pairKey"]
        if not _text(key):
            return errs + [f"{where}: 'pairKey' is not text"]
        if "part" not in entry:
            errs.append(f"{where}: has a 'pairKey' with no 'part'")
        elif page is not None and not key.startswith(f"{page}-"):
            errs.append(f"{where}: 'pairKey' {key!r} does not start with '{page}-', its page")
        if key in keys:
            errs.append(f"{where}: pairKey {key!r} twice")
        keys.add(key)
    return errs


def _pair_errors(sheet: dict, parts: list, where: str) -> list[str]:
    """Why a pair of [sheet]'s [parts] does not name two entries of its own part."""
    held = set()
    for field, _ in _ENTRIES:
        entries = sheet.get(field, [])
        for entry in entries if isinstance(entries, list) else []:
            if isinstance(entry, dict) and _text(entry.get("part")) and \
                    _text(entry.get("pairKey")):
                held.add((entry["part"], entry["pairKey"]))
    return [f"{where} part {k}: pair key {key!r} names no entry of the part"
            for k, part in enumerate(parts) if _text(part.get("id"))
            for key in _pair_keys(part) if (part["id"], key) not in held]


def _unread_errors(page: dict, where: str) -> list[str]:
    errs = _page_errors(page, f"{where}:")
    reason = page.get("reason")
    if reason not in UNREAD_REASONS:
        errs.append(f"{where}: 'reason' is {reason!r}, not one of {', '.join(UNREAD_REASONS)}")
    return errs + _one_of(page, "source", PAGE_SOURCES, where)


def _page_source_errors(source: dict, where: str) -> list[str]:
    errs = _page_errors(source, f"{where}:") + _need(source, ("file",), where)
    place = source.get("place")
    if not _page_number(place):
        errs.append(f"{where}: 'place' is {place!r}, not a place from 1")
    return errs


def _page_list(doc: dict, field: str, name: str, check, errs: list[str]) -> set[int]:
    """The page numbers of the file's list [field], with what [check] finds wrong in each of
    its records added to [errs]. A page is listed once."""
    pages: set[int] = set()
    for k, record in enumerate(_list(doc, field, "the lean file", errs)):
        where = f"{name} {k}"
        errs += check(record, where)
        page = record.get("page")
        if not _page_number(page):
            continue
        if page in pages:
            errs.append(f"{where}: page {page} is listed twice")
        pages.add(page)
    return pages


def _item_errors(item: dict, where: str) -> list[str]:
    errs = _need(item, ("kind", "surface", "kana", "en"), where)
    kana = item.get("kana")
    # The marks pass beside kana, never alone: the rest must still be kana.
    if _text(kana) and not is_kana(kana.translate({ord(m): None for m in _ITEM_MARKS})):
        errs.append(f"{where}: 'kana' is not kana: {kana!r}")
    for f in ("id", "image", "parent"):
        if f in item and not _text(item[f]):
            errs.append(f"{where}: '{f}' is not text")
    errs += _one_of(item, "from", FROM_VALUES, where)
    errs += _one_of(item, "class", CLASSES, where)
    for f in ("on", "kun", "variants"):
        errs += _text_list(item, f, where, kana=True)
    if "strokes" in item and (not _int(item["strokes"]) or item["strokes"] < 1):
        errs.append(f"{where}: 'strokes' is {item['strokes']!r}, not a count from 1")
    if "picture" in item:
        errs += _picture_errors(item["picture"], where)
    # A kanji's kana is one of its readings, so its romaji and its reading pick read one
    # reading, never the whole list (TRIAL-2).
    readings = [r for f in ("on", "kun") if isinstance(item.get(f), list)
                for r in item[f] if _text(r)]
    if item.get("kind") == KANJI and readings and _text(kana) and \
            hiragana(kana) not in {hiragana(r) for r in readings}:
        errs.append(f"{where}: kanji 'kana' {kana!r} is not one of its 'on' or 'kun' readings")
    return errs


def _brace_errors(text: str, where: str) -> list[str]:
    """Why a reading in braces in [text] is not one: it must follow a kanji, and be kana."""
    errs = []
    for m in BRACE.finditer(text):
        before = text[:m.start()]
        reading = m.group()[1:-1]
        if not before or not HAS_KANJI.fullmatch(before[-1]):
            errs.append(f"{where}: bracket {m.group()} does not follow a kanji")
        elif not reading:
            errs.append(f"{where}: bracket after {before[-1]!r} has no reading")
        elif HAS_KANJI.search(reading):
            errs.append(f"{where}: reading {m.group()} holds a kanji")
        elif not is_kana(reading):
            errs.append(f"{where}: reading {m.group()} is not kana")
    return errs


def _sentence_errors(text: str, where: str) -> list[str]:
    """Why the example sentence [text] is not phrases with every kanji word read in braces."""
    errs = [f"{where}: {e}" for e in ruby_errors(text, kana_of(text))]
    # ruby_errors names an empty reading and a reading with a kanji; this names the rest.
    for m in BRACE.finditer(text):
        reading = m.group()[1:-1]
        if reading and not HAS_KANJI.search(reading) and not is_kana(reading):
            errs.append(f"{where}: reading {m.group()} is not kana")
    return errs


def _example_errors(example: dict, where: str) -> list[str]:
    errs = _need(example, ("text", "en"), where)
    text = example.get("text")
    if _text(text):
        errs += _sentence_errors(text, where)
    speaker = example.get("speaker")
    if speaker is not None and speaker not in SPEAKERS:
        errs.append(f"{where}: 'speaker' is {speaker!r}, not one of {', '.join(SPEAKERS)}")
    errs += _one_of(example, "from", FROM_VALUES, where)
    if "wrong" in example:
        wrong = example["wrong"]
        if not _text(wrong):
            errs.append(f"{where}: 'wrong' is not text")
        else:
            errs += _sentence_errors(wrong, f"{where} wrong")
            # The pick between the two sentences needs two sentences.
            if _text(text) and _squash(plain_of(wrong)) == _squash(plain_of(text)):
                errs.append(f"{where}: 'wrong' prints the same sentence as 'text'")
    if "why" in example and not _text(example["why"]):
        errs.append(f"{where}: 'why' is not text")
    return errs


def _labels(table: dict, field: str, limit: int, where: str, errs: list[str]) -> int:
    """The table's [field] count, or LABEL_DEFAULT. A count outside 1 to [limit] - 1 (it
    would leave no body) is named in [errs]."""
    if field not in table:
        return LABEL_DEFAULT
    n = table[field]
    if not _int(n) or not 1 <= n < limit:
        errs.append(f"{where}: '{field}' is {n!r}, not a count from 1 that leaves a body")
        return LABEL_DEFAULT
    return n


def _table_errors(table: dict, where: str) -> list[str]:
    cells = table.get("cells")
    if (not isinstance(cells, list) or len(cells) < 2
            or not all(isinstance(r, list) and all(isinstance(c, str) for c in r)
                       for r in cells)):
        return [f"{where}: 'cells' is not two or more rows of text"]
    width = len(cells[0])
    if width < 2:
        return [f"{where}: the first row has {width} cells, a table needs two or more"]
    errs = [f"{where}: row {r} has {len(row)} cells, the first row has {width}"
            for r, row in enumerate(cells) if len(row) != width]
    if errs:
        return errs
    rows = _labels(table, "labelRows", len(cells), where, errs)
    cols = _labels(table, "labelCols", width, where, errs)
    for r, row in enumerate(cells):
        for c, cell in enumerate(row):
            errs += _brace_errors(cell, f"{where} cell [{r}, {c}]")
    marked = table.get("marked")
    if not isinstance(marked, list):
        return errs + [f"{where}: 'marked' is not a list"]
    seen = set()
    for m in marked:
        if (not isinstance(m, list) or len(m) not in (2, 3)
                or not all(_int(v) for v in m[:2])):
            errs.append(f"{where}: mark {m!r} is not a row and column pair")
            continue
        if len(m) == 3 and not _text(m[2]):
            errs.append(f"{where}: mark {m!r} has a reason that is not text")
            continue
        r, c = m[:2]
        if not (0 <= r < len(cells) and 0 <= c < width):
            errs.append(f"{where}: mark {m} is outside the table")
        elif r < rows or c < cols:
            errs.append(f"{where}: mark {m} is on a label, not a body cell")
        elif not cells[r][c].strip():
            errs.append(f"{where}: mark {m} is on an empty cell")
        elif (r, c) in seen:
            errs.append(f"{where}: mark {m} is listed twice")
        seen.add((r, c))
    return errs


def _pattern_errors(pattern: dict, where: str) -> list[str]:
    return (_need(pattern, ("pattern", "explain", "key"), where)
            + _text_list(pattern, "keys", where))


_ENTRY_ERRORS = {"items": _item_errors, "examples": _example_errors,
                 "patterns": _pattern_errors, "tables": _table_errors}


def errors(doc: dict) -> list[str]:
    """Why [doc] is not a valid lean file (empty: valid). A file with no item, example,
    pattern or table is valid only when it lists an unread page."""
    if not isinstance(doc, dict):
        return ["the lean file is not a JSON object"]
    sheets = doc.get("sheets")
    if not isinstance(sheets, list) or not all(isinstance(s, dict) for s in sheets):
        return ["'sheets' is not a list of sheet records"]
    errs: list[str] = []
    unread = _page_list(doc, "unread", "unread page", _unread_errors, errs)
    _page_list(doc, "pages", "page source", _page_source_errors, errs)
    ids: set[str] = set()
    part_ids: set[str] = set()
    pair_keys: set[str] = set()
    page_parts: dict[int, int] = {}
    held = 0
    for n, sheet in enumerate(sheets):
        sid = sheet.get("id")
        where = f"sheet {sid or n}"
        if not _text(sid):
            errs.append(f"sheet {n}: no 'id'")
        elif sid in ids:
            errs.append(f"sheet id {sid!r} twice")
        else:
            ids.add(sid)
        errs += _text_list(sheet, "notes", where)
        parts = _list(sheet, "parts", where, errs)
        pages: dict[str, int | None] = {}
        for k, part in enumerate(parts):
            errs += _part_errors(part, f"{where} part {k}")
            pid, page = part.get("id"), part.get("page")
            page = page if _page_number(page) else None
            if page is not None:
                page_parts[page] = page_parts.get(page, 0) + 1
            if not _text(pid):
                continue
            if pid in part_ids:
                errs.append(f"{where} part {k}: part id {pid!r} twice")
            part_ids.add(pid)
            pages.setdefault(pid, page)
        for field, name in _ENTRIES:
            for k, entry in enumerate(_list(sheet, field, where, errs)):
                held += 1
                errs += _ENTRY_ERRORS[field](entry, f"{where} {name} {k}")
                errs += _link_errors(entry, f"{where} {name} {k}", pages, unread, pair_keys)
        errs += _pair_errors(sheet, parts, where)
    errs += [f"page {page} has {n} parts, more than {MAX_PAGE_PARTS}"
             for page, n in page_parts.items() if n > MAX_PAGE_PARTS]
    if not errs and not held and not unread:
        errs.append("the lean file holds no records and lists no unread page")
    return errs


def _fixed_tail(sentence: str, key: str) -> bool:
    """True if [key] is the whole last phrase or phrases of [sentence] (end marks aside): it
    ends the sentence and starts where a phrase starts."""
    body = sentence.rstrip(_END_MARKS)
    if not key or not body.endswith(key):
        return False
    before = body[:-len(key)]
    return not before or before[-1].isspace()


# What a count check compares, in order: the count's field, its name in a warning, and how
# many of it a sheet record holds (plan 2026-12-19-navigation-and-journeys, Task 20).
_COUNTED = (
    ("items", "items", lambda sheet: len(sheet.get("items", []))),
    ("examples", "examples", lambda sheet: len(sheet.get("examples", []))),
    ("tableRows", "table rows", lambda sheet: sum(len(t["cells"]) for t in sheet.get("tables", []))),
)
# The start of every count check warning, which the app reads.
COUNT_GAP = "count gap:"


def count_gaps(doc: dict, counts) -> list[str]:
    """Where a sheet prints more than its record in the valid lean records [doc] holds.

    [counts] holds, per sheet record and in sheet order, what a second, count-only model call
    read on the pages: {"items": n, "examples": n, "tableRows": n}. Table rows are every row
    of every table, label rows included. Each count above what the record holds is named,
    with both numbers. A count that is not a whole number from 0 is skipped, as is a sheet
    with no count. A record that holds more than the count gives no gap."""
    if not isinstance(counts, list):
        return []
    found = []
    for sheet, count in zip(doc.get("sheets", []), counts):
        if not isinstance(count, dict):
            continue
        for field, name, held_of in _COUNTED:
            printed = count.get(field)
            if not _int(printed) or printed < 0:
                continue
            held = held_of(sheet)
            if printed > held:
                found.append(f"{COUNT_GAP} sheet {sheet['id']} {name}: the sheet prints "
                             f"{printed}, the record holds {held}")
    return found


def warnings(doc: dict, counts=None) -> list[str]:
    """What in the valid lean records [doc] would make a try give its answer away, or
    may be missing from them. A warning never refuses the records: the upload prints it and
    goes on.

    A pattern whose key or one of its keys is the fixed tail of every example that holds it
    is named, once per such key: its blank would fall on a phrase every example ends with,
    such as いいです after ほうが, and not on the part the rule changes (D19). The app's
    builder blanks any of them, so each is checked. The builder blanks one key per example
    (`_keyOf` takes the first match), so a repeated key adds no second blank, and it is
    named once.

    With [counts], the count gaps of count_gaps() follow, each starting with COUNT_GAP."""
    found = []
    for sheet in doc.get("sheets", []):
        printed = [plain_of(e["text"]) for e in sheet.get("examples", [])]
        for k, pattern in enumerate(sheet.get("patterns", [])):
            for key in dict.fromkeys([pattern["key"], *pattern.get("keys", [])]):
                holding = [p for p in printed if key in p]
                if holding and all(_fixed_tail(p, key) for p in holding):
                    found.append(f"sheet {sheet['id']} pattern {k}: key {key!r} is the fixed "
                                 "tail of every example, so its blank tests a fixed phrase; "
                                 "key the part the rule changes")
    return found + count_gaps(doc, counts)


# ───────────── building ─────────────

def romaji_of(kana: str, tile: bool = False) -> str:
    """Hepburn romaji of [kana], with half-width punctuation. With [tile], a closing は or へ
    after other kana is the particle (wa, e), as a phrase tile ends with its particle. The
    build reads a `phrase` item this way too, so こんにちは is konnichiwa. A word is read as
    written, so はは stays haha."""
    body, tail = kana, ""
    while body and body[-1] in _PUNCT:
        body, tail = body[:-1], _PUNCT[body[-1]] + tail
    end = ""
    if tile and len(body) >= 2 and body[-1] in _PARTICLE_END:
        body, end = body[:-1], _PARTICLE_END[body[-1]]
    return (romaji(body) + end + tail).translate(_PUNCT_TABLE)


def _squash(text: str) -> str:
    """[text] with its phrase spaces removed."""
    return "".join(text.split())


def _ends_with_particle(phrase: str) -> bool:
    """True if [phrase], as printed and before its punctuation, closes with a bare は or へ.
    A は or へ inside braces is part of a kanji word's reading, never a particle."""
    printed = plain_of(phrase).rstrip("".join(_PUNCT))
    return printed[-1:] in _PARTICLE_END


def _tiles(text: str) -> list[dict]:
    """One tile per phrase of the example, in order: as printed, with its braces, in kana and
    in romaji."""
    return [{"text": plain_of(p), "ruby": p, "kana": kana_of(p),
             "romaji": romaji_of(kana_of(p), tile=_ends_with_particle(p))}
            for p in text.split()]


def _example(example: dict) -> dict:
    tiles = _tiles(example["text"])
    return {**example,
            "speaker": example.get("speaker"),
            "plain": _squash(plain_of(example["text"])),
            "kana": _squash(kana_of(example["text"])),
            "romaji": " ".join(t["romaji"] for t in tiles),
            "tiles": tiles}


def _choice(item: dict) -> dict:
    return {"id": item.get("id"), "kana": item["kana"], "en": item["en"]}


def _choices(items: list[dict], k: int) -> list[dict]:
    """The item [k]'s meaning, then up to CHOICES - 1 other words of the same sheet: the same
    kind first, each group in sheet order from the item on. No two share a reading or a
    meaning. The app orders them on screen."""
    item = items[k]
    ring = items[k + 1:] + items[:k]
    picked = [item]
    for other in ([o for o in ring if o["kind"] == item["kind"]]
                  + [o for o in ring if o["kind"] != item["kind"]]):
        if len(picked) == CHOICES:
            break
        if all(other["en"] != p["en"] and other["kana"] != p["kana"] for p in picked):
            picked.append(other)
    return [_choice(p) for p in picked]


def _merged(items: list[dict]) -> list[dict]:
    """[items] with each run of one kana and one surface as one item: the first in sheet
    order, its meanings joined with MEANING_JOIN, each meaning once (D18)."""
    out: list[dict] = []
    first: dict[tuple[str, str, bool], dict] = {}
    for item in items:
        # A kanji and a word of one surface and one kana stay two (D13).
        key = (item["kana"], item["surface"], item["kind"] == KANJI)
        same = first.get(key)
        if same is None:
            item = dict(item)
            first[key] = item
            out.append(item)
        elif item["en"] not in same["en"].split(MEANING_JOIN):
            same["en"] = same["en"] + MEANING_JOIN + item["en"]
    return out


def _usable(form: str) -> bool:
    """True if [form] names a word in a text: two or more characters, or a kanji. A single
    kana would match almost any sentence. As the app's builder reads it."""
    return len(form) >= 2 or bool(_KANJI_RUN.search(form))


def _sentence_words(example: dict, items: list[dict]) -> set[str]:
    """The words of [example] that another sentence can share: each item of the sheet whose
    surface or kana it holds, and each of its kanji runs."""
    texts = (_squash(plain_of(example["text"])), _squash(kana_of(example["text"])))
    words = {f"kanji:{run}" for run in _KANJI_RUN.findall(texts[0])}
    for n, item in enumerate(items):
        forms = [f for f in (item["surface"], item["kana"]) if _usable(f)]
        if any(f in t for f in forms for t in texts):
            words.add(f"item:{n}")
    return words


def _meaning_choices(examples: list[dict], items: list[dict], k: int) -> list[str]:
    """The meanings a staff line [k] offers: its own, then up to CHOICES - 1 others of the
    sheet, those of sentences that share a word with it first, then the rest, each group in
    sheet order (D20). No meaning twice. The app orders them on screen."""
    words = [_sentence_words(e, items) for e in examples]
    others = [n for n in range(len(examples)) if n != k]
    picked = [examples[k]["en"]]
    for n in ([n for n in others if words[n] & words[k]]
              + [n for n in others if not words[n] & words[k]]):
        if len(picked) == CHOICES:
            break
        if examples[n]["en"] not in picked:
            picked.append(examples[n]["en"])
    return picked


def _examples(examples: list[dict], items: list[dict]) -> list[dict]:
    """The built examples: each with its tiles, a staff line with its meaning choices, and a
    correction with its `correctionChoices`: the right sentence, then the wrong one, as
    printed (D13). The app orders them on screen."""
    built = []
    for k, e in enumerate(examples):
        out = _example(e)
        if e.get("speaker") == "staff":
            out["choices"] = _meaning_choices(examples, items, k)
        if "wrong" in e:
            out["correctionChoices"] = [plain_of(e["text"]), plain_of(e["wrong"])]
        built.append(out)
    return built


def _reading_choices(item: dict) -> list[str]:
    """A `kanji` item's reading choices: its kana, then its other `on` and `kun` readings in
    that order, none twice once katakana folds to hiragana (D13). Empty for any other item,
    and for a kanji with no other reading: a pick that cannot be missed earns nothing."""
    if item["kind"] != KANJI:
        return []
    picked = [item["kana"]]
    for reading in [*item.get("on", []), *item.get("kun", [])]:
        if hiragana(reading) not in {hiragana(p) for p in picked}:
            picked.append(reading)
    return picked if len(picked) >= 2 else []


def _built_item(items: list[dict], k: int) -> dict:
    item = items[k]
    out = {**item, "romaji": romaji_of(item["kana"], tile=item["kind"] == PHRASE),
           "choices": _choices(items, k)}
    readings = _reading_choices(item)
    if readings:
        out["readingChoices"] = readings
    return out


def _table_tries(tables: list[dict]) -> list[dict]:
    """One try per marked cell: every label cell of its row and of its column as the prompt,
    the marked cell as the answer, and the unmarked body cells of its own column as the other
    choices (D13, TRIAL-2). Cells read without their braces, and two cells that print the
    same are one choice. A marked cell with no other choice gets no try: a pick that cannot
    be missed earns nothing."""
    tries = []
    for t, table in enumerate(tables):
        cells = [[plain_of(c) for c in row] for row in table["cells"]]
        rows = table.get("labelRows", LABEL_DEFAULT)
        cols = table.get("labelCols", LABEL_DEFAULT)
        marked = {tuple(m[:2]) for m in table["marked"]}
        for r, c in (tuple(m[:2]) for m in table["marked"]):
            answer = cells[r][c]
            choices = [answer]
            for i in range(rows, len(cells)):
                text = cells[i][c]
                if (i, c) not in marked and text.strip() and text not in choices:
                    choices.append(text)
            if len(choices) < 2:
                continue
            prompt = [cells[r][j] for j in range(cols) if cells[r][j].strip()] + \
                     [cells[i][c] for i in range(rows) if cells[i][c].strip()]
            tries.append({"table": t, "row": r, "col": c, "prompt": prompt,
                          "answer": answer, "choices": choices})
    return tries


def build(doc: dict) -> dict:
    """What a lesson's tries need, built from the lean records [doc]. Refuses records that
    fail errors(). Every sheet keeps its fields, and gains built items (same-kana,
    same-surface items merged, a `kanji` item with its `readingChoices`), examples (a
    correction with its `correctionChoices`) and `tableTries`."""
    found = errors(doc)
    if found:
        raise LeanRefused("; ".join(found[:5]) + (" ..." if len(found) > 5 else ""))
    doc = copy.deepcopy(doc)
    sheets = []
    for sheet in doc["sheets"]:
        items = _merged(sheet.get("items", []))
        sheets.append({
            **sheet,
            "items": [_built_item(items, k) for k in range(len(items))],
            "examples": _examples(sheet.get("examples", []), items),
            "patterns": sheet.get("patterns", []),
            "tables": sheet.get("tables", []),
            "tableTries": _table_tries(sheet.get("tables", [])),
        })
    return {**doc, "sheets": sheets}
