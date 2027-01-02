"""The sheet extraction eval: score the extraction prompt against the answer keys (plans
2026-12-16-sheet-upload-and-extraction, Task 16, and 2027-01-01-sheet-upload-flow, Task 1.3).

    python sheet_eval.py run --tune      the practice sheets; prints, writes nothing in the repo
    python sheet_eval.py run --final --confirm-paid-run
                                         the 16 sheets, each read once; writes eval_report.json,
                                         eval_run.json and eval_outputs/
    python sheet_eval.py rescore         score the saved outputs again, offline
    python sheet_eval.py check REPORT    exit 0 on a pass, or on a recorded miss while upload
                                         stays off. --require-repair and --require-final add a
                                         condition each, and print REPAIR_OK and FINAL_OK

The test set sits in tests/fixtures/sheets/ (D18): one folder per sheet with its pages and its
answer key, `gold.json`. A key is one lean sheet record, and validation and scoring wrap it as
{"sheets": [key]}. A key may also hold `unread`, the pages nobody can read. The sheets have
three groups (PIN-16):
- practice: 8 of the 12 first sheets, and the 2 bad pages in practice-unread/. `run --tune`
  reads this group only. The final run scores the 8.
- old hidden: the 4 of the first final test (HELD_OUT). They stay in the report and decide
  nothing.
- deciding: the 4 in hidden-2/ (DECIDING). They alone set the bar.

`run` asks the extractor that firebase/sheet_functions/config.js names, with the system
message extract.js sends (prompt.md, then the lean contract), and the sheet's pages as
extract.js sends them. The reply gets the repairs that extract.js makes (ids and page numbers).
A reply that is then not a valid lean file scores as nothing found, because the function would
fail it. A judge from another vendor (JUDGE_MODEL) then grades each record against the pages,
by the D19 rules (JUDGE_PROMPT). The run reads the provider key from OPENROUTER_API_KEY or
~/.secrets/openrouter.key.

Spend (PIN-20). The ledger keeps the spend over every live run, outside the repo. A paid run
needs a ledger that holds at least the committed report's spend, and stops before its first
call when the rest of SPEND_CAP_USD does not cover it. A lock file stops two paid runs at once.
Under pytest the provider key is refused, so no test can pay (PIN-22).

One read per sheet (PIN-23). The final run writes a journal beside the ledger, so a fresh
worktree sees earlier reads. It holds the run id, the hashes, each call, and each answer as it
arrives, before the judge call. Any answer is the sheet's one read, even an empty or broken
one. A restart reuses each answer and each verdict, and makes only the missing calls. The
journal never continues under other hashes. The run refuses once the report covers the deciding
group.

Scoring, per sheet, then pooled over a set of sheets:
- Items. An extracted item matches a key item when its surface matches after NFKC and
  dropping spaces and end marks, or its kana matches after a katakana-to-hiragana fold. A
  `kanji` item matches only a `kanji` item, on surface. Each item matches once: surface
  matches first, so 橋 and 箸 (both はし) find their own. Recall is matched over key items,
  precision matched over extracted items, so a sheet whose key has no items adds nothing to
  recall and counts each extracted item as extra.
- Examples match by their text as printed (braces, spaces and end marks aside), patterns when
  their `key` or `keys` share a value.
- Marked cells match by row and column after both sides drop their label rows and columns.
  Each key table pairs with the extracted table whose body agrees with it in the most cells.
  The score is the marks both sides hold over the marks either side holds.
- Judge wrong is the share of judged records the judge calls wrong.

Two more blocks stand apart from those numbers:
- Placement (PIN-7). A matched item, example, pattern or table is inside when the center of its
  true box lies in the box of the part it names, on the same page. One with no part is outside.
  The true boxes are in true_boxes.json, and in hidden-2/true_boxes.json for the deciding group.
  The deciding group alone sets the bar, 0.90 (PIN-37).
- Unread pages (A8): the bad pages the reply lists, the entries it writes for a bad page, and
  the replies that were refused. This block sets no bar.

The bar (D19) holds on the deciding group's numbers: item recall 0.85, item precision 0.90,
judge wrong at most 0.05 and marked cells 0.90. `check` has two rule sets:
- The first report, pinned by its sha256 (FIRST_REPORT_SHA256), scored the 4 old hidden sheets.
  It passes while the keys and its recorded outputs still give its numbers and upload is off.
  Its prompt may have changed since (PIN-28).
- Every other report needs every field, every hash (bound_hashes), its run record with one
  answer per sheet, and the blocks and numbers that its saved outputs give.
A recorded miss (`"bar": "miss"`) passes only while kSheetUploadReady is false, and prints
`MISS: upload stays off` (D20).

This file imports its model client only when a paid call is due, so `check`, `rescore` and the
tests need only requirements-test.txt.
"""

from __future__ import annotations

import argparse
import base64
import contextlib
import hashlib
import json
import math
import os
import re
import sys
import threading
import time
import unicodedata
import uuid
from datetime import datetime, timezone
from pathlib import Path

import lean
from ruby import plain_of

JP = Path(__file__).resolve().parent
REPO = JP.parents[1]
SHEETS = JP / "tests" / "fixtures" / "sheets"
KEY_FILE_NAME = "gold.json"
REPORT_NAME = "eval_report.json"
RUN_RECORD_NAME = "eval_run.json"
OUTPUTS_NAME = "eval_outputs"
TRUE_BOXES_NAME = "true_boxes.json"
# The nested folders of the deciding sheets and of the bad practice pages.
DECIDING_FOLDER = "hidden-2"
UNREAD_FOLDER = "practice-unread"
FUNCTIONS = REPO / "firebase" / "sheet_functions"
PROMPT = FUNCTIONS / "prompt.md"
CONFIG = FUNCTIONS / "config.js"
MATERIAL_STEP = REPO / "lib" / "quiet_room" / "onboarding" / "material_step.dart"

# The old hidden sheets, one per family (D19). They decide nothing now (PIN-16).
HELD_OUT = ("tutor-02-class-handout", "jlpt-02-counters", "talk-03-jikoshoukai",
            "gram-03-adjectives-blog")
# The deciding sheets, one per family (PIN-8). Nobody tunes on them or on HELD_OUT.
DECIDING = ("gram-04-potential-form", "jlpt-04-time-readings", "talk-04-hair-salon",
            "tutor-04-pointing-words")
GROUPS = ("deciding", "oldHidden", "practice")

# The first final report (2026-12-20) and the prompt it scored, as file_sha256() gives them.
FIRST_REPORT_SHA256 = "3c1d173e2890a4ab27b3098318de17d6196d40d00a3f1b30726618703b0e7ab6"
FIRST_PROMPT_SHA256 = "78ee919efd8b942f8136e1a68f254b2694c35e1e031682bb00256b82e1573e82"

# The judge: an OpenRouter model id from another vendor than the extractor (D19).
JUDGE_MODEL = "openai/gpt-6.1-sol"
PROVIDER_URL = "https://openrouter.ai/api/v1/chat/completions"
KEY_ENV = "OPENROUTER_API_KEY"
KEY_FILE = Path.home() / ".secrets" / "openrouter.key"
# Set by tests/conftest.py, and inherited by each process a test starts.
OFFLINE_ENV = "SHEET_EVAL_OFFLINE"
# The live runs' spend cap, over every run the ledger records (D19, PIN-20).
SPEND_CAP_USD = 10.0
# What one call may cost, for the budget check before a run: 2 USD for the 16 sheets (A4).
READ_COST_USD = 0.085
JUDGE_COST_USD = 0.04
LEDGER = Path(os.environ.get("SHEET_EVAL_LEDGER",
                             Path.home() / ".cache" / "sheet_eval" / "spend.json"))
# Both sit beside the ledger, outside every worktree.
JOURNAL_NAME = "final_run.jsonl"
LOCK_NAME = "paid_run.lock"
# Tuning output stays out of the repo, beside the ledger.
TUNE_NAME = "tune"
JUDGE_MAX_TOKENS = 8000
CALL_ATTEMPTS = 4
# A lean file is a few levels deep. A reply nested past this counts as broken, because Python
# cannot write a very deep one.
MAX_DEPTH = 100

# The release bar (D19). judgeWrong is a ceiling; the rest are floors.
BAR = {"itemRecall": 0.85, "itemPrecision": 0.90, "judgeWrong": 0.05, "markedCells": 0.90}
CEILINGS = ("judgeWrong",)
# The bar of tap on a part: the share of entries inside the box of their part (PIN-7).
PLACEMENT_BAR = 0.90
NUMBER_PLACES = 4

# The lists of a sheet record whose records are its entries.
ENTRY_FIELDS = ("items", "examples", "patterns", "tables")
# The reasons the model may give for a page it cannot read. The server gives the others.
MODEL_REASONS = ("blurry", "too-small", "unclear")

# The marks a surface or a sentence may print that matching sets aside (NFKC first, so the
# full-width forms fold to these).
_END_MARKS = "。、？！?!.,，．｡､"
_SPACE = re.compile(r"\s+")

JUDGE_PROMPT = """\
You check study records that a model extracted from the pages of one Japanese study sheet. \
Each numbered line is one record: an item (a word or phrase with its reading and meaning), an \
example sentence, a grammar pattern, or a table with its marked cells. Compare each record \
with the pages.

Answer right when the sheet teaches it as written, wrong when the sheet contradicts it or it \
is not study content on the sheet, and unsure when you cannot tell from the pages. Check the \
Japanese, the kana reading and the meaning, and that each meaning belongs to its own word.

These rules hold:
- A blank, a struck-out or crossed-out wrong sentence, a heading and a homework line are not \
content. A record made from one of them is wrong. An answer the sheet prints for a blank, as \
in an answer key, is content. A word a heading teaches with its meaning, such as a title that \
names the lesson's words and glosses them, is content; the heading line itself is not.
- A correction is an example whose sentence is the corrected one and whose `wrong` is the \
sentence the sheet marks wrong. It is right when the sheet prints both.
- A faithful kana writing of printed romaji is right, though the sheet prints no kana.
- A verb in dictionary form is right when the sheet prints another form of it.
- An item marked `from: picture` is right if the picture cues it at the sheet's level, though \
the sheet prints no word for it.
- A reading in braces is the reading of the kanji right before it, and only of those kanji: \
kana outside the braces is read as printed, so ご飯{はん} reads ごはん and 食{た}べます reads \
たべます.

Answer unsure rather than guess. Then list what the sheet teaches that no record holds: a \
word, a phrase, a sentence or a pattern, not every word inside an example sentence.

Reply with one JSON object only: {"verdicts": [{"n": 1, "verdict": "right", "why": "..."}], \
"missing": ["..."]}, one verdict per numbered line, in order. `why` is one short sentence."""


class EvalError(Exception):
    """The eval cannot run or check as asked."""


class NoAnswer(Exception):
    """A model call that gave no answer. [retry] says that the same call may work now, and
    [billed] that the provider may still bill it."""

    def __init__(self, message: str, retry: bool = False, billed: bool = False):
        super().__init__(message)
        self.retry, self.billed = retry, billed


# ───────────── the test set ─────────────

def _keyed_folders(folder: Path) -> list[str]:
    if not folder.is_dir():
        return []
    return sorted(p.name for p in folder.iterdir()
                  if p.is_dir() and (p / KEY_FILE_NAME).exists())


def all_sheets(sheets_dir: Path = SHEETS) -> list[str]:
    """The 12 first sheets: the folders right under [sheets_dir] that hold an answer key. The
    nested folders hold no key of their own, so this never lists their sheets."""
    return _keyed_folders(sheets_dir)


def group_of(sheet: str) -> str:
    """The group of GROUPS that [sheet] is in (PIN-16)."""
    if sheet in DECIDING:
        return "deciding"
    return "oldHidden" if sheet in HELD_OUT else "practice"


def sheets_for(mode: str, sheets_dir: Path = SHEETS) -> list[str]:
    """The sheets a run reads: `tune` the practice group only, `final` the 12 first sheets and
    the deciding ones."""
    first = all_sheets(sheets_dir)
    if mode == "tune":
        return [s for s in first if group_of(s) == "practice"] + \
            _keyed_folders(sheets_dir / UNREAD_FOLDER)
    if mode == "final":
        return first + sorted(DECIDING)
    raise EvalError(f"no run mode {mode!r}")


def sheet_folder(sheet: str, sheets_dir: Path = SHEETS) -> Path:
    if sheet in DECIDING:
        return sheets_dir / DECIDING_FOLDER / sheet
    nested = sheets_dir / UNREAD_FOLDER / sheet
    return nested if nested.is_dir() else sheets_dir / sheet


def _read_json(path: Path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def load_key(sheet: str, sheets_dir: Path = SHEETS) -> dict:
    return _read_json(sheet_folder(sheet, sheets_dir) / KEY_FILE_NAME)


def load_true_boxes(sheets_dir: Path = SHEETS) -> dict:
    """A true_boxes.json: {sheet: {"items": [{"entry", "page", "box"}], "examples": ...}}, one
    list per kind of entry, in the order of the key."""
    return _read_json(sheets_dir / TRUE_BOXES_NAME)


def load_boxes(sheet: str, sheets_dir: Path = SHEETS) -> dict:
    """The true boxes of [sheet]. A bad practice page has no entry, so it has no box."""
    key = load_key(sheet, sheets_dir)
    if not any(key.get(f) for f in ENTRY_FIELDS):
        return {f: [] for f in ENTRY_FIELDS}
    folder = sheets_dir / DECIDING_FOLDER if sheet in DECIDING else sheets_dir
    boxes = load_true_boxes(folder).get(sheet) or {}
    for f in ENTRY_FIELDS:
        if len(boxes.get(f) or []) != len(key.get(f) or []):
            raise EvalError(f"the true boxes of {sheet} do not cover its key's {f}")
    return boxes


def page_count(folder: Path) -> int:
    """How many pages the extractor gets: one for a sheet.png, else the pages of sheet.pdf.
    Chrome writes the page objects of a PDF uncompressed, so their marks can be counted."""
    if (folder / "sheet.png").exists():
        return 1
    return len(re.findall(rb"/Type /Page\b", (folder / "sheet.pdf").read_bytes()))


def _text_sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def file_sha256(path: Path) -> str:
    """The sha256 of [path] with CRLF read as LF, so a Windows checkout and CI agree."""
    return hashlib.sha256(Path(path).read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def vendor(model: str) -> str:
    """The vendor of an OpenRouter model id: the part before `/`."""
    return model.split("/", 1)[0]


def extractor_model(config: Path = CONFIG) -> str:
    """The extractor config.js names, so the eval scores the model the function calls."""
    found = re.search(r"EXTRACTOR_MODEL:\s*'([^']+)'", Path(config).read_text(encoding="utf-8"))
    if not found:
        raise EvalError(f"{config} names no EXTRACTOR_MODEL")
    return found.group(1)


def max_output_tokens(config: Path = CONFIG) -> int:
    """The reply limit config.js gives the extractor."""
    found = re.search(r"MAX_OUTPUT_TOKENS:\s*([\d_]+)", Path(config).read_text(encoding="utf-8"))
    if not found:
        raise EvalError(f"{config} names no MAX_OUTPUT_TOKENS")
    return int(found.group(1).replace("_", ""))


def upload_ready(material_step: Path = MATERIAL_STEP) -> bool:
    found = re.search(r"const bool kSheetUploadReady = (true|false);",
                      Path(material_step).read_text(encoding="utf-8"))
    if not found:
        raise EvalError(f"{material_step} sets no kSheetUploadReady")
    return found.group(1) == "true"


def contract() -> str:
    """The contract text of lean.py's docstring, as lean.js's CONTRACT holds it."""
    doc = lean.__doc__.replace("\r\n", "\n")
    start = doc.index("The model copies what the page prints")
    end = doc.index("\nCode builds, from these records")
    return doc[start:end].rstrip()


def system_message(prompt: str) -> str:
    """The system message extract.js sends: the prompt, then the lean contract."""
    return f"{prompt.strip()}\n\n## The lean contract\n\n{contract()}\n"


def bound_hashes(sheets_dir: Path = SHEETS, prompt: Path = PROMPT, config: Path = CONFIG) -> dict:
    """What a final report is bound to (PIN-27): the prompt, the contract text, every key, both
    files of true boxes, and the extractor. No whole code file is in it, so a later code fix
    does not break the report."""
    sheets = [*sheets_for("final", sheets_dir), *_keyed_folders(sheets_dir / UNREAD_FOLDER)]
    return {
        "prompt": file_sha256(prompt),
        "contract": _text_sha256(contract()),
        "keys": {s: file_sha256(sheet_folder(s, sheets_dir) / KEY_FILE_NAME) for s in sheets},
        "trueBoxes": {name: file_sha256(sheets_dir / name) for name in
                      (TRUE_BOXES_NAME, f"{DECIDING_FOLDER}/{TRUE_BOXES_NAME}")},
        "extractor": {"model": extractor_model(config),
                      "maxOutputTokens": max_output_tokens(config)},
    }


def _hash_gaps(want: dict, got) -> list[str]:
    """The names in [want], bound_hashes() of now, whose hash in [got] is another or missing,
    and the names that only [got] holds."""
    got = got if isinstance(got, dict) else {}
    names = {"prompt": "prompt.md", "contract": "the lean contract"}
    gaps = [name for field, name in names.items() if got.get(field) != want[field]]
    for field, name in (("keys", "the key of {}"), ("trueBoxes", "{}"),
                        ("extractor", "the extractor's {}")):
        held = got.get(field) if isinstance(got.get(field), dict) else {}
        gaps += [name.format(n) for n in sorted({*want[field], *held})
                 if held.get(n) != want[field].get(n)]
    return gaps


# ───────────── matching ─────────────

def norm(text: str) -> str:
    """[text] after NFKC, with its spaces and end marks dropped."""
    text = unicodedata.normalize("NFKC", text or "")
    return _SPACE.sub("", text).translate({ord(m): None for m in _END_MARKS})


def norm_kana(text: str) -> str:
    """[text] as norm() gives it, with katakana folded to hiragana."""
    return lean.hiragana(norm(text))


def _is_kanji(item: dict) -> bool:
    return item.get("kind") == lean.KANJI


def _pairs(keys: list, gots: list, tests) -> list[tuple[int, int]]:
    """Which of [keys] matches which of [gots], one to one, by index. [tests] run in order: a
    pair the first test finds is never broken by a later one."""
    pairs: dict[int, int] = {}
    used: set[int] = set()
    for test in tests:
        for i, k in enumerate(keys):
            if i in pairs:
                continue
            for j, g in enumerate(gots):
                if j not in used and test(k, g):
                    pairs[i] = j
                    used.add(j)
                    break
    return sorted(pairs.items())


def _same_surface(k: dict, g: dict) -> bool:
    return _is_kanji(k) == _is_kanji(g) and bool(norm(k.get("surface"))) and \
        norm(k.get("surface")) == norm(g.get("surface"))


def _same_kana(k: dict, g: dict) -> bool:
    return not _is_kanji(k) and not _is_kanji(g) and bool(norm_kana(k.get("kana"))) and \
        norm_kana(k.get("kana")) == norm_kana(g.get("kana"))


def _same_text(k: dict, g: dict) -> bool:
    a, b = norm(plain_of(k.get("text") or "")), norm(plain_of(g.get("text") or ""))
    return bool(a) and a == b


def _pattern_keys(p: dict) -> set[str]:
    values = [p.get("key")] + list(p.get("keys") or [])
    return {norm(v) for v in values if isinstance(v, str) and norm(v)}


def _same_key(k: dict, g: dict) -> bool:
    return bool(_pattern_keys(k) & _pattern_keys(g))


# How each kind of entry matches, in order. Tables match by _table_pairs().
_TESTS = {"items": (_same_surface, _same_kana), "examples": (_same_text,),
          "patterns": (_same_key,)}


def _labels(table: dict, field: str) -> int:
    n = table.get(field, lean.LABEL_DEFAULT)
    return n if isinstance(n, int) and not isinstance(n, bool) else lean.LABEL_DEFAULT


def _body(table: dict) -> dict[tuple[int, int], str]:
    """The table's body cells by (row, column) after its label rows and columns drop."""
    rows, cols = _labels(table, "labelRows"), _labels(table, "labelCols")
    cells = table.get("cells") or []
    return {(r - rows, c - cols): norm(plain_of(cell))
            for r, row in enumerate(cells) if r >= rows and isinstance(row, list)
            for c, cell in enumerate(row) if c >= cols and isinstance(cell, str)}


def _marks(table: dict) -> set[tuple[int, int]]:
    rows, cols = _labels(table, "labelRows"), _labels(table, "labelCols")
    return {(m[0] - rows, m[1] - cols) for m in table.get("marked") or []
            if isinstance(m, list) and len(m) >= 2}


def _agreement(a: dict, b: dict) -> int:
    """How many body cells two tables print the same, at the same body row and column."""
    ba, bb = _body(a), _body(b)
    return sum(1 for rc, text in ba.items() if text and bb.get(rc) == text)


def _table_pairs(key_tables: list, got_tables: list) -> list[tuple[int, int]]:
    """Each key table with the extracted table that agrees with it in the most cells."""
    used: set[int] = set()
    pairs = []
    for i, kt in enumerate(key_tables):
        best, score = None, 0
        for j, gt in enumerate(got_tables):
            if j in used:
                continue
            agree = _agreement(kt, gt)
            if agree > score:
                best, score = j, agree
        if best is not None:
            used.add(best)
            pairs.append((i, best))
    return pairs


def _mark_counts(key_tables: list, got_tables: list) -> dict:
    return {"key": sum(len(_marks(t)) for t in key_tables),
            "got": sum(len(_marks(t)) for t in got_tables),
            "matched": sum(len(_marks(key_tables[i]) & _marks(got_tables[j]))
                           for i, j in _table_pairs(key_tables, got_tables))}


def _records(doc: dict | None, field: str) -> list[dict]:
    """[field]'s records over every sheet record of [doc], in order."""
    if not isinstance(doc, dict) or not isinstance(doc.get("sheets"), list):
        return []
    return [r for s in doc["sheets"] if isinstance(s, dict)
            for r in (s.get(field) or []) if isinstance(r, dict)]


def _counts(key: dict, doc: dict | None, field: str) -> dict:
    keys, gots = key.get(field, []), _records(doc, field)
    return {"key": len(keys), "got": len(gots), "matched": len(_pairs(keys, gots, _TESTS[field]))}


def score_sheet(key: dict, doc: dict | None, verdicts: list[dict] | None = None) -> dict:
    """The counts of one sheet: its key record [key] against the extracted lean file [doc]
    (None when the extraction failed), and the judge's [verdicts] on it."""
    verdicts = verdicts or []
    return {
        "items": _counts(key, doc, "items"),
        "examples": _counts(key, doc, "examples"),
        "patterns": _counts(key, doc, "patterns"),
        "marks": _mark_counts(key.get("tables", []), _records(doc, "tables")),
        "judge": {"judged": len(verdicts),
                  "wrong": sum(v.get("verdict") == "wrong" for v in verdicts),
                  "unsure": sum(v.get("verdict") == "unsure" for v in verdicts)},
    }


def _ratio(num: int, den: int) -> float | None:
    return round(num / den, NUMBER_PLACES) if den else None


def _sums(counts: list[dict]) -> dict:
    return {k: sum(c[k] for c in counts) for k in counts[0]} if counts else {}


def pooled(scores: list[dict]) -> dict:
    """The numbers of a set of sheets, each pooled over the set's counts."""
    if not scores:
        return {f: None for f in ("itemRecall", "itemPrecision", "judgeWrong", "markedCells",
                                  "exampleRecall", "examplePrecision", "patternRecall",
                                  "patternPrecision")}
    i, e, p, m, j = (_sums([s[f] for s in scores])
                     for f in ("items", "examples", "patterns", "marks", "judge"))
    return {
        "itemRecall": _ratio(i["matched"], i["key"]),
        "itemPrecision": _ratio(i["matched"], i["got"]),
        "judgeWrong": _ratio(j["wrong"], j["judged"]),
        "markedCells": _ratio(m["matched"], m["key"] + m["got"] - m["matched"]),
        "exampleRecall": _ratio(e["matched"], e["key"]),
        "examplePrecision": _ratio(e["matched"], e["got"]),
        "patternRecall": _ratio(p["matched"], p["key"]),
        "patternPrecision": _ratio(p["matched"], p["got"]),
    }


def meets_bar(numbers: dict) -> bool:
    """True if [numbers] meet the D19 bar. A number that could not be measured fails."""
    for field, bound in BAR.items():
        value = numbers.get(field)
        if value is None:
            return False
        if (value > bound) if field in CEILINGS else (value < bound):
            return False
    return True


def bar_outcome(recorded: str, numbers: dict, upload_ready: bool) -> tuple[bool, str]:
    """Whether a report that records [recorded] for the [numbers] that set the bar passes
    `check` while kSheetUploadReady is [upload_ready] (D20), and the line `check` prints."""
    actual = "pass" if meets_bar(numbers) else "miss"
    if recorded not in ("pass", "miss"):
        return False, f"the report's bar is {recorded!r}, not 'pass' or 'miss'"
    if recorded != actual:
        return False, f"the report's bar says {recorded} but the hidden sheets' numbers " \
                      f"{actual} it"
    if actual == "pass":
        return True, "PASS"
    if upload_ready:
        return False, "the report records a miss but kSheetUploadReady is true"
    return True, "MISS: upload stays off"


# ───────────── placement and unread pages ─────────────

def _parts(doc: dict | None) -> dict[str, dict]:
    """The parts of [doc] by id."""
    return {p["id"]: p for p in _records(doc, "parts") if isinstance(p.get("id"), str)}


def _part_of(entry: dict, parts: dict) -> dict | None:
    part = entry.get("part")
    return parts.get(part) if isinstance(part, str) else None


def _holds(part: dict | None, true: dict) -> bool:
    """True if the center of the true box [true] lies in the box of [part], on its page."""
    if part is None or part.get("page") != true["page"]:
        return False
    left, top, right, bottom = part["box"]
    x, y = (true["box"][0] + true["box"][2]) / 2, (true["box"][1] + true["box"][3]) / 2
    return left <= x <= right and top <= y <= bottom


def placements(key: dict, boxes: dict, doc: dict | None) -> list[tuple[str, dict, bool]]:
    """Each matched entry of [doc] as (its kind, its true box in [boxes], True when inside)."""
    parts = _parts(doc)
    found = []
    for field in ENTRY_FIELDS:
        keys, gots = key.get(field, []), _records(doc, field)
        pairs = _table_pairs(keys, gots) if field == "tables" else \
            _pairs(keys, gots, _TESTS[field])
        found += [(field, boxes[field][i], _holds(_part_of(gots[j], parts), boxes[field][i]))
                  for i, j in pairs]
    return found


def score_placement(key: dict, boxes: dict, doc: dict | None) -> dict:
    """How many matched entries of one sheet lie inside the box of the part they name (PIN-7)."""
    found = placements(key, boxes, doc)
    return {"matched": len(found), "inside": sum(inside for *_, inside in found)}


def _by_group(per_sheet: dict[str, dict]) -> dict[str, dict]:
    """The sums of [per_sheet] for each group that has a sheet in it."""
    sums = {g: _sums([c for s, c in per_sheet.items() if group_of(s) == g]) for g in GROUPS}
    return {g: total for g, total in sums.items() if total}


def placement_block(docs: dict[str, dict | None], sheets_dir: Path = SHEETS) -> dict:
    """The placement scores of the extractions [docs], by sheet. The deciding group alone sets
    `bar` (PIN-37). A share that could not be measured is None and misses."""
    per_sheet = {s: score_placement(load_key(s, sheets_dir), load_boxes(s, sheets_dir), doc)
                 for s, doc in docs.items()}
    groups = {g: {**c, "share": _ratio(c["inside"], c["matched"])}
              for g, c in _by_group(per_sheet).items()}
    share = groups.get("deciding", {}).get("share")
    return {"bar": "pass" if share is not None and share >= PLACEMENT_BAR else "miss",
            "barValue": PLACEMENT_BAR, **groups, "perSheet": per_sheet}


def score_unread(key: dict, doc: dict | None) -> dict:
    """How one sheet's reply treats the pages nobody can read, which [key] lists (A8). An
    entry's page is the page of its part. An entry with no part is on a bad page when the sheet
    has no good page; else its page is not known. `repliesRefused` is 1 when [doc] is None: the
    reply was refused, so the other counts do not show what it listed or wrote."""
    bad = {p["page"] for p in key.get("unread", [])}
    listed = {p.get("page") for p in (doc or {}).get("unread") or [] if isinstance(p, dict)}
    no_good_page = not any(key.get(f) for f in ENTRY_FIELDS)
    parts = _parts(doc)
    on_bad = no_page = 0
    for entry in (e for f in ENTRY_FIELDS for e in _records(doc, f)) if bad else ():
        part = _part_of(entry, parts)
        if part is None and not no_good_page:
            no_page += 1
        elif part is None or part.get("page") in bad:
            on_bad += 1
    return {"badPages": len(bad), "badPagesListed": len(bad & listed),
            "goodPagesListed": len(listed - bad), "entriesOnBadPages": on_bad,
            "entriesWithNoPage": no_page, "repliesRefused": int(doc is None)}


def unread_block(docs: dict[str, dict | None], sheets_dir: Path = SHEETS) -> dict:
    """The unread scores of the extractions [docs], by sheet. They set no bar (A8)."""
    per_sheet = {s: score_unread(load_key(s, sheets_dir), doc) for s, doc in docs.items()}
    return {**_by_group(per_sheet), "perSheet": per_sheet}


# ───────────── the judge's lines ─────────────

def _item_line(item: dict) -> str:
    extra = [f"{f}: {item[f]}" for f in ("from", "class") if f in item]
    extra += [f"{f}: {'・'.join(item[f])}" for f in ("on", "kun") if item.get(f)]
    tail = f" [{'; '.join(extra)}]" if extra else ""
    return (f"item ({item.get('kind')}): {item.get('surface')} ({item.get('kana')}) = "
            f"{item.get('en')}{tail}")


def _example_line(example: dict) -> str:
    line = f"example: {example.get('text')} = {example.get('en')}"
    for f in ("speaker", "from"):
        if f in example:
            line += f" [{f}: {example[f]}]"
    if "wrong" in example:
        line += f" [wrong: {plain_of(example['wrong'])}; why: {example.get('why', '')}]"
    return line


def _pattern_line(pattern: dict) -> str:
    keys = [pattern.get("key")] + list(pattern.get("keys") or [])
    return (f"pattern: {pattern.get('pattern')}: {pattern.get('explain')} "
            f"[key: {' / '.join(str(k) for k in keys)}]")


def _table_line(table: dict) -> str:
    cells = table.get("cells") or []
    marked = [f"{cells[m[0]][m[1]]} (row {m[0]}, column {m[1]})" for m in table.get("marked", [])
              if isinstance(m, list) and len(m) >= 2 and m[0] < len(cells)
              and m[1] < len(cells[m[0]])]
    head = " | ".join(cells[0]) if cells else ""
    return (f"table: {table.get('title', '(no title)')}, {len(cells)} rows, header {head}; "
            f"marked cells: {', '.join(marked) or 'none'}")


def judge_lines(doc: dict | None) -> list[str]:
    """One numbered line per record of [doc]: items, examples, patterns, then tables."""
    lines = ([_item_line(r) for r in _records(doc, "items")]
             + [_example_line(r) for r in _records(doc, "examples")]
             + [_pattern_line(r) for r in _records(doc, "patterns")]
             + [_table_line(r) for r in _records(doc, "tables")])
    return [f"{n}. {line}" for n, line in enumerate(lines, 1)]


# ───────────── recorded outputs ─────────────

def score_output(output: dict, key: dict) -> dict:
    return score_sheet(key, output.get("extraction"), output.get("verdicts"))


def load_outputs(sheets: list[str], sheets_dir: Path = SHEETS) -> dict[str, dict]:
    """The recorded output of each of [sheets]."""
    outputs = {}
    for sheet in sheets:
        path = sheets_dir / OUTPUTS_NAME / f"{sheet}.json"
        if not path.exists():
            raise EvalError(f"no recorded output for {sheet}")
        outputs[sheet] = _read_json(path)
    return outputs


def assess(outputs: dict[str, dict], sheets_dir: Path = SHEETS) -> dict:
    """Everything the outputs of a run score: `perSheet` counts, `numbers` by group, and the
    `placement` and `unread` blocks."""
    scores = {s: score_output(o, load_key(s, sheets_dir)) for s, o in outputs.items()}
    docs = {s: o.get("extraction") for s, o in outputs.items()}
    return {
        "perSheet": scores,
        "numbers": {g: pooled([c for s, c in scores.items() if group_of(s) == g])
                    for g in GROUPS if any(group_of(s) == g for s in scores)},
        "placement": placement_block(docs, sheets_dir),
        "unread": unread_block(docs, sheets_dir),
    }


def score_first(sheets_dir: Path = SHEETS) -> dict:
    """The held-out and tuning numbers that the recorded outputs of the 12 first sheets give,
    under the names the first report uses."""
    scores = {s: score_output(o, load_key(s, sheets_dir))
              for s, o in load_outputs(all_sheets(sheets_dir), sheets_dir).items()}
    return {"heldOut": pooled([c for s, c in scores.items() if s in HELD_OUT]),
            "tuning": pooled([c for s, c in scores.items() if s not in HELD_OUT])}


# ───────────── check ─────────────

# What a report must hold beside one field per group of GROUPS.
REPORT_FIELDS = ("runId", "bar", "barValues", "extractor", "judge", "placement", "unread",
                 "perSheet", "hashes", "spentUsd", "ranAt")
RECORD_FIELDS = ("runId", "hashes", "judge", "attempts", "answers")
# What a hand-edited or cut file can raise while it is scored.
_BROKEN = (EvalError, OSError, ValueError, TypeError, KeyError, AttributeError, IndexError)


def is_first_report(report_path: Path) -> bool:
    """True if the file is the first final report, byte for byte (PIN-28)."""
    return file_sha256(report_path) == FIRST_REPORT_SHA256


def covers_deciding(report) -> bool:
    """True if [report] scores the deciding group."""
    group = report.get("deciding") if isinstance(report, dict) else None
    return isinstance(group, dict) and sorted(group.get("sheets") or []) == sorted(DECIDING)


def _check_first(report: dict, sheets_dir: Path, ready: bool) -> list[str]:
    """Why the first report no longer holds, by the rules it was made under. It scored an older
    prompt, so the prompt's hash is not compared."""
    problems = []
    if ready:
        problems.append("kSheetUploadReady is true, but the first report does not cover the "
                        "deciding sheets")
    hashes, sheets = report["keySha256"], all_sheets(sheets_dir)
    problems += [f"the key of {s} differs from the key the report scored"
                 for s in sorted({*sheets, *hashes}) if s not in sheets
                 or hashes.get(s) != file_sha256(sheet_folder(s, sheets_dir) / KEY_FILE_NAME)]
    if sorted(report["heldOut"]["sheets"]) != sorted(HELD_OUT):
        problems.append("the report's held-out sheets are not the four of D19")
    if score_first(sheets_dir) != {g: report[g]["numbers"] for g in ("heldOut", "tuning")}:
        problems.append("the recorded outputs do not give the report's numbers")
    return problems


def _check_record(report: dict, outputs: dict, sheets_dir: Path) -> list[str]:
    """Why the run record beside the report does not show one answer per sheet, the answer the
    saved output holds (PIN-23, PIN-27)."""
    record = _read_json(sheets_dir / RUN_RECORD_NAME)
    missing = [f"{RUN_RECORD_NAME} has no {f!r}" for f in RECORD_FIELDS if f not in record]
    if missing:
        return missing
    problems = [f"the report and {RUN_RECORD_NAME} hold another {f!r}"
                for f in ("runId", "hashes", "judge") if report[f] != record[f]]
    answers: dict[str, list] = {}
    for answer in record["answers"]:
        answers.setdefault(answer["sheet"], []).append(answer["sha256"])
    problems += [f"{RUN_RECORD_NAME} holds an answer for {s}, which the run does not read"
                 for s in sorted(set(answers) - set(outputs))]
    for sheet, output in outputs.items():
        held = answers.get(sheet, [])
        if len(held) != 1:
            problems.append(f"{RUN_RECORD_NAME} holds {len(held)} answers for {sheet}, not one")
        elif output.get("runId") != report["runId"] or \
                _text_sha256(output["reply"]) != held[0]:
            problems.append(f"the saved output of {sheet} is not the answer of this run")
        if not record["attempts"].get(sheet):
            problems.append(f"{RUN_RECORD_NAME} counts no call for {sheet}")
    return problems


def _check_final(report: dict, sheets_dir: Path, prompt: Path, config: Path) -> list[str]:
    """Why a report other than the first one does not hold."""
    missing = [f"the report has no {f!r}" for f in (*GROUPS, *REPORT_FIELDS) if f not in report]
    if missing:
        return missing
    problems = [f"{name} differs from what the report scored" for name in
                _hash_gaps(bound_hashes(sheets_dir, prompt, config), report["hashes"])]
    if report["barValues"] != BAR:
        problems.append("the report's barValues are not the bar")
    sheets = sheets_for("final", sheets_dir)
    for group in GROUPS:
        if sorted(report[group]["sheets"]) != sorted(s for s in sheets if group_of(s) == group):
            problems.append(f"the report's {group} sheets are not the group's sheets")
    outputs = load_outputs(sheets, sheets_dir)
    problems += _check_record(report, outputs, sheets_dir)
    scored = assess(outputs, sheets_dir)
    if {g: report[g]["numbers"] for g in GROUPS} != scored["numbers"]:
        problems.append("the recorded outputs do not give the report's numbers")
    problems += [f"the recorded outputs do not give the report's {f} block"
                 for f in ("perSheet", "placement", "unread") if report[f] != scored[f]]
    return problems


def check(report_path: Path, sheets_dir: Path | None = None, material_step: Path = MATERIAL_STEP,
          prompt: Path = PROMPT, config: Path = CONFIG, require_repair: bool = False,
          require_final: bool = False) -> tuple[bool, list[str]]:
    """Whether the report at [report_path] passes (PIN-19, D20), with what `check` prints.
    The keys and recorded outputs sit beside the report unless [sheets_dir] names them.
    [require_repair] also needs a prompt other than the one the first report scored, and
    [require_final] a report that covers the deciding group."""
    report_path = Path(report_path)
    sheets_dir = Path(sheets_dir) if sheets_dir else report_path.parent
    try:
        report = _read_json(report_path)
    except (OSError, ValueError) as e:
        return False, [f"cannot read the report {report_path}: {e}"]
    if not isinstance(report, dict):
        return False, [f"the report {report_path} is not a JSON object"]
    first = is_first_report(report_path)
    ready = upload_ready(material_step)
    problems = []
    extractor, judge = report.get("extractor") or "", report.get("judge") or ""
    if not extractor or not judge or vendor(extractor) == vendor(judge):
        problems.append(f"the extractor {extractor!r} and the judge {judge!r} share a vendor")
    if extractor != extractor_model(config):
        problems.append(f"the report scores {extractor!r}, but config.js names "
                        f"{extractor_model(config)!r}")
    try:
        problems += _check_first(report, sheets_dir, ready) if first else \
            _check_final(report, sheets_dir, prompt, config)
    except _BROKEN as e:
        problems.append(f"the report and its saved outputs cannot be scored: "
                        f"{type(e).__name__}: {e}")
    group = report.get("heldOut" if first else "deciding")
    numbers = group.get("numbers") if isinstance(group, dict) else None
    ok, line = bar_outcome(report.get("bar"), numbers if isinstance(numbers, dict) else {}, ready)
    if not ok:
        problems.append(line)
    if require_repair and file_sha256(prompt) == FIRST_PROMPT_SHA256:
        problems.append("prompt.md is still the prompt the first report scored")
    if require_final and (first or not covers_deciding(report)):
        problems.append("the report does not cover the deciding sheets")
    if problems:
        return False, problems
    return True, [line, *(["REPAIR_OK"] if require_repair else []),
                  *(["FINAL_OK"] if require_final else [])]


# ───────────── the spend, the lock and the journal ─────────────

def _now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _write_json(path: Path, value, indent: int | None = 2) -> None:
    """Writes [value] in one step, so a stop leaves the old file or the new one."""
    path.parent.mkdir(parents=True, exist_ok=True)
    part = path.with_name(path.name + ".part")
    part.write_text(json.dumps(value, ensure_ascii=False, indent=indent) + "\n",
                    encoding="utf-8", newline="\n")
    os.replace(part, path)


class _Ledger:
    """The spend over every live run, kept in LEDGER, so the cap holds across runs. A call
    holds its estimate while it runs, so calls that run together stay under the cap too. The
    file counts the held estimates, so a killed run leaves its open calls counted as spent."""

    def __init__(self, path: Path, cap: float):
        self.path, self.cap = path, cap
        self.lock = threading.Lock()
        self.held = 0.0
        self.exists = path.exists()
        try:
            self.spent = float(_read_json(path)["spentUsd"]) if self.exists else 0.0
            # Each budget check is False for NaN, so a NaN would turn the cap off.
            if not math.isfinite(self.spent) or self.spent < 0:
                raise ValueError(f"spentUsd is {self.spent}")
        except (ValueError, TypeError, KeyError) as e:
            raise EvalError(f"cannot read the spend ledger {path}: {e}") from e

    def _need(self, estimate: float):
        if self.spent + self.held + estimate > self.cap:
            raise EvalError(f"the budget does not cover the next calls: ${self.spent:.2f} of "
                            f"${self.cap:.2f} is spent, and they may cost ${estimate:.2f}")

    def admit(self, reported: float, estimate: float):
        """Refuses a paid run that the ledger or the budget does not allow (PIN-20)."""
        if not self.exists:
            raise EvalError(f"no spend ledger at {self.path}: a paid run must know the earlier "
                            "spend")
        # The report rounds its spend, so the ledger is rounded the same way.
        if round(self.spent, NUMBER_PLACES) < reported:
            raise EvalError(f"the spend ledger {self.path} holds ${self.spent:.4f}, less than "
                            f"the ${reported:.4f} that the committed report records")
        self._need(estimate)

    def _save(self):
        _write_json(self.path, {"spentUsd": round(self.spent + self.held, 6)}, indent=None)

    def hold(self, estimate: float):
        with self.lock:
            self._need(estimate)
            self.held += estimate
            self._save()

    def settle(self, estimate: float, cost: float):
        with self.lock:
            self.held -= estimate
            self.spent += cost
            self._save()


@contextlib.contextmanager
def _paid_lock():
    """Holds the lock file beside the ledger, or refuses when another run holds it. The system
    frees the lock when the run ends, also after a crash, so nobody removes the file by hand."""
    path = LEDGER.with_name(LOCK_NAME)
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "a+b") as f:
        try:
            if os.name == "nt":
                import msvcrt
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as e:
            raise EvalError(f"another paid run holds {path}") from e
        try:
            yield
        finally:
            if os.name == "nt":
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)


class _Journal:
    """What a run did, one event per line, in the order it happened:
    {"event": "start", "runId", "hashes", "at"}, {"event": "call", "sheet", "at"} before each
    extractor call, {"event": "answer", "sheet", "reply", "costUsd", "at"} and
    {"event": "verdicts", "sheet", "judge", "lines", "verdicts", "missing"}.

    With a [path] each event is on disk before add() returns. With None (a practice run) it
    stays in memory. The events of a run are those after the last start."""

    def __init__(self, path: Path | None):
        self.path = path
        self.lock = threading.Lock()
        self.events: list[dict] = []
        if path and path.exists():
            try:
                lines = path.read_text(encoding="utf-8").split("\n")
                # Each event ends its line, so text after the last line end is a cut event.
                if lines.pop():
                    raise ValueError("the last line is cut")
                self.events = [json.loads(line) for line in lines]
            except ValueError as e:
                raise EvalError(f"the journal {path} is broken ({e}), so an answer may be lost. "
                                "The operator rules on it") from e

    def add(self, event: str, **fields):
        value = {"event": event, **fields, "at": _now()}
        with self.lock:
            if self.path:
                self.path.parent.mkdir(parents=True, exist_ok=True)
                with open(self.path, "a", encoding="utf-8", newline="\n") as f:
                    f.write(json.dumps(value) + "\n")
                    f.flush()
                    os.fsync(f.fileno())
            self.events.append(value)

    def _run(self) -> list[dict]:
        starts = [n for n, e in enumerate(self.events) if e["event"] == "start"]
        return self.events[starts[-1]:] if starts else []

    def of(self, event: str) -> list[dict]:
        """The run's events of one kind."""
        return [e for e in self._run() if e["event"] == event]

    def begin(self, hashes: dict):
        """Continues the run that the journal holds, or starts one. Each sheet is read once
        (PIN-23), so a run with an answer never restarts under other hashes."""
        started = self.of("start")
        if started and started[0]["hashes"] == hashes:
            return
        if self.of("answer"):
            gaps = ", ".join(_hash_gaps(hashes, started[0]["hashes"]))
            raise EvalError(f"the journal {self.path} holds answers that were read before a "
                            f"change of {gaps}. Each sheet is read once: undo the change, or "
                            "the operator rules")
        self.add("start", runId=uuid.uuid4().hex, hashes=hashes)

    def reply(self, sheet: str) -> str | None:
        """The one answer for [sheet], or None when no call answered yet."""
        found = [e["reply"] for e in self.of("answer") if e["sheet"] == sheet]
        if len(found) > 1:
            raise EvalError(f"the journal {self.path} holds {len(found)} answers for {sheet}")
        return found[0] if found else None

    def verdicts(self, sheet: str, lines: list[str]) -> dict | None:
        """The judge's saved verdicts on exactly these [lines], or None."""
        found = [e for e in self.of("verdicts") if e["sheet"] == sheet and e["lines"] == lines
                 and e["judge"] == JUDGE_MODEL]
        return found[-1] if found else None

    def record(self, sheets: list[str]) -> dict:
        """The run record that the repo keeps (RECORD_FIELDS)."""
        start, calls = self.of("start")[0], [e["sheet"] for e in self.of("call")]
        return {"runId": start["runId"], "startedAt": start["at"], "finishedAt": _now(),
                "judge": JUDGE_MODEL, "hashes": start["hashes"],
                "attempts": {s: calls.count(s) for s in sheets},
                "answers": [{"sheet": e["sheet"], "at": e["at"],
                             "sha256": _text_sha256(e["reply"])} for e in self.of("answer")]}


# ───────────── the model calls ─────────────

def _provider_key() -> str:
    if os.environ.get(OFFLINE_ENV) or "PYTEST_CURRENT_TEST" in os.environ or \
            "pytest" in sys.modules:
        raise EvalError("no test may make a paid call (PIN-22)")
    key = os.environ.get(KEY_ENV) or (KEY_FILE.read_text(encoding="utf-8").strip()
                                      if KEY_FILE.exists() else "")
    if not key:
        raise EvalError(f"no provider key: set {KEY_ENV} or write {KEY_FILE}")
    return key


def _http_client():
    """The live model client: it posts one request body and returns the reply object, or raises
    NoAnswer."""
    key = _provider_key()
    # Imported here only, so check, rescore and the tests never load them.
    import http.client
    import urllib.error
    import urllib.request

    def post(body: dict) -> dict:
        request = urllib.request.Request(
            PROVIDER_URL, data=json.dumps(body).encode("utf-8"), method="POST",
            headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=900) as res:
                return json.loads(res.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            try:
                detail = e.read()[:300]
            except (OSError, http.client.HTTPException):
                detail = b""
            # A gateway error can arrive after the model ran, so it may be billed.
            raise NoAnswer(f"HTTP {e.code}: {detail!r}", billed=e.code >= 500,
                           retry=e.code in (429, 500, 502, 503, 504)) from e
        except (OSError, http.client.HTTPException, ValueError, RecursionError) as e:
            raise NoAnswer(f"no full reply ({type(e).__name__})", billed=True) from e
    return post


def _ask(client, ledger: _Ledger, model: str, system: str, content: list, tokens: int,
         estimate: float, on_call=lambda: None, on_answer=lambda text, cost: None) -> str:
    """One answer of [model]. [on_call] runs before each call, and [on_answer] as soon as the
    answer arrives, before the ledger is written. A call with no answer runs again only when
    it may work now."""
    body = {"model": model, "max_tokens": tokens, "temperature": 0,
            "response_format": {"type": "json_object"}, "usage": {"include": True},
            "messages": [{"role": "system", "content": system},
                         {"role": "user", "content": content}]}
    for attempt in range(1, CALL_ATTEMPTS + 1):
        ledger.hold(estimate)
        on_call()
        try:
            reply = client(body)
            reply = reply if isinstance(reply, dict) else {}
            choices = reply.get("choices")
            choice = choices[0] if isinstance(choices, list) and choices else None
            message = choice.get("message") if isinstance(choice, dict) else None
            if not isinstance(message, dict):
                raise NoAnswer(f"a reply with no message: {str(reply.get('error'))[:300]}",
                               retry=True, billed=True)
        except NoAnswer as e:
            ledger.settle(estimate, estimate if e.billed else 0.0)
            if e.retry and attempt < CALL_ATTEMPTS:
                time.sleep(10 * attempt)
                continue
            raise EvalError(f"{model} gave no answer: {e}") from e
        text = message.get("content")
        # A half of a surrogate pair cannot be saved as UTF-8.
        text = text.encode("utf-8", "replace").decode("utf-8") if isinstance(text, str) else ""
        usage = reply.get("usage")
        cost = usage.get("cost") if isinstance(usage, dict) else None
        # A cost that is no amount, such as NaN or -1, counts as the estimate.
        known = (isinstance(cost, (int, float)) and not isinstance(cost, bool)
                 and math.isfinite(cost) and cost >= 0)
        cost = float(cost) if known else estimate
        on_answer(text, cost)
        ledger.settle(estimate, cost)
        return text
    raise AssertionError("unreachable")


def _page_parts(sheet: str, sheets_dir: Path) -> list[dict]:
    """The sheet's pages as extract.js sends them: the photo or scan when the sheet has one,
    else the PDF."""
    folder = sheet_folder(sheet, sheets_dir)
    png = folder / "sheet.png"
    if png.exists():
        data = base64.b64encode(png.read_bytes()).decode()
        return [{"type": "image_url", "image_url": {"url": f"data:image/png;base64,{data}"}}]
    data = base64.b64encode((folder / "sheet.pdf").read_bytes()).decode()
    return [{"type": "file", "file": {"filename": "sheet.pdf",
                                      "file_data": f"data:application/pdf;base64,{data}"}}]


# ───────────── the reply ─────────────

def _savable(value, depth: int = 0):
    """[value], parsed JSON, as _write_json can write it: half of a surrogate pair, which an
    escape can hold, reads as `?`. Raises ValueError past MAX_DEPTH."""
    if depth > MAX_DEPTH:
        raise ValueError("the reply is nested too deep")
    if isinstance(value, str):
        return value.encode("utf-8", "replace").decode("utf-8")
    if isinstance(value, list):
        return [_savable(v, depth + 1) for v in value]
    if isinstance(value, dict):
        return {_savable(k): _savable(v, depth + 1) for k, v in value.items()}
    return value


def _parse_reply(text: str):
    """The reply as JSON, a code fence allowed, as extract.js parses it; None if it is not JSON
    or is nested past MAX_DEPTH."""
    fenced = re.match(r"^```(?:json)?\s*([\s\S]*?)\s*```$", (text or "").strip())
    body = fenced.group(1) if fenced else (text or "").strip()
    try:
        return _savable(json.loads(body))
    except (ValueError, RecursionError):
        return None


def _stamp_ids(doc, sheet: str):
    """Each sheet record takes its id from the sheet, as extract.js's stampIds does."""
    if isinstance(doc, dict) and isinstance(doc.get("sheets"), list):
        many = len(doc["sheets"]) > 1
        for n, record in enumerate(doc["sheets"]):
            if isinstance(record, dict):
                record["id"] = f"{sheet}-{n + 1}" if many else sheet
    return doc


def _objects(value) -> list[dict]:
    return [v for v in value if isinstance(v, dict)] if isinstance(value, list) else []


def _stamp_pages(doc, pages: int):
    """The page repairs of extract.js's stampPages and stampUnread, for a sheet whose [pages]
    pages were all sent: on a sheet of one page every place is on page 1, each part id and pair
    key starts with its page number, a picture on a page that was not sent is dropped, and a
    reason that only the server may give reads as `unclear`. The function writes `pages` and
    each unread page's `source` itself, so the model's own are dropped here, never checked."""
    if not isinstance(doc, dict):
        return doc
    doc.pop("pages", None)
    sheets, unread = _objects(doc.get("sheets")), _objects(doc.get("unread"))

    def real(page):
        return 1 if pages == 1 else page

    def named(page, key):
        good = not isinstance(key, str) or not key.strip() or key.startswith(f"{page}-")
        return key if good else f"{page}-{key}"

    numbered = any(place.get("page") == 1 for place in
                   [p for s in sheets for p in _objects(s.get("parts"))] + unread)
    for sheet in sheets:
        parts: dict[str, dict] = {}
        for part in _objects(sheet.get("parts")):
            part["page"] = real(part.get("page"))
            pid = part.get("id")
            if not isinstance(pid, str):
                continue
            # A repeated id gets the first part's new id, so lean.errors() still refuses it.
            if pid in parts:
                part["id"] = parts[pid]["id"]
                continue
            parts[pid] = part
            part["id"] = named(part["page"], pid)
            if isinstance(part.get("pair"), list):
                part["pair"] = [named(part["page"], key) for key in part["pair"]]
        for entry in (e for f in ENTRY_FIELDS for e in _objects(sheet.get(f))):
            part = _part_of(entry, parts)
            if part:
                entry["part"] = part["id"]
                if "pairKey" in entry:
                    entry["pairKey"] = named(part["page"], entry["pairKey"])
            if isinstance(entry.get("picture"), dict):
                entry["picture"]["page"] = real(entry["picture"].get("page"))
                if entry["picture"]["page"] not in range(1, pages + 1):
                    del entry["picture"]
    for page in unread:
        page.pop("source", None)
        if not numbered:
            page["page"] = real(page.get("page"))
        if page.get("reason") in lean.UNREAD_REASONS and page["reason"] not in MODEL_REASONS:
            page["reason"] = "unclear"
    return doc


def read_reply(text: str, sheet: str, pages: int) -> tuple[dict | None, list[str]]:
    """The reply [text] for [sheet] as the lean file the function would save, but for the page
    sources that the function adds, with no errors, or None with why it is refused. The repairs
    and the order of the checks are extract.js's."""
    doc = _stamp_pages(_stamp_ids(_parse_reply(text), sheet), pages)
    if doc is None:
        return None, ["the reply is not JSON, or is nested too deep"]
    errors = lean.errors(doc)
    if not errors:
        places = [("a part", p["page"]) for p in _records(doc, "parts")] + \
            [("'unread'", p["page"]) for p in doc.get("unread", [])]
        errors = [f"{name} names page {page}, which the model did not get"
                  for name, page in places if page > pages]
    return (None, errors[:20]) if errors else (doc, [])


def _judge(ask, sheet: str, lines: list[str]) -> tuple[list[dict], list[str]]:
    """One verdict per judge line, from [ask], the judge call. A reply that is not JSON or
    holds a verdict count other than the line count is asked again once, then raises, so
    an unjudged record never leaves the judgeWrong denominator."""
    for _ in range(2):
        judged = _parse_reply(ask())
        judged = judged if isinstance(judged, dict) else {}
        verdicts, missing = _objects(judged.get("verdicts")), judged.get("missing")
        if len(verdicts) == len(lines):
            return ([{"n": v.get("n"), "verdict": v.get("verdict"), "why": v.get("why", "")}
                     for v in verdicts],
                    [m for m in missing if isinstance(m, str)] if isinstance(missing, list)
                    else [])
    raise EvalError(f"the judge gave {sheet} {len(verdicts)} verdicts for {len(lines)} lines")


# ───────────── run ─────────────

def _committed_report(sheets_dir: Path) -> dict:
    """The report in place when a paid run starts. The run reads the earlier spend from it."""
    path = sheets_dir / REPORT_NAME
    try:
        report = _read_json(path)
        float(report["spentUsd"])
        return report
    except (OSError, ValueError, TypeError, KeyError) as e:
        raise EvalError(f"cannot read the committed report {path}: restore it with git") from e


def run(mode: str, sheets_dir: Path = SHEETS, workers: int = 4, client=None) -> dict:
    """Reads and judges the sheets of [mode]. Returns their `outputs`, what assess() scores,
    the `extractor`, the run's `record` and the total `spent`. [client] posts a request body
    and returns the reply, or raises NoAnswer; the live client when None.

    A final run keeps its journal on disk and makes only the calls that the journal misses.
    When it misses none, the run needs no key, no ledger and no budget."""
    from concurrent.futures import ThreadPoolExecutor

    reported = float(_committed_report(sheets_dir)["spentUsd"])
    sheets = sheets_for(mode, sheets_dir)
    extractor, max_tokens = extractor_model(), max_output_tokens()
    prompt_text = PROMPT.read_text(encoding="utf-8")
    if not prompt_text.strip():
        raise EvalError(f"{PROMPT} is empty")
    final = mode == "final"
    journal = _Journal(LEDGER.with_name(JOURNAL_NAME) if final else None)
    # A practice run reads no hidden key, not even for its hash (PIN-24).
    journal.begin(bound_hashes(sheets_dir) if final else {})
    run_id = journal.of("start")[0]["runId"]

    def judged(sheet: str) -> dict | None:
        """The output of an answered sheet, its verdicts None while the judge is due. None when
        the sheet has no answer."""
        text = journal.reply(sheet)
        if text is None:
            return None
        doc, errors = read_reply(text, sheet, page_count(sheet_folder(sheet, sheets_dir)))
        lines = judge_lines(doc)
        saved = journal.verdicts(sheet, lines) if lines else {"verdicts": [], "missing": []}
        return {"sheet": sheet, "runId": run_id, "extraction": doc, "errors": errors,
                "lines": lines, "verdicts": saved and saved["verdicts"],
                "missing": saved and saved["missing"], "reply": text}

    due = 0.0
    for sheet in sheets:
        output = judged(sheet)
        due += (READ_COST_USD if output is None else 0.0) + \
            (JUDGE_COST_USD if output is None or output["verdicts"] is None else 0.0)
    ledger = _Ledger(LEDGER, SPEND_CAP_USD)
    if due:
        ledger.admit(reported, due)
        client = client or _http_client()

    def one(sheet: str) -> dict:
        parts = _page_parts(sheet, sheets_dir)
        if journal.reply(sheet) is None:
            _ask(client, ledger, extractor, system_message(prompt_text),
                 [{"type": "text", "text": "Extract this sheet as one lean file."}, *parts],
                 max_tokens, READ_COST_USD, on_call=lambda: journal.add("call", sheet=sheet),
                 on_answer=lambda text, cost: journal.add("answer", sheet=sheet, reply=text,
                                                          costUsd=cost))
        output = judged(sheet)
        if output["verdicts"] is None:
            lines = output["lines"]
            output["verdicts"], output["missing"] = _judge(
                lambda: _ask(client, ledger, JUDGE_MODEL, JUDGE_PROMPT,
                             [{"type": "text", "text": "\n".join(lines)}, *parts],
                             JUDGE_MAX_TOKENS, JUDGE_COST_USD), sheet, lines)
            journal.add("verdicts", sheet=sheet, judge=JUDGE_MODEL, lines=lines,
                        verdicts=output["verdicts"], missing=output["missing"])
        return output

    outputs, stops = {}, []
    with ThreadPoolExecutor(max_workers=workers) as pool:
        waiting = {sheet: pool.submit(one, sheet) for sheet in sheets}
        for sheet, future in waiting.items():
            try:
                outputs[sheet] = future.result()
            except EvalError as e:
                stops.append(f"{sheet}: {e}")
            except BaseException:
                pool.shutdown(wait=False, cancel_futures=True)
                raise
    if stops:
        again = ". Run the same command again: it makes only the missing calls" if final else ""
        raise EvalError("the run is not complete\n" + "\n".join(stops) + again)
    return {"outputs": outputs, **assess(outputs, sheets_dir), "extractor": extractor,
            "record": journal.record(sheets), "spent": max(ledger.spent, reported)}


def _report(scored: dict, record: dict, extractor: str, spent: float, ran_at: str) -> dict:
    """The report of a final run, from what assess() gives and the run record."""
    return {
        "plan": "docs/plans/2027-01-01-sheet-upload-flow.md, Task 2.2, PIN-8, PIN-16",
        "runId": record["runId"],
        "bar": "pass" if meets_bar(scored["numbers"]["deciding"]) else "miss",
        "barValues": BAR,
        "extractor": extractor,
        "judge": record["judge"],
        **{g: {"sheets": sorted(s for s in scored["perSheet"] if group_of(s) == g),
               "numbers": scored["numbers"][g]} for g in GROUPS},
        "placement": scored["placement"],
        "unread": scored["unread"],
        "perSheet": scored["perSheet"],
        "prompt": PROMPT.relative_to(REPO).as_posix(),
        "hashes": record["hashes"],
        "spentUsd": round(spent, NUMBER_PLACES),
        "ranAt": ran_at,
    }


def write_final(result: dict, sheets_dir: Path = SHEETS) -> dict:
    """Writes a final run into the repo: the outputs, the run record, then the report, so the
    old report stays in place until the rest is written. Returns the report."""
    record = result["record"]
    for sheet, output in result["outputs"].items():
        _write_json(sheets_dir / OUTPUTS_NAME / f"{sheet}.json", output)
    _write_json(sheets_dir / RUN_RECORD_NAME, record)
    report = _report(result, record, result["extractor"], result["spent"], record["finishedAt"])
    _write_json(sheets_dir / REPORT_NAME, report)
    return report


def rescore(sheets_dir: Path = SHEETS) -> dict:
    """Scores the saved outputs of the final run again with today's code, and writes them and
    the report. No model call: the saved replies and verdicts stand. Returns the report."""
    report = _committed_report(sheets_dir)
    if not covers_deciding(report):
        raise EvalError("the report is not one of the final run: there is nothing to rescore")
    record = _read_json(sheets_dir / RUN_RECORD_NAME)
    gaps = _hash_gaps(bound_hashes(sheets_dir), record["hashes"])
    if gaps:
        raise EvalError(f"the saved outputs do not count: {', '.join(gaps)} changed since")
    outputs = load_outputs(sheets_for("final", sheets_dir), sheets_dir)
    problems = _check_record(report, outputs, sheets_dir)
    if problems:
        raise EvalError("; ".join(problems))
    for sheet, output in outputs.items():
        doc, errors = read_reply(output["reply"], sheet,
                                 page_count(sheet_folder(sheet, sheets_dir)))
        if judge_lines(doc) != output["lines"]:
            raise EvalError(f"{sheet} now gives other records than the judge read, so its "
                            "verdicts do not fit. The operator rules on it")
        output["extraction"], output["errors"] = doc, errors
    scored = assess(outputs, sheets_dir)
    return write_final({**scored, "outputs": outputs, "record": record,
                        "extractor": report["extractor"], "spent": report["spentUsd"]},
                       sheets_dir)


def _misses(sheet: str, output: dict, sheets_dir: Path) -> list[str]:
    """What a tuning run prints for one sheet: what it missed, what it added, what it placed
    outside its part, and the judge's wrong verdicts. Never called for a hidden sheet."""
    key = load_key(sheet, sheets_dir)
    doc = output.get("extraction")
    got = _records(doc, "items")
    lines = [f"  errors: {output['errors'][:5]}"] if output.get("errors") else []
    missed = [k for k in key.get("items", [])
              if not any(_same_surface(k, g) or _same_kana(k, g) for g in got)]
    extra = [g for g in got if not any(_same_surface(k, g) or _same_kana(k, g)
                                       for k in key.get("items", []))]
    lines += [f"  missed item: {k['surface']} ({k['kana']}) {k['en']}" for k in missed]
    lines += [f"  extra item: {g.get('surface')} ({g.get('kana')}) {g.get('en')}" for g in extra]
    gex = _records(doc, "examples")
    lines += [f"  missed example: {plain_of(k['text'])}" for k in key.get("examples", [])
              if not any(_same_text(k, g) for g in gex)]
    lines += [f"  extra example: {plain_of(g.get('text', ''))}" for g in gex
              if not any(_same_text(k, g) for k in key.get("examples", []))]
    gt = _records(doc, "tables")
    for t in gt:
        lines.append(f"  table: labels {_labels(t, 'labelRows')}x{_labels(t, 'labelCols')} "
                     f"marks {sorted(_marks(t))}")
    for t in key.get("tables", []):
        lines.append(f"  key table: labels {_labels(t, 'labelRows')}x"
                     f"{_labels(t, 'labelCols')} marks {sorted(_marks(t))}")
    for p in _records(doc, "parts"):
        lines.append(f"  part {p.get('id')}: page {p.get('page')} box {p.get('box')} "
                     f"{p.get('name')}")
    lines += [f"  outside its part: {kind} {true['entry']}, page {true['page']} {true['box']}"
              for kind, true, inside in placements(key, load_boxes(sheet, sheets_dir), doc)
              if not inside]
    by_n = dict(enumerate(output.get("lines", []), 1))
    lines += [f"  judge wrong: {by_n.get(v.get('n'), v.get('n'))}: {v.get('why')}"
              for v in output.get("verdicts", []) if v.get("verdict") == "wrong"]
    lines += [f"  judge missing: {m}" for m in output.get("missing", [])]
    return lines


def _print_tune(result: dict, sheets_dir: Path) -> None:
    for sheet, output in result["outputs"].items():
        print(f"{sheet}: {json.dumps(result['perSheet'][sheet])}")
        print(f"  placement: {json.dumps(result['placement']['perSheet'][sheet])}")
        print(f"  unread: {json.dumps(result['unread']['perSheet'][sheet])}")
        for line in _misses(sheet, output, sheets_dir):
            print(line)
    print(f"practice: {json.dumps(result['numbers']['practice'])}")
    print(f"practice placement: {json.dumps(result['placement']['practice'])}")
    print(f"practice unread: {json.dumps(result['unread']['practice'])}")


def _print_report(report: dict) -> None:
    print(json.dumps({"bar": report["bar"], **{g: report[g]["numbers"] for g in GROUPS},
                      **{f: {k: v for k, v in report[f].items() if k != "perSheet"}
                         for f in ("placement", "unread")}}, indent=2))


def _run_command(args, sheets_dir: Path) -> None:
    """`run`, under the lock. A final run refuses only when the report in place already covers
    the deciding group, and replaces that report at the end."""
    if args.final and not args.confirm_paid_run:
        raise EvalError("the final run is paid and reads each sheet once: add --confirm-paid-run")
    with _paid_lock():
        if args.final and covers_deciding(_committed_report(sheets_dir)):
            raise EvalError(f"{sheets_dir / REPORT_NAME} already covers the deciding sheets: the "
                            "final run runs once (PIN-8)")
        result = run("final" if args.final else "tune", sheets_dir)
        if args.final:
            _print_report(write_final(result, sheets_dir))
        else:
            stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
            _write_json(LEDGER.with_name(TUNE_NAME) / f"{stamp}.json", result)
            _print_tune(result, sheets_dir)
    print(f"spent so far: ${result['spent']:.2f} of ${SPEND_CAP_USD:.2f}")


def main(argv: list[str] | None = None, sheets_dir: Path = SHEETS) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    run_p = sub.add_parser("run", help="extract and judge live")
    which = run_p.add_mutually_exclusive_group(required=True)
    which.add_argument("--tune", action="store_true", help="the practice sheets")
    which.add_argument("--final", action="store_true",
                       help="the 16 sheets, each read once; writes the report")
    run_p.add_argument("--confirm-paid-run", action="store_true",
                       help="needed with --final: yes, make the one paid final run")
    sub.add_parser("rescore", help="score the final run's saved outputs again, offline")
    check_p = sub.add_parser("check", help="check a committed report")
    check_p.add_argument("report", type=Path)
    check_p.add_argument("--require-repair", action="store_true",
                         help="also fail while prompt.md is the prompt the first report scored")
    check_p.add_argument("--require-final", action="store_true",
                         help="also fail while the report does not cover the deciding sheets")
    args = parser.parse_args(argv)

    if args.command == "check":
        ok, lines = check(args.report, require_repair=args.require_repair,
                          require_final=args.require_final)
        for line in lines:
            print(line)
        return 0 if ok else 1
    try:
        if args.command == "rescore":
            _print_report(rescore(sheets_dir))
        else:
            _run_command(args, sheets_dir)
    except EvalError as e:
        print(e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
