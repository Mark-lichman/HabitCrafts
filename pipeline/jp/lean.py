"""The lean contract: the records the extraction model writes for a sheet, and what code
builds from them (plan 2026-12-16-lessons-and-learning-tree, Task 3, D16, PIN-16).

The model copies what the page prints and invents nothing. It writes no tiles, no choices and
no flag per table cell (docs/opm-sheet-extraction.md, "Extraction test, 2026-12-16"). A lean
file, `jp_lessons_lean.json`, holds one record per sheet:

    {"sheets": [{"id": "L02", "title": "...",
                 "items":    [{"kind", "surface", "kana", "en", "id"?, "image"?}],
                 "examples": [{"text", "en", "speaker"?}],
                 "patterns": [{"pattern", "explain", "key"}],
                 "tables":   [{"title"?, "cells": [[str]], "marked": [[row, col]]}]}]}

- An item is a word or phrase: its kind, its surface as printed, its reading in kana and its
  English. `id` and `image` join it to the course's word file and its picture, when it has one.
  Its kana may also print the slot mark ○ and the marks 。 and ？, so a Phrase frame such as
  ○○をください keeps its form. A `phrase` item reads a closing は or へ as wa or e, as a tile
  does; any other item reads as written.
- An example is one string. Its phrases are split by spaces, and each kanji word is followed
  by its reading in braces, as ruby.py writes it: `水{みず}を 飲{の}みます。`. The speaker is
  `staff` or `you` when the page shows a question and its reply.
- A pattern carries its key: the particle or ending it teaches.
- A table carries its cells, row by row. The first row and the first column are the labels the
  page prints. `marked` lists the body cells the page marks, as [row, column].

Code builds, from these records: tiles from an example's spaces, hiragana from its braces
(ruby.kana_of), romaji, word choices from the same sheet, a staff line's meaning choices,
and a table try per marked cell that has another choice.
An unknown kind or field passes through untouched, so a later contract stays opaque here.
The build is pure: the same records always give the same tries.

No try gives its answer away (plan 2026-12-16-lessons-and-learning-tree, Task 25, D18 to
D20). lib/quiet_room/lessons/lesson_builder.dart keeps the same rules:
- Two items of a sheet with the same kana and the same surface are one item: the first in
  sheet order, its meanings joined with "; " (D18). With two surfaces they stay two, and a
  word's choices never hold another word of its kana.
- warnings() names a pattern whose key is the fixed tail of every example that holds it: the
  blank would test a fixed phrase, not the part the rule changes (D19). A warning never
  refuses the records.
- A staff line's wrong meanings come from sentences that share a word with it first, then
  the rest of the sheet, each group in sheet order (D20).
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
# Phrase frame such as ○○をください, and the sentence marks 。 and ？.
_ITEM_MARKS = "○。？"
# The item kind whose closing は or へ is the particle, as a tile's is (ruling (b), 2026-12-17).
PHRASE = "phrase"
# What joins the meanings of two merged items (D18).
MEANING_JOIN = "; "
# The marks a sentence may end with, set aside when its tail is read (as the app's builder).
_END_MARKS = "。、？！"
# A kanji run of a sentence: one word that two sentences can share (D20). The same class as
# the app's builder.
_KANJI_RUN = re.compile(r"[々㐀-䶿一-鿿]+")

__all__ = ["CHOICES", "HAS_KANJI", "LEAN_FILE", "LeanRefused", "MEANING_JOIN", "SPEAKERS",
           "build", "errors", "load", "romaji_of", "warnings"]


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


def _item_errors(item: dict, where: str) -> list[str]:
    errs = _need(item, ("kind", "surface", "kana", "en"), where)
    kana = item.get("kana")
    # The marks pass beside kana, never alone: the rest must still be kana.
    if _text(kana) and not is_kana(kana.translate({ord(m): None for m in _ITEM_MARKS})):
        errs.append(f"{where}: 'kana' is not kana: {kana!r}")
    for f in ("id", "image"):
        if f in item and not _text(item[f]):
            errs.append(f"{where}: '{f}' is not text")
    return errs


def _example_errors(example: dict, where: str) -> list[str]:
    errs = _need(example, ("text", "en"), where)
    text = example.get("text")
    if _text(text):
        errs += [f"{where}: {e}" for e in ruby_errors(text, kana_of(text))]
        # ruby_errors names an empty reading and a reading with a kanji; this names the rest.
        for m in BRACE.finditer(text):
            reading = m.group()[1:-1]
            if reading and not HAS_KANJI.search(reading) and not is_kana(reading):
                errs.append(f"{where}: reading {m.group()} is not kana")
    speaker = example.get("speaker")
    if speaker is not None and speaker not in SPEAKERS:
        errs.append(f"{where}: 'speaker' is {speaker!r}, not one of {', '.join(SPEAKERS)}")
    return errs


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
    marked = table.get("marked")
    if not isinstance(marked, list):
        return [f"{where}: 'marked' is not a list"]
    seen = set()
    for m in marked:
        if (not isinstance(m, list) or len(m) != 2
                or not all(isinstance(v, int) and not isinstance(v, bool) for v in m)):
            errs.append(f"{where}: mark {m!r} is not a row and column pair")
            continue
        r, c = m
        if not (0 <= r < len(cells) and 0 <= c < width):
            errs.append(f"{where}: mark {m} is outside the table")
        elif r == 0 or c == 0:
            errs.append(f"{where}: mark {m} is on a label, not a body cell")
        elif not cells[r][c].strip():
            errs.append(f"{where}: mark {m} is on an empty cell")
        elif (r, c) in seen:
            errs.append(f"{where}: mark {m} is listed twice")
        seen.add((r, c))
    return errs


def errors(doc: dict) -> list[str]:
    """Why [doc] is not a valid lean file (empty: valid)."""
    if not isinstance(doc, dict):
        return ["the lean file is not a JSON object"]
    sheets = doc.get("sheets")
    if not isinstance(sheets, list) or not all(isinstance(s, dict) for s in sheets):
        return ["'sheets' is not a list of sheet records"]
    errs: list[str] = []
    ids: set[str] = set()
    for n, sheet in enumerate(sheets):
        sid = sheet.get("id")
        where = f"sheet {sid or n}"
        if not _text(sid):
            errs.append(f"sheet {n}: no 'id'")
        elif sid in ids:
            errs.append(f"sheet id {sid!r} twice")
        else:
            ids.add(sid)
        for k, item in enumerate(_list(sheet, "items", where, errs)):
            errs += _item_errors(item, f"{where} item {k}")
        for k, example in enumerate(_list(sheet, "examples", where, errs)):
            errs += _example_errors(example, f"{where} example {k}")
        for k, pattern in enumerate(_list(sheet, "patterns", where, errs)):
            errs += _need(pattern, ("pattern", "explain", "key"), f"{where} pattern {k}")
        for k, table in enumerate(_list(sheet, "tables", where, errs)):
            errs += _table_errors(table, f"{where} table {k}")
    return errs


def _fixed_tail(sentence: str, key: str) -> bool:
    """True if [key] is the whole last phrase or phrases of [sentence] (end marks aside): it
    ends the sentence and starts where a phrase starts."""
    body = sentence.rstrip(_END_MARKS)
    if not key or not body.endswith(key):
        return False
    before = body[:-len(key)]
    return not before or before[-1].isspace()


def warnings(doc: dict) -> list[str]:
    """What in the valid lean records [doc] would make a try give its answer away. A
    warning never refuses the records: the upload prints it and goes on.

    A pattern whose key is the fixed tail of every example that holds it is named: its blank
    would fall on a phrase every example ends with, such as いいです after ほうが, and not
    on the part the rule changes (D19)."""
    found = []
    for sheet in doc.get("sheets", []):
        printed = [plain_of(e["text"]) for e in sheet.get("examples", [])]
        for k, pattern in enumerate(sheet.get("patterns", [])):
            key = pattern["key"]
            holding = [p for p in printed if key in p]
            if holding and all(_fixed_tail(p, key) for p in holding):
                found.append(f"sheet {sheet['id']} pattern {k}: key {key!r} is the fixed tail "
                             "of every example, so its blank tests a fixed phrase; key the "
                             "part the rule changes")
    return found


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
    first: dict[tuple[str, str], dict] = {}
    for item in items:
        same = first.get((item["kana"], item["surface"]))
        if same is None:
            item = dict(item)
            first[(item["kana"], item["surface"])] = item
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
    """The built examples: each with its tiles, and a staff line with its meaning choices."""
    return [{**_example(e), "choices": _meaning_choices(examples, items, k)}
            if e.get("speaker") == "staff" else _example(e)
            for k, e in enumerate(examples)]


def _table_tries(tables: list[dict]) -> list[dict]:
    """One try per marked cell: its row and column labels as the prompt, the marked cell as
    the answer, and the unmarked cells of its row, then of its column, as the other choices.
    A marked cell with no other choice gets no try: a pick that cannot be missed earns nothing."""
    tries = []
    for t, table in enumerate(tables):
        cells = table["cells"]
        marked = {tuple(m) for m in table["marked"]}
        for r, c in (tuple(m) for m in table["marked"]):
            answer = cells[r][c]
            choices = [answer]
            body = ([(r, j) for j in range(1, len(cells[r]))]
                    + [(i, c) for i in range(1, len(cells))])
            for cell in body:
                text = cells[cell[0]][cell[1]]
                if cell not in marked and text.strip() and text not in choices:
                    choices.append(text)
            if len(choices) < 2:
                continue
            tries.append({"table": t, "row": r, "col": c, "prompt": [cells[r][0], cells[0][c]],
                          "answer": answer, "choices": choices})
    return tries


def build(doc: dict) -> dict:
    """What a lesson's tries need, built from the lean records [doc]. Refuses records that
    fail errors(). Every sheet keeps its fields, and gains built items (same-kana,
    same-surface items merged), examples and `tableTries`."""
    found = errors(doc)
    if found:
        raise LeanRefused("; ".join(found[:5]) + (" ..." if len(found) > 5 else ""))
    doc = copy.deepcopy(doc)
    sheets = []
    for sheet in doc["sheets"]:
        items = _merged(sheet.get("items", []))
        sheets.append({
            **sheet,
            "items": [{**item, "romaji": romaji_of(item["kana"], tile=item["kind"] == PHRASE),
                       "choices": _choices(items, k)} for k, item in enumerate(items)],
            "examples": _examples(sheet.get("examples", []), items),
            "patterns": sheet.get("patterns", []),
            "tables": sheet.get("tables", []),
            "tableTries": _table_tries(sheet.get("tables", [])),
        })
    return {**doc, "sheets": sheets}
