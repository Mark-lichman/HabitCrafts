"""The sheet extraction eval: score the extraction prompt against the 12 answer keys (plan
2026-12-16-sheet-upload-and-extraction, Task 16, D2, D17 to D20, PIN-18, PIN-19, PIN-20,
End state 14).

    python sheet_eval.py run --tune      the eight tuning sheets; prints, writes nothing here
    python sheet_eval.py run --final     all 12 once; writes eval_report.json and eval_outputs/
    python sheet_eval.py check REPORT    exit 0 on a pass, or on a recorded miss while upload
                                         stays off

The test set sits in tests/fixtures/sheets/ (D18): one folder per sheet with its pages and its
answer key, `gold.json`. A key is one lean sheet record, and validation and scoring wrap it as
{"sheets": [key]}. Four sheets are held out, one per family (HELD_OUT). Tuning never reads
their keys or results: `run --tune` scores only the other eight.

`run` asks the extractor that firebase/sheet_functions/config.js names, with the system
message extract.js sends (prompt.md, then the lean contract), and the sheet's pages as
extract.js sends them. A reply that is not a valid lean file scores as nothing found, because
the function would fail it. A judge from another vendor (JUDGE_MODEL) then grades each record
against the pages, by the D19 rules (JUDGE_PROMPT). The run reads the provider key from
OPENROUTER_API_KEY or ~/.secrets/openrouter.key, and stops before a call once the spend
ledger reaches SPEND_CAP_USD.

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

The bar (D19) holds on the held-out numbers: item recall 0.85, item precision 0.90, judge
wrong at most 0.05 and marked cells 0.90. `check` fails when the report misses the bar
without saying so, when the two model ids share a vendor (the part before `/`), when the
extractor is not the one config.js names, when the prompt or a key differs from the hash the
report holds, or when the recorded outputs no longer give the report's numbers. A recorded
miss (`"bar": "miss"`) passes only while kSheetUploadReady is false, and prints
`MISS: upload stays off` (D20).

This file imports its model client only inside `run`, so `check` and the tests need only
requirements-test.txt.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import sys
import threading
import time
import unicodedata
from datetime import datetime, timezone
from pathlib import Path

import lean
from ruby import plain_of

JP = Path(__file__).resolve().parent
REPO = JP.parents[1]
SHEETS = JP / "tests" / "fixtures" / "sheets"
KEY_FILE_NAME = "gold.json"
REPORT_NAME = "eval_report.json"
OUTPUTS_NAME = "eval_outputs"
FUNCTIONS = REPO / "firebase" / "sheet_functions"
PROMPT = FUNCTIONS / "prompt.md"
CONFIG = FUNCTIONS / "config.js"
MATERIAL_STEP = REPO / "lib" / "quiet_room" / "onboarding" / "material_step.dart"

# One sheet per family, never read while tuning (D19).
HELD_OUT = ("tutor-02-class-handout", "jlpt-02-counters", "talk-03-jikoshoukai",
            "gram-03-adjectives-blog")

# The judge: an OpenRouter model id from another vendor than the extractor (D19).
JUDGE_MODEL = "openai/gpt-6.1-sol"
PROVIDER_URL = "https://openrouter.ai/api/v1/chat/completions"
KEY_ENV = "OPENROUTER_API_KEY"
KEY_FILE = Path.home() / ".secrets" / "openrouter.key"
# The live run's spend cap, over every run the ledger records (D19).
SPEND_CAP_USD = 10.0
LEDGER = Path(os.environ.get("SHEET_EVAL_LEDGER",
                             Path.home() / ".cache" / "sheet_eval" / "spend.json"))
# Tuning output stays out of the repo.
TUNE_OUT = Path.home() / ".cache" / "sheet_eval" / "tune"
JUDGE_MAX_TOKENS = 8000

# The release bar (D19). judgeWrong is a ceiling; the rest are floors.
BAR = {"itemRecall": 0.85, "itemPrecision": 0.90, "judgeWrong": 0.05, "markedCells": 0.90}
CEILINGS = ("judgeWrong",)
NUMBER_PLACES = 4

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


# ───────────── the test set ─────────────

def all_sheets(sheets_dir: Path = SHEETS) -> list[str]:
    """Every sheet of the test set: the folders that hold an answer key."""
    return sorted(p.name for p in sheets_dir.iterdir()
                  if p.is_dir() and (p / KEY_FILE_NAME).exists())


def sheets_for(mode: str, sheets_dir: Path = SHEETS) -> list[str]:
    """The sheets a run scores: `tune` never names a held-out sheet; `final` names all."""
    sheets = all_sheets(sheets_dir)
    if mode == "tune":
        return [s for s in sheets if s not in HELD_OUT]
    if mode == "final":
        return sheets
    raise EvalError(f"no run mode {mode!r}")


def load_key(sheet: str, sheets_dir: Path = SHEETS) -> dict:
    return json.loads((sheets_dir / sheet / KEY_FILE_NAME).read_text(encoding="utf-8"))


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


def _pairs(keys: list, gots: list, tests) -> int:
    """How many of [keys] match one of [gots] each, one to one. [tests] run in order: a pair
    the first test finds is never broken by a later one."""
    used_k: set[int] = set()
    used_g: set[int] = set()
    for test in tests:
        for i, k in enumerate(keys):
            if i in used_k:
                continue
            for j, g in enumerate(gots):
                if j not in used_g and test(k, g):
                    used_k.add(i)
                    used_g.add(j)
                    break
    return len(used_k)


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


def _mark_counts(key_tables: list, got_tables: list) -> dict:
    used: set[int] = set()
    matched = 0
    for kt in key_tables:
        best, score = None, 0
        for j, gt in enumerate(got_tables):
            if j in used:
                continue
            agree = _agreement(kt, gt)
            if agree > score:
                best, score = j, agree
        if best is not None:
            used.add(best)
            matched += len(_marks(kt) & _marks(got_tables[best]))
    return {"key": sum(len(_marks(t)) for t in key_tables),
            "got": sum(len(_marks(t)) for t in got_tables),
            "matched": matched}


def _records(doc: dict | None, field: str) -> list[dict]:
    """[field]'s records over every sheet record of [doc], in order."""
    if not isinstance(doc, dict) or not isinstance(doc.get("sheets"), list):
        return []
    return [r for s in doc["sheets"] if isinstance(s, dict)
            for r in (s.get(field) or []) if isinstance(r, dict)]


def _counts(keys: list, gots: list, tests) -> dict:
    return {"key": len(keys), "got": len(gots), "matched": _pairs(keys, gots, tests)}


def score_sheet(key: dict, doc: dict | None, verdicts: list[dict] | None = None) -> dict:
    """The counts of one sheet: its key record [key] against the extracted lean file [doc]
    (None when the extraction failed), and the judge's [verdicts] on it."""
    verdicts = verdicts or []
    return {
        "items": _counts(key.get("items", []), _records(doc, "items"),
                         (_same_surface, _same_kana)),
        "examples": _counts(key.get("examples", []), _records(doc, "examples"), (_same_text,)),
        "patterns": _counts(key.get("patterns", []), _records(doc, "patterns"), (_same_key,)),
        "marks": _mark_counts(key.get("tables", []), _records(doc, "tables")),
        "judge": {"judged": len(verdicts),
                  "wrong": sum(v.get("verdict") == "wrong" for v in verdicts),
                  "unsure": sum(v.get("verdict") == "unsure" for v in verdicts)},
    }


def _ratio(num: int, den: int) -> float | None:
    return round(num / den, NUMBER_PLACES) if den else None


def pooled(scores: list[dict]) -> dict:
    """The numbers of a set of sheets, each pooled over the set's counts."""
    total = {f: {k: sum(s[f][k] for s in scores) for k in scores[0][f]} if scores else {}
             for f in ("items", "examples", "patterns", "marks", "judge")}
    if not scores:
        return {f: None for f in ("itemRecall", "itemPrecision", "judgeWrong", "markedCells",
                                  "exampleRecall", "examplePrecision", "patternRecall",
                                  "patternPrecision")}
    i, e, p, m, j = (total[f] for f in ("items", "examples", "patterns", "marks", "judge"))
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
    """Whether a report that records [recorded] for the held-out [numbers] passes `check`
    while kSheetUploadReady is [upload_ready] (D20), and the line `check` prints."""
    actual = "pass" if meets_bar(numbers) else "miss"
    if recorded not in ("pass", "miss"):
        return False, f"the report's bar is {recorded!r}, not 'pass' or 'miss'"
    if recorded != actual:
        return False, f"the report's bar says {recorded} but the held-out numbers {actual} it"
    if actual == "pass":
        return True, "PASS"
    if upload_ready:
        return False, "the report records a miss but kSheetUploadReady is true"
    return True, "MISS: upload stays off"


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


def _set_numbers(scores: dict[str, dict]) -> dict:
    return {
        "heldOut": pooled([s for name, s in scores.items() if name in HELD_OUT]),
        "tuning": pooled([s for name, s in scores.items() if name not in HELD_OUT]),
    }


def score_recorded(sheets_dir: Path = SHEETS) -> dict:
    """The held-out and tuning numbers the recorded outputs of the final run give."""
    outputs = sheets_dir / OUTPUTS_NAME
    scores = {}
    for sheet in all_sheets(sheets_dir):
        path = outputs / f"{sheet}.json"
        if not path.exists():
            raise EvalError(f"no recorded output for {sheet}")
        output = json.loads(path.read_text(encoding="utf-8"))
        scores[sheet] = score_output(output, load_key(sheet, sheets_dir))
    return _set_numbers(scores)


# ───────────── check ─────────────

def check(report_path: Path, sheets_dir: Path | None = None, material_step: Path = MATERIAL_STEP,
          prompt: Path = PROMPT, config: Path = CONFIG) -> tuple[bool, list[str]]:
    """Whether the report at [report_path] passes (PIN-19, D20), with what `check` prints.
    The keys and recorded outputs sit beside the report unless [sheets_dir] names them."""
    report_path = Path(report_path)
    sheets_dir = Path(sheets_dir) if sheets_dir else report_path.parent
    try:
        report = json.loads(report_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        return False, [f"cannot read the report {report_path}: {e}"]
    problems = []
    extractor, judge = report.get("extractor", ""), report.get("judge", "")
    if not extractor or not judge or vendor(extractor) == vendor(judge):
        problems.append(f"the extractor {extractor!r} and the judge {judge!r} share a vendor")
    if extractor != extractor_model(config):
        problems.append(f"the report scores {extractor!r}, but config.js names "
                        f"{extractor_model(config)!r}")
    if report.get("promptSha256") != file_sha256(prompt):
        problems.append("prompt.md differs from the prompt the report scored")
    hashes = report.get("keySha256") or {}
    sheets = all_sheets(sheets_dir)
    for sheet in sheets:
        if hashes.get(sheet) != file_sha256(sheets_dir / sheet / KEY_FILE_NAME):
            problems.append(f"the key of {sheet} differs from the key the report scored")
    for sheet in sorted(set(hashes) - set(sheets)):
        problems.append(f"the report scored {sheet}, which has no key")
    held = (report.get("heldOut") or {})
    if sorted(held.get("sheets") or []) != sorted(HELD_OUT):
        problems.append("the report's held-out sheets are not the four of D19")
    numbers = held.get("numbers") or {}
    try:
        rescored = score_recorded(sheets_dir)
        if rescored["heldOut"] != numbers or \
                rescored["tuning"] != (report.get("tuning") or {}).get("numbers"):
            problems.append("the recorded outputs do not give the report's numbers")
    except (EvalError, OSError, json.JSONDecodeError) as e:
        problems.append(f"the recorded outputs cannot be scored: {e}")
    ok, line = bar_outcome(report.get("bar"), numbers, upload_ready(material_step))
    if not ok:
        problems.append(line)
    if problems:
        return False, problems
    return True, [line]


# ───────────── run ─────────────

class _Ledger:
    """The spend over every live run, kept in LEDGER, so the cap holds across runs."""

    def __init__(self, path: Path, cap: float):
        self.path, self.cap = path, cap
        self.lock = threading.Lock()
        self.spent = json.loads(path.read_text(encoding="utf-8"))["spentUsd"] \
            if path.exists() else 0.0

    def check(self):
        with self.lock:
            if self.spent >= self.cap:
                raise EvalError(f"the spend cap ${self.cap:.2f} is reached "
                                f"(${self.spent:.2f} spent)")

    def add(self, cost: float):
        with self.lock:
            self.spent += cost
            self.path.parent.mkdir(parents=True, exist_ok=True)
            self.path.write_text(json.dumps({"spentUsd": round(self.spent, 6)}),
                                 encoding="utf-8")


def _provider_key() -> str:
    key = os.environ.get(KEY_ENV) or (KEY_FILE.read_text(encoding="utf-8").strip()
                                      if KEY_FILE.exists() else "")
    if not key:
        raise EvalError(f"no provider key: set {KEY_ENV} or write {KEY_FILE}")
    return key


def _page_parts(sheet: str, sheets_dir: Path) -> list[dict]:
    """The sheet's pages as extract.js sends them: the photo or scan when the sheet has one,
    else the PDF."""
    folder = sheets_dir / sheet
    png = folder / "sheet.png"
    if png.exists():
        data = base64.b64encode(png.read_bytes()).decode()
        return [{"type": "image_url", "image_url": {"url": f"data:image/png;base64,{data}"}}]
    data = base64.b64encode((folder / "sheet.pdf").read_bytes()).decode()
    return [{"type": "file", "file": {"filename": "sheet.pdf",
                                      "file_data": f"data:application/pdf;base64,{data}"}}]


def _parse_reply(text: str):
    """The reply as JSON, a code fence allowed, as extract.js parses it; None if not JSON."""
    fenced = re.match(r"^```(?:json)?\s*([\s\S]*?)\s*```$", (text or "").strip())
    body = fenced.group(1) if fenced else (text or "").strip()
    try:
        return json.loads(body)
    except json.JSONDecodeError:
        return None


def _stamp_ids(doc, sheet: str):
    """Each sheet record takes its id from the sheet, as extract.js's stampIds does."""
    if isinstance(doc, dict) and isinstance(doc.get("sheets"), list):
        many = len(doc["sheets"]) > 1
        for n, record in enumerate(doc["sheets"]):
            if isinstance(record, dict):
                record["id"] = f"{sheet}-{n + 1}" if many else sheet
    return doc


def _judge(ask, sheet: str, lines: list[str]) -> tuple[list[dict], list[str]]:
    """One verdict per judge line, from [ask], the judge call. A reply that is not JSON or
    holds a verdict count other than the line count is asked again once, then raises, so
    an unjudged record never leaves the judgeWrong denominator."""
    for _ in range(2):
        judged = _parse_reply(ask())
        judged = judged if isinstance(judged, dict) else {}
        verdicts = [v for v in judged.get("verdicts") or [] if isinstance(v, dict)]
        if len(verdicts) == len(lines):
            return ([{"n": v.get("n"), "verdict": v.get("verdict"), "why": v.get("why", "")}
                     for v in verdicts],
                    [m for m in judged.get("missing") or [] if isinstance(m, str)])
    raise EvalError(f"the judge gave {sheet} {len(verdicts)} verdicts for {len(lines)} lines")


def run(mode: str, sheets_dir: Path = SHEETS, workers: int = 4) -> dict:
    """Extracts and judges the sheets of [mode] live. Returns their outputs and numbers."""
    # The model client: imported here only, so check and the tests never load it.
    import urllib.error
    import urllib.request
    from concurrent.futures import ThreadPoolExecutor

    key = _provider_key()
    ledger = _Ledger(LEDGER, SPEND_CAP_USD)
    extractor = extractor_model()
    prompt_text = PROMPT.read_text(encoding="utf-8")
    if not prompt_text.strip():
        raise EvalError(f"{PROMPT} is empty")
    max_tokens = int(re.search(r"MAX_OUTPUT_TOKENS:\s*([\d_]+)",
                               CONFIG.read_text(encoding="utf-8")).group(1).replace("_", ""))

    def call(model: str, system: str, content: list, tokens: int) -> str:
        body = {"model": model, "max_tokens": tokens, "temperature": 0,
                "response_format": {"type": "json_object"}, "usage": {"include": True},
                "messages": [{"role": "system", "content": system},
                             {"role": "user", "content": content}]}
        for attempt in range(4):
            ledger.check()
            request = urllib.request.Request(
                PROVIDER_URL, data=json.dumps(body).encode("utf-8"), method="POST",
                headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"})
            try:
                with urllib.request.urlopen(request, timeout=900) as res:
                    reply = json.loads(res.read().decode("utf-8"))
            except urllib.error.HTTPError as e:
                if e.code in (429, 500, 502, 503, 504) and attempt < 3:
                    time.sleep(10 * (attempt + 1))
                    continue
                raise EvalError(f"{model} returned HTTP {e.code}: {e.read()[:300]!r}") from e
            ledger.add(float((reply.get("usage") or {}).get("cost") or 0))
            message = ((reply.get("choices") or [{}])[0].get("message") or {})
            return message.get("content") or ""
        raise EvalError(f"{model} kept failing")

    def one(sheet: str) -> dict:
        parts = _page_parts(sheet, sheets_dir)
        content = [{"type": "text", "text": "Extract this sheet as one lean file."}, *parts]
        text = call(extractor, system_message(prompt_text), content, max_tokens)
        doc = _stamp_ids(_parse_reply(text), sheet)
        errors = ["the reply is not JSON"] if doc is None else lean.errors(doc)
        output = {"sheet": sheet, "extraction": None if errors else doc, "errors": errors[:20],
                  "verdicts": [], "missing": []}
        if errors:
            output["reply"] = text
            return output
        lines = judge_lines(doc)
        if lines:
            output["verdicts"], output["missing"] = _judge(
                lambda: call(JUDGE_MODEL, JUDGE_PROMPT,
                             [{"type": "text", "text": "\n".join(lines)}, *parts],
                             JUDGE_MAX_TOKENS), sheet, lines)
            output["lines"] = lines
        return output

    sheets = sheets_for(mode, sheets_dir)
    with ThreadPoolExecutor(max_workers=workers) as pool:
        outputs = dict(zip(sheets, pool.map(one, sheets)))
    scores = {s: score_output(o, load_key(s, sheets_dir)) for s, o in outputs.items()}
    return {"outputs": outputs, "scores": scores, "numbers": _set_numbers(scores),
            "extractor": extractor, "spent": ledger.spent}


def _misses(sheet: str, output: dict, sheets_dir: Path) -> list[str]:
    """What a tuning run prints for one sheet: what it missed, what it added, and the
    judge's wrong verdicts. Never called for a held-out sheet."""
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
    by_n = dict(enumerate(output.get("lines", []), 1))
    lines += [f"  judge wrong: {by_n.get(v.get('n'), v.get('n'))}: {v.get('why')}"
              for v in output.get("verdicts", []) if v.get("verdict") == "wrong"]
    lines += [f"  judge missing: {m}" for m in output.get("missing", [])]
    return lines


def _report(result: dict, sheets_dir: Path) -> dict:
    numbers = result["numbers"]
    return {
        "plan": "docs/plans/2026-12-16-sheet-upload-and-extraction.md, Task 16, D19, D20",
        "bar": "pass" if meets_bar(numbers["heldOut"]) else "miss",
        "barValues": BAR,
        "extractor": result["extractor"],
        "judge": JUDGE_MODEL,
        "heldOut": {"sheets": sorted(HELD_OUT), "numbers": numbers["heldOut"]},
        "tuning": {"sheets": sheets_for("tune", sheets_dir), "numbers": numbers["tuning"]},
        "perSheet": result["scores"],
        "prompt": PROMPT.relative_to(REPO).as_posix(),
        "promptSha256": file_sha256(PROMPT),
        "keySha256": {s: file_sha256(sheets_dir / s / KEY_FILE_NAME)
                      for s in all_sheets(sheets_dir)},
        "spentUsd": round(result["spent"], 4),
        "ranAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }


def _write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    run_p = sub.add_parser("run", help="extract and judge live")
    which = run_p.add_mutually_exclusive_group(required=True)
    which.add_argument("--tune", action="store_true", help="the eight tuning sheets")
    which.add_argument("--final", action="store_true", help="all 12, once; writes the report")
    check_p = sub.add_parser("check", help="check a committed report")
    check_p.add_argument("report", type=Path)
    args = parser.parse_args(argv)

    if args.command == "check":
        ok, lines = check(args.report)
        for line in lines:
            print(line)
        return 0 if ok else 1

    report_path = SHEETS / REPORT_NAME
    if args.final and report_path.exists():
        print(f"{report_path} exists: the final run runs once (D19).", file=sys.stderr)
        return 1
    result = run("final" if args.final else "tune")
    if args.tune:
        stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        _write_json(TUNE_OUT / f"{stamp}.json", result)
        for sheet in sheets_for("tune"):
            print(f"{sheet}: {json.dumps(result['scores'][sheet])}")
            for line in _misses(sheet, result["outputs"][sheet], SHEETS):
                print(line)
        print(f"tuning: {json.dumps(result['numbers']['tuning'])}")
    else:
        for sheet, output in result["outputs"].items():
            _write_json(SHEETS / OUTPUTS_NAME / f"{sheet}.json", output)
        report = _report(result, SHEETS)
        _write_json(report_path, report)
        print(json.dumps({"bar": report["bar"], "heldOut": report["heldOut"]["numbers"],
                          "tuning": report["tuning"]["numbers"]}, indent=2))
    print(f"spent so far: ${result['spent']:.2f} of ${SPEND_CAP_USD:.2f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
