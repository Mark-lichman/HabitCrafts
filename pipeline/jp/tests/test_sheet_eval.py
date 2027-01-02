"""The sheet extraction eval (plans 2026-12-16-sheet-upload-and-extraction, Task 16, D18, D19,
D20, PIN-18 to PIN-20, End state 14, and 2027-01-01-sheet-upload-flow, Task 1.3, PIN-16, PIN-20,
PIN-22, PIN-23, PIN-27 to PIN-29).

Every test here runs offline: it scores made-up extractions, runs the final run with a fake
model on a made-up folder, and runs `check` on the committed report, so CI runs it with
requirements-test.txt alone. test_sheet_parts.py holds the placement and unread scores.
"""

from __future__ import annotations

import base64
import copy
import http.client
import io
import json
import os
import shutil
import socket
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import lean  # noqa: E402
import sheet_eval as ev  # noqa: E402
from test_sheet_parts import perfect_reply  # noqa: E402

SHEETS = ev.SHEETS
REPORT = SHEETS / "eval_report.json"


def _key(**fields) -> dict:
    return {"id": "s", "title": "t", "items": [], "examples": [], "patterns": [], "tables": [],
            **fields}


def _doc(**fields) -> dict:
    return {"sheets": [_key(**fields)]}


def _item(surface, kana, en="x", kind="word", **more) -> dict:
    return {"kind": kind, "surface": surface, "kana": kana, "en": en, **more}


# ───────────── the test set ─────────────

def test_the_held_out_set_is_four_sheets_one_per_family():
    assert set(ev.HELD_OUT) == {"tutor-02-class-handout", "jlpt-02-counters",
                                "talk-03-jikoshoukai", "gram-03-adjectives-blog"}
    families = sorted(s.split("-")[0] for s in ev.HELD_OUT)
    assert families == ["gram", "jlpt", "talk", "tutor"]


def test_the_deciding_group_is_the_four_new_hidden_sheets_one_per_family():
    folder = SHEETS / ev.DECIDING_FOLDER
    assert sorted(ev.DECIDING) == sorted(p.name for p in folder.iterdir() if p.is_dir())
    assert sorted(s.split("-")[0] for s in ev.DECIDING) == ["gram", "jlpt", "talk", "tutor"]


def test_tune_reads_the_practice_group_and_final_reads_sixteen_sheets():
    tune, final = ev.sheets_for("tune"), ev.sheets_for("final")
    assert len(ev.all_sheets()) == 12
    # The eight tuning sheets, then the two bad pages.
    assert len([s for s in tune if s in ev.all_sheets()]) == 8
    assert tune[8:] == ["unread-01-blurry", "unread-02-too-small"]
    assert {ev.group_of(s) for s in tune} == {"practice"}
    assert len(final) == len(set(final)) == 16
    assert set(final) == {*ev.all_sheets(), *ev.DECIDING}
    groups = [ev.group_of(s) for s in final]
    assert [groups.count(g) for g in ("deciding", "oldHidden", "practice")] == [4, 4, 8]


@pytest.mark.parametrize("sheet", sorted(p.name for p in SHEETS.iterdir() if p.is_dir()
                                         and (p / "gold.json").exists()))
def test_each_key_is_one_valid_sheet_record(sheet):
    key = ev.load_key(sheet)
    assert key["id"] == sheet
    assert lean.errors({"sheets": [key]}) == []


def test_the_keys_use_contract_v2_where_the_sheets_show_it():
    """PIN-18: each v2 field sits in the keys of the sheets that print it."""
    keys = {s: ev.load_key(s) for s in ev.all_sheets()}

    def items(s):
        return keys[s]["items"]

    # `from`: romaji-only lines and picture-only cards.
    assert any(i.get("from") == "romaji" for i in items("talk-02-travel-phrases"))
    assert any(i.get("from") == "romaji" for i in items("tutor-01-lesson-notes"))
    assert any(e.get("from") == "romaji" for e in keys["tutor-03-whiteboard-photo"]["examples"])
    pictured = [i for i in items("talk-03-jikoshoukai") if i.get("from") == "picture"]
    assert len(pictured) == 4 and all("picture" in i for i in pictured)
    # `picture`: the counter sheet's cue pictures.
    assert sum("picture" in i for i in items("jlpt-02-counters")) == 10
    # `class`: the verb and adjective sheets.
    for s in ("gram-01-te-form-chart", "tutor-02-class-handout", "gram-03-adjectives-blog"):
        assert any("class" in i for i in items(s)), s
    # `on` and `kun`: the kanji sheet.
    kanji = [i for i in items("jlpt-01-n5-kanji") if i["kind"] == "kanji"]
    assert len(kanji) == 8 and all(i.get("on") and i.get("kun") and i.get("strokes")
                                   for i in kanji)
    # `wrong` and `why`: the tutor's corrections.
    corrections = [e for e in keys["tutor-01-lesson-notes"]["examples"] if "wrong" in e]
    assert len(corrections) == 5 and all(e.get("why") for e in corrections)
    # `labelCols`: the charts with more than one label column.
    assert keys["gram-01-te-form-chart"]["tables"][0]["labelCols"] == 3
    assert keys["tutor-02-class-handout"]["tables"][0]["labelCols"] == 2
    # `notes`: tip boxes.
    for s in ("talk-02-travel-phrases", "gram-03-adjectives-blog", "jlpt-01-n5-kanji"):
        assert keys[s].get("notes"), s


# ───────────── matching ─────────────

def test_an_item_matches_on_surface_after_nfkc_spaces_and_end_marks():
    key = _key(items=[_item("もう 一度", "もういちど")])
    got = _doc(items=[_item("もう一度。", "もういちど")])
    assert ev.score_sheet(key, got)["items"] == {"key": 1, "got": 1, "matched": 1}
    # NFKC folds a full-width letter and a half-width katakana.
    key = _key(items=[_item("ＣＤ", "シーディー")])
    got = _doc(items=[_item("CD", "しーでぃー")])
    assert ev.score_sheet(key, got)["items"]["matched"] == 1


def test_an_item_matches_on_kana_after_a_katakana_fold():
    key = _key(items=[_item("ドア", "ドア")])
    got = _doc(items=[_item("扉", "どあ")])
    assert ev.score_sheet(key, got)["items"]["matched"] == 1


def test_a_kanji_item_matches_on_surface_only():
    key = _key(items=[_item("日", "ニチ", kind="kanji", on=["ニチ"], kun=["ひ"])])
    # Another kanji with the same reading is not a match.
    assert ev.score_sheet(key, _doc(items=[
        _item("二", "ニ", kind="kanji", on=["ニ"])]))["items"]["matched"] == 0
    assert ev.score_sheet(key, _doc(items=[
        _item("日", "ひ", kind="kanji", on=["ニチ"], kun=["ひ"])]))["items"]["matched"] == 1
    # A word item of the same surface is not the kanji record.
    assert ev.score_sheet(key, _doc(items=[_item("日", "ひ")]))["items"]["matched"] == 0


def test_same_kana_words_match_one_to_one_by_surface_first():
    key = _key(items=[_item("橋", "はし", "bridge"), _item("箸", "はし", "chopsticks")])
    got = _doc(items=[_item("箸", "はし"), _item("橋", "はし")])
    assert ev.score_sheet(key, got)["items"] == {"key": 2, "got": 2, "matched": 2}
    # One extracted はし cannot stand for both words.
    got = _doc(items=[_item("はし", "はし")])
    assert ev.score_sheet(key, got)["items"] == {"key": 2, "got": 1, "matched": 1}


def test_a_key_with_no_items_adds_nothing_to_recall_and_counts_each_extraction_extra():
    empty = ev.score_sheet(_key(), _doc(items=[_item("は", "は"), _item("が", "が")]))
    assert empty["items"] == {"key": 0, "got": 2, "matched": 0}
    full = ev.score_sheet(_key(items=[_item("水", "みず")]), _doc(items=[_item("水", "みず")]))
    numbers = ev.pooled([empty, full])
    assert numbers["itemRecall"] == 1.0
    # Numbers keep four places, so a report reads the same on every machine.
    assert numbers["itemPrecision"] == round(1 / 3, 4)


def test_examples_match_by_text_without_braces_spaces_or_end_marks():
    key = _key(examples=[{"text": "窓{まど}を 開{あ}けてください。", "en": "Open it."}])
    got = _doc(examples=[{"text": "窓{まど}を開{ひら}けてください", "en": "Please open."},
                         {"text": "ドアを 閉{し}めて。", "en": "Close."}])
    assert ev.score_sheet(key, got)["examples"] == {"key": 1, "got": 2, "matched": 1}


def test_patterns_match_by_key_or_keys():
    key = _key(patterns=[{"pattern": "V-te ください", "explain": "e", "key": "てください",
                          "keys": ["でください"]},
                         {"pattern": "N が", "explain": "e", "key": "が"}])
    got = _doc(patterns=[{"pattern": "please", "explain": "e", "key": "でください"},
                         {"pattern": "topic", "explain": "e", "key": "は", "keys": ["が"]}])
    assert ev.score_sheet(key, got)["patterns"] == {"key": 2, "got": 2, "matched": 2}


def _table(cells, marked, **labels) -> dict:
    return {"cells": cells, "marked": marked, **labels}


def test_marked_cells_match_by_body_row_and_column_after_labels_drop():
    cells = [["type", "ends", "te", "example"],
             ["ru", "る", "て", "開ける"],
             ["exception", "行く", "って", "行って"]]
    key = _key(tables=[_table(cells, [[2, 2]], labelCols=2)])
    # The extraction leaves out the first label column and reads one label column.
    got_cells = [row[1:] for row in cells]
    got = _doc(tables=[_table(got_cells, [[2, 1]])])
    assert ev.score_sheet(key, got)["marks"] == {"key": 1, "got": 1, "matched": 1}
    # The same mark at another body cell misses, and counts once on each side.
    got = _doc(tables=[_table(got_cells, [[2, 2]])])
    assert ev.score_sheet(key, got)["marks"] == {"key": 1, "got": 1, "matched": 0}


def test_marked_cells_pair_each_key_table_with_the_extracted_table_it_agrees_with():
    a = [["", "x", "y"], ["1", "いち", "に"], ["2", "さん", "し"]]
    b = [["", "p", "q"], ["1", "か", "き"], ["2", "く", "け"]]
    key = _key(tables=[_table(a, [[1, 1]]), _table(b, [[2, 2]])])
    got = _doc(tables=[_table(b, [[2, 2]]), _table(a, [[1, 1], [2, 1]])])
    assert ev.score_sheet(key, got)["marks"] == {"key": 2, "got": 3, "matched": 2}
    numbers = ev.pooled([ev.score_sheet(key, got)])
    # Agreement: the marks both sides hold, over the marks either side holds.
    assert numbers["markedCells"] == round(2 / 3, 4)


def test_an_invalid_or_missing_extraction_scores_as_nothing_found():
    key = _key(items=[_item("水", "みず")])
    assert ev.score_sheet(key, None)["items"] == {"key": 1, "got": 0, "matched": 0}


def test_extracted_records_pool_over_every_sheet_record_of_the_reply():
    key = _key(items=[_item("水", "みず"), _item("山", "やま")])
    got = {"sheets": [_key(id="a", items=[_item("水", "みず")]),
                      _key(id="b", items=[_item("山", "やま")])]}
    assert ev.score_sheet(key, got)["items"]["matched"] == 2


# ───────────── the judge and the bar ─────────────

def test_the_judge_reads_one_numbered_line_per_record():
    doc = _doc(items=[_item("写真", "しゃしん", "photography", **{"from": "picture"})],
               examples=[{"text": "映画{えいが}は 楽{たの}しかったです。", "en": "It was fun.",
                          "wrong": "映画{えいが}は 楽{たの}しいでした。", "why": "past"}],
               patterns=[{"pattern": "N が すき", "explain": "likes", "key": "が"}],
               tables=[_table([["a", "b"], ["c", "d"]], [[1, 1]])])
    lines = ev.judge_lines(doc)
    assert len(lines) == 4
    assert lines[0].startswith("1. item (word): 写真") and "from: picture" in lines[0]
    assert "wrong:映画は楽しいでした" in lines[1].replace(" ", "")
    assert lines[3].startswith("4. table")


def test_the_judge_prompt_holds_the_d19_rules_and_names_no_course():
    p = ev.JUDGE_PROMPT
    for rule in ("blank", "struck", "heading", "homework", "romaji", "picture"):
        assert rule in p, rule
    for course in ("Minna", "Genki", "みんな"):
        assert course not in p
        assert course not in ev.PROMPT.read_text(encoding="utf-8")


def test_judge_wrong_pools_wrong_verdicts_over_judged_records():
    key = _key(items=[_item("水", "みず")])
    got = _doc(items=[_item("水", "みず")])
    a = ev.score_sheet(key, got, [{"n": 1, "verdict": "wrong"}])
    b = ev.score_sheet(key, got, [{"n": 1, "verdict": "right"}, {"n": 2, "verdict": "unsure"}])
    assert ev.pooled([a, b])["judgeWrong"] == round(1 / 3, 4)


def _asks(*replies):
    """A stub judge call that returns [replies] in order and counts its calls."""
    calls = []

    def ask():
        calls.append(1)
        return replies[len(calls) - 1]
    return ask, calls


def _verdicts(n: int) -> str:
    return json.dumps({"verdicts": [{"n": i, "verdict": "right"} for i in range(1, n + 1)],
                       "missing": ["x"]})


@pytest.mark.parametrize("bad", ["not json", _verdicts(1), _verdicts(3), "[1, 2]"],
                         ids=["not-json", "short", "long", "not-an-object"])
def test_a_judge_reply_with_the_wrong_verdict_count_is_asked_again_then_raises(bad):
    ask, calls = _asks(bad, bad)
    with pytest.raises(ev.EvalError, match="the judge gave s1 .* verdicts for 2 lines"):
        ev._judge(ask, "s1", ["1. a", "2. b"])
    assert len(calls) == 2


def test_a_judge_reply_with_one_verdict_per_line_is_kept_and_a_retry_can_supply_it():
    ask, calls = _asks(_verdicts(2))
    verdicts, missing = ev._judge(ask, "s1", ["1. a", "2. b"])
    assert [v["n"] for v in verdicts] == [1, 2] and missing == ["x"] and len(calls) == 1
    ask, calls = _asks(_verdicts(1), _verdicts(2))
    verdicts, _ = ev._judge(ask, "s1", ["1. a", "2. b"])
    assert len(verdicts) == 2 and len(calls) == 2


def test_a_judge_reply_with_a_field_of_the_wrong_shape_does_not_crash():
    good = json.loads(_verdicts(1))
    ask, calls = _asks(json.dumps({**good, "verdicts": 1}), json.dumps({**good, "missing": 1}))
    verdicts, missing = ev._judge(ask, "s1", ["1. a"])
    assert len(verdicts) == 1 and missing == [] and len(calls) == 2


def test_half_a_surrogate_pair_in_a_judge_reply_can_be_saved():
    reply = json.dumps({"verdicts": [{"n": 1, "verdict": "wrong", "why": "a\ud83d"}],
                        "missing": ["b\ud83d"]})
    verdicts, missing = ev._judge(lambda: reply, "s1", ["1. a"])
    assert verdicts[0]["why"] == "a?" and missing == ["b?"]


def test_the_bar_is_the_d19_values():
    at = {"itemRecall": 0.85, "itemPrecision": 0.90, "judgeWrong": 0.05, "markedCells": 0.90}
    assert ev.meets_bar(at)
    for field, value in (("itemRecall", 0.849), ("itemPrecision", 0.899),
                         ("judgeWrong", 0.051), ("markedCells", 0.899), ("itemRecall", None)):
        assert not ev.meets_bar({**at, field: value}), field


def test_vendor_is_the_part_before_the_slash():
    assert ev.vendor("openai/gpt-6.1-sol") == "openai"
    assert ev.vendor("anthropic/claude-sonnet-5.5") == "anthropic"


def test_the_extractor_is_the_model_config_js_names():
    assert ev.extractor_model() == "anthropic/claude-sonnet-5.5"
    assert ev.vendor(ev.extractor_model()) != ev.vendor(ev.JUDGE_MODEL)


def test_the_system_message_is_the_one_extract_js_sends():
    message = ev.system_message("PROMPT\n")
    assert message.startswith("PROMPT\n\n## The lean contract\n\nThe model copies what the page")
    assert message.endswith("page says why. A reason is non-empty text.\n")


def test_check_and_the_tests_import_no_model_client():
    code = ("import sys; sys.path.insert(0, sys.argv[1]); import sheet_eval; "
            "print(sorted(m for m in ('urllib.request', 'http.client', 'requests', 'openai') "
            "if m in sys.modules))")
    out = subprocess.run([sys.executable, "-c", code, str(JP)], capture_output=True, text=True,
                         check=True)
    assert out.stdout.strip() == "[]"


# ───────────── the committed report ─────────────

def test_check_passes_on_the_committed_report():
    """The committed report passes `check`, whichever state it is in (PIN-29)."""
    result = subprocess.run([sys.executable, str(JP / "sheet_eval.py"), "check", str(REPORT)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


# ───────────── a made-up test set and a fake model ─────────────

class Stopped(BaseException):
    """The run is killed."""


class FakeModel:
    """A model client that answers from the keys and counts its calls. [replies] gives a sheet
    another reply text. [fail] maps a call, ("read" or "judge", sheet), to what each such call
    raises, in order."""

    def __init__(self, replies: dict | None = None, fail: dict | None = None):
        self.replies, self.fail = replies or {}, fail or {}
        self.calls: list[tuple[str, str]] = []

    def __call__(self, body: dict) -> dict:
        content = body["messages"][1]["content"]
        # The made-up sheet.pdf holds the sheet's name.
        pdf = base64.b64decode(content[1]["file"]["file_data"].split(",")[1]).decode()
        sheet = pdf.splitlines()[0]
        call = ("judge" if body["model"] == ev.JUDGE_MODEL else "read", sheet)
        self.calls.append(call)
        if self.fail.get(call):
            raise self.fail[call].pop(0)
        text = _verdicts(len(content[0]["text"].split("\n"))) if call[0] == "judge" else \
            self.replies.get(sheet, json.dumps(perfect_reply(sheet)))
        return {"choices": [{"message": {"content": text}}], "usage": {"cost": 0.01}}

    def made(self, kind: str) -> list[str]:
        return [sheet for what, sheet in self.calls if what == kind]


def _write(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False), encoding="utf-8")


def _read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _missed_marks(sheet: str) -> dict:
    """A perfect reply for [sheet] but for its marked cells: it marks none."""
    doc = perfect_reply(sheet)
    for table in doc["sheets"][0]["tables"]:
        table["marked"] = []
    return doc


def _first_report(folder: Path) -> None:
    """Writes outputs and a report as the first final run left them: the 12 first sheets, and a
    miss on the marked cells of the held-out ones."""
    for sheet in ev.all_sheets(folder):
        doc = _missed_marks(sheet) if sheet in ev.HELD_OUT else perfect_reply(sheet)
        verdicts = [{"n": 1, "verdict": "right", "why": ""}]
        _write(folder / ev.OUTPUTS_NAME / f"{sheet}.json",
               {"sheet": sheet, "extraction": doc, "errors": [], "verdicts": verdicts})
    numbers = ev.score_first(folder)
    _write(folder / ev.REPORT_NAME, {
        "bar": "miss", "extractor": ev.extractor_model(), "judge": ev.JUDGE_MODEL,
        "heldOut": {"sheets": sorted(ev.HELD_OUT), "numbers": numbers["heldOut"]},
        "tuning": {"numbers": numbers["tuning"]}, "promptSha256": "0" * 64,
        "keySha256": {s: ev.file_sha256(folder / s / ev.KEY_FILE_NAME)
                      for s in ev.all_sheets(folder)},
        "spentUsd": 1.0})


class Lab:
    """A made-up copy of the test set, with its own ledger, and the fake model."""

    def __init__(self, tmp_path: Path, monkeypatch):
        self.tmp, self.patch = tmp_path, monkeypatch
        self.ledger = tmp_path / "cache" / "spend.json"
        self.journal = self.ledger.with_name(ev.JOURNAL_NAME)
        monkeypatch.setattr(ev, "LEDGER", self.ledger)
        monkeypatch.setattr(ev.time, "sleep", lambda seconds: None)
        _write(self.ledger, {"spentUsd": 1.0})
        self.folder = self.worktree("one")
        monkeypatch.setattr(ev, "FIRST_REPORT_SHA256", ev.file_sha256(self.report_path))

    @property
    def report_path(self) -> Path:
        return self.folder / ev.REPORT_NAME

    def worktree(self, name: str) -> Path:
        """A fresh copy of the repo's test set, with the first report in place. Each sheet.pdf
        is a made-up file: the sheet's name, then one mark per page."""
        folder = self.tmp / name / "sheets"
        for sheet in {*ev.sheets_for("final"), *ev.sheets_for("tune")}:
            source = ev.sheet_folder(sheet)
            target = folder / source.relative_to(SHEETS)
            target.mkdir(parents=True)
            shutil.copy(source / ev.KEY_FILE_NAME, target)
            pages = ["/Type /Page\n"] * ev.page_count(source)
            (target / "sheet.pdf").write_text(f"{sheet}\n{''.join(pages)}", encoding="utf-8")
        for name in (ev.TRUE_BOXES_NAME, f"{ev.DECIDING_FOLDER}/{ev.TRUE_BOXES_NAME}"):
            shutil.copy(SHEETS / name, folder / name)
        _first_report(folder)
        return folder

    def run(self, model: FakeModel, *args: str, folder: Path | None = None) -> int:
        """Runs main with [model] as the live client."""
        self.patch.setattr(ev, "_http_client", lambda: model)
        return ev.main(["run", *(args or ("--final", "--confirm-paid-run"))],
                       sheets_dir=folder or self.folder)

    def check(self, ready: bool = False, **more) -> tuple[bool, list[str]]:
        step = self.tmp / "material_step.dart"
        step.write_text(f"const bool kSheetUploadReady = {str(ready).lower()};\n",
                        encoding="utf-8")
        return ev.check(self.report_path, material_step=step, **more)

    def edit(self, change, name: str = ev.REPORT_NAME) -> None:
        """Applies [change] to a saved JSON file. An edited first report stays the first one, so
        the old rules judge the edit."""
        first = ev.is_first_report(self.report_path)
        value = _read(self.folder / name)
        change(value)
        _write(self.folder / name, value)
        if first:
            self.patch.setattr(ev, "FIRST_REPORT_SHA256", ev.file_sha256(self.report_path))

    def spent(self) -> float:
        return _read(self.ledger)["spentUsd"]


@pytest.fixture
def lab(tmp_path, monkeypatch) -> Lab:
    return Lab(tmp_path, monkeypatch)


def _deciding_miss() -> dict:
    return {s: json.dumps(_missed_marks(s)) for s in ev.DECIDING}


@pytest.fixture(params=["old miss", "new miss", "new pass"])
def state(request, lab) -> Lab:
    """The three states the committed report can be in (PIN-29), each in a made-up folder."""
    if request.param != "old miss":
        replies = _deciding_miss() if request.param == "new miss" else {}
        assert lab.run(FakeModel(replies)) == 0
    lab.state = request.param
    return lab


# ───────────── check, on each state of the report ─────────────

def test_check_passes_on_each_state_while_upload_is_off(state):
    line = "PASS" if state.state == "new pass" else "MISS: upload stays off"
    assert state.check() == (True, [line])


def test_upload_may_be_on_only_after_a_new_pass(state):
    ok, messages = state.check(ready=True)
    assert ok == (state.state == "new pass")
    assert ok or any("kSheetUploadReady" in m for m in messages)


def test_check_names_the_first_report_when_upload_is_on(lab):
    ok, messages = lab.check(ready=True)
    assert not ok and ("kSheetUploadReady is true, but the first report does not cover the "
                       "deciding sheets") in messages


def test_check_fails_when_the_report_claims_the_other_outcome(state):
    other = "miss" if state.state == "new pass" else "pass"
    state.edit(lambda report: report.update(bar=other))
    ok, messages = state.check()
    assert not ok and any(f"the report's bar says {other}" in m for m in messages)


def test_check_fails_when_a_key_changed(state):
    with open(state.folder / "jlpt-02-counters" / ev.KEY_FILE_NAME, "a", encoding="utf-8") as f:
        f.write(" ")
    ok, messages = state.check()
    assert not ok and any("the key of jlpt-02-counters" in m for m in messages)


def test_check_fails_when_the_judge_shares_the_extractor_vendor(state):
    state.edit(lambda report: report.update(judge=ev.vendor(report["extractor"]) + "/another"))
    ok, messages = state.check()
    assert not ok and any("share a vendor" in m for m in messages)


def test_check_fails_when_the_report_scores_another_extractor(state):
    state.edit(lambda report: report.update(extractor="other/model"))
    ok, messages = state.check()
    assert not ok and any("config.js names" in m for m in messages)


def test_check_fails_when_the_numbers_are_edited(state):
    for group in ("heldOut", "tuning") if state.state == "old miss" else ev.GROUPS:
        before = _read(state.report_path)
        state.edit(lambda report: report[group]["numbers"].update(exampleRecall=0.1234))
        ok, messages = state.check()
        assert not ok and any("do not give the report's numbers" in m for m in messages), group
        state.edit(lambda report: report.update(before))
    assert state.check()[0]


def test_check_fails_when_a_recorded_output_is_gone(state):
    (state.folder / ev.OUTPUTS_NAME / "jlpt-02-counters.json").unlink()
    ok, messages = state.check()
    assert not ok and any("no recorded output for jlpt-02-counters" in m for m in messages)


def _other_prompt(lab: Lab) -> Path:
    path = lab.tmp / "prompt.md"
    path.write_text("another prompt\n", encoding="utf-8")
    return path


def test_only_the_first_report_accepts_a_changed_prompt(state):
    ok, messages = state.check(prompt=_other_prompt(state))
    assert ok == (state.state == "old miss")
    assert ok or any("prompt.md differs" in m for m in messages)


# What docs/deploy.md calls each member of bound_hashes().
DEPLOY_DOC_NAMES = {
    "prompt": "`prompt.md`",
    "contract": "the lean contract text",
    "keys": f"`{ev.KEY_FILE_NAME}`",
    "trueBoxes": f"`{ev.TRUE_BOXES_NAME}`",
    "extractor": "the model, its output limit",
}


def _deploy_doc_bullet() -> str:
    """The bullet of docs/deploy.md on what a report is bound to, as one line of text."""
    text = (ev.REPO / "docs" / "deploy.md").read_text(encoding="utf-8")
    bullets = [b for b in text.split("\n* ") if "sheet_eval.py check" in b]
    assert len(bullets) == 1
    return " ".join(bullets[0].split("\n\n")[0].split())


def test_the_deploy_doc_names_what_a_final_report_is_bound_to():
    bullet = _deploy_doc_bullet()
    assert set(DEPLOY_DOC_NAMES) == set(ev.bound_hashes())
    assert [n for n in DEPLOY_DOC_NAMES.values() if n not in bullet] == []
    assert set(ev.bound_hashes()["extractor"]) == {"model", "maxOutputTokens"}
    assert "`EXTRACTOR_MODEL`, `MAX_OUTPUT_TOKENS`" in bullet


def test_the_deploy_doc_names_the_first_report_as_the_prompt_exception():
    ran = _read(REPORT)["ranAt"][:10] if ev.is_first_report(REPORT) else "2026-12-20"
    bullet = _deploy_doc_bullet()
    assert f"The first report ({ran}) is the one exception" in bullet
    assert "accepts a changed `prompt.md` while upload is off" in bullet


def test_a_copy_of_the_first_report_with_one_change_gets_the_new_rules(lab):
    """PIN-28: the pin is the file's sha256, so an edited copy has no prompt exception."""
    report = _read(lab.report_path)
    _write(lab.report_path, {**report, "spentUsd": 1.5})
    ok, messages = lab.check()
    assert not ok and "the report has no 'deciding'" in messages


def test_the_pin_reads_crlf_as_lf(lab):
    text = lab.report_path.read_bytes().replace(b', "', b',\n"')
    lab.report_path.write_bytes(text)
    lab.patch.setattr(ev, "FIRST_REPORT_SHA256", ev.file_sha256(lab.report_path))
    lab.report_path.write_bytes(text.replace(b"\n", b"\r\n"))
    assert ev.is_first_report(lab.report_path) and lab.check()[0]


def test_require_repair_needs_a_prompt_other_than_the_first_one(state):
    prompt = _other_prompt(state) if state.state == "old miss" else ev.PROMPT
    state.patch.setattr(ev, "FIRST_PROMPT_SHA256", "0" * 64)
    ok, messages = state.check(prompt=prompt, require_repair=True)
    assert ok and messages[-1] == "REPAIR_OK"
    state.patch.setattr(ev, "FIRST_PROMPT_SHA256", ev.file_sha256(prompt))
    ok, messages = state.check(prompt=prompt, require_repair=True)
    assert not ok and any("still the prompt" in m for m in messages)
    assert "REPAIR_OK" not in messages


def test_the_first_prompt_pin_is_the_one_the_first_report_scored():
    if ev.is_first_report(REPORT):
        assert _read(REPORT)["promptSha256"] == ev.FIRST_PROMPT_SHA256


def test_check_fails_when_the_first_report_names_other_held_out_sheets(lab):
    lab.edit(lambda report: report["heldOut"]["sheets"].pop())
    ok, messages = lab.check()
    assert not ok and "the report's held-out sheets are not the four of D19" in messages


@pytest.mark.parametrize("text, message", [
    (None, "cannot read the report"),
    ("{", "cannot read the report"),
    ("[]", "is not a JSON object"),
])
def test_check_refuses_a_report_it_cannot_read(lab, text, message):
    lab.report_path.unlink()
    if text is not None:
        lab.report_path.write_text(text, encoding="utf-8")
    ok, messages = lab.check()
    assert not ok and any(message in m for m in messages)


def test_require_final_needs_a_report_that_covers_the_deciding_sheets(state):
    ok, messages = state.check(require_final=True)
    assert ok == (state.state != "old miss")
    assert ("FINAL_OK" in messages) == ok
    assert ok or any("does not cover the deciding sheets" in m for m in messages)


# ───────────── check, on a final report ─────────────

@pytest.fixture
def final(lab) -> Lab:
    assert lab.run(FakeModel()) == 0
    return lab


def test_the_final_report_holds_every_field_and_a_missing_one_fails(final):
    report = _read(final.report_path)
    assert report["bar"] == report["placement"]["bar"] == "pass"
    assert report["unread"]["deciding"]["badPagesListed"] == 1
    assert sorted(report["deciding"]["sheets"]) == sorted(ev.DECIDING)
    for field in (*ev.GROUPS, *ev.REPORT_FIELDS):
        _write(final.report_path, {k: v for k, v in report.items() if k != field})
        ok, messages = final.check()
        assert not ok and f"the report has no {field!r}" in messages
    _write(final.report_path, report)
    assert final.check()[0]


def test_a_missing_field_of_the_run_record_fails(final):
    record = _read(final.folder / ev.RUN_RECORD_NAME)
    for field in ev.RECORD_FIELDS:
        _write(final.folder / ev.RUN_RECORD_NAME, {k: v for k, v in record.items() if k != field})
        ok, messages = final.check()
        assert not ok and f"{ev.RUN_RECORD_NAME} has no {field!r}" in messages
    (final.folder / ev.RUN_RECORD_NAME).unlink()
    assert not final.check()[0]


@pytest.mark.parametrize("block", ["placement", "unread", "perSheet"])
def test_check_recomputes_the_blocks(final, block):
    def change(report):
        sheets = report[block].get("perSheet", report[block])
        counts = sheets[ev.DECIDING[0]]
        counts = counts.get("items", counts)
        counts[next(iter(counts))] += 1
    final.edit(change)
    ok, messages = final.check()
    assert not ok and f"the recorded outputs do not give the report's {block} block" in messages


def test_every_hash_is_bound(final):
    hashes = _read(final.report_path)["hashes"]
    assert set(hashes) == {"prompt", "contract", "keys", "trueBoxes", "extractor"}
    assert set(hashes["keys"]) == {*ev.sheets_for("final"), *ev.sheets_for("tune")}
    assert set(hashes["trueBoxes"]) == {"true_boxes.json", "hidden-2/true_boxes.json"}
    assert hashes["extractor"] == {"model": ev.extractor_model(),
                                   "maxOutputTokens": ev.max_output_tokens()}
    for name in hashes["trueBoxes"]:
        path = final.folder / name
        saved = path.read_bytes()
        path.write_bytes(saved + b" ")
        ok, messages = final.check()
        assert not ok and f"{name} differs from what the report scored" in messages
        path.write_bytes(saved)
    final.patch.setattr(ev, "contract", lambda: "another contract")
    ok, messages = final.check()
    assert not ok and "the lean contract differs from what the report scored" in messages


def test_another_output_limit_fails(final):
    config = final.tmp / "config.js"
    config.write_text(ev.CONFIG.read_text(encoding="utf-8").replace(
        "MAX_OUTPUT_TOKENS: 16000", "MAX_OUTPUT_TOKENS: 8000"), encoding="utf-8")
    ok, messages = final.check(config=config)
    assert not ok and \
        "the extractor's maxOutputTokens differs from what the report scored" in messages


def test_two_answers_for_one_sheet_fail(final):
    final.edit(lambda record: record["answers"].append(record["answers"][0]), ev.RUN_RECORD_NAME)
    ok, messages = final.check()
    assert not ok and any("holds 2 answers for" in m for m in messages)


def test_no_answer_for_a_sheet_fails(final):
    final.edit(lambda record: record["answers"].pop(), ev.RUN_RECORD_NAME)
    ok, messages = final.check()
    assert not ok and any("holds 0 answers for" in m for m in messages)


def test_a_saved_output_of_another_run_or_answer_fails(final):
    name = f"{ev.OUTPUTS_NAME}/{ev.DECIDING[0]}.json"
    saved = _read(final.folder / name)
    for change in ({"runId": "another"}, {"reply": "{}"}):
        _write(final.folder / name, {**saved, **change})
        ok, messages = final.check()
        assert not ok and \
            f"the saved output of {ev.DECIDING[0]} is not the answer of this run" in messages


@pytest.mark.parametrize("name, change, message", [
    (ev.REPORT_NAME, lambda r: r["barValues"].update(itemRecall=0.5),
     "the report's barValues are not the bar"),
    *[(ev.REPORT_NAME, lambda r, g=group: r[g]["sheets"].pop(),
       f"the report's {group} sheets are not the group's sheets") for group in ev.GROUPS],
    (ev.RUN_RECORD_NAME, lambda r: r.update(runId="another"), "hold another 'runId'"),
    (ev.RUN_RECORD_NAME, lambda r: r["hashes"].update(prompt="0" * 64), "hold another 'hashes'"),
    (ev.RUN_RECORD_NAME, lambda r: r.update(judge="x/y"), "hold another 'judge'"),
    (ev.RUN_RECORD_NAME, lambda r: r["answers"].append({"sheet": "x", "sha256": ""}),
     "holds an answer for x, which the run does not read"),
    (ev.RUN_RECORD_NAME, lambda r: r["attempts"].update({ev.DECIDING[0]: 0}),
     f"counts no call for {ev.DECIDING[0]}"),
    (ev.RUN_RECORD_NAME, lambda r: r["attempts"].pop(ev.DECIDING[0]),
     f"counts no call for {ev.DECIDING[0]}"),
    (ev.RUN_RECORD_NAME, lambda r: r.update(answers=[1]), "cannot be scored"),
])
def test_check_refuses_each_other_edit(final, name, change, message):
    final.edit(change, name)
    ok, messages = final.check()
    assert not ok and any(message in m for m in messages)


def test_the_deciding_group_alone_sets_the_bar(lab):
    others = {s: json.dumps(_missed_marks(s)) for s in ev.all_sheets()}
    assert lab.run(FakeModel(others)) == 0
    report = _read(lab.report_path)
    assert report["bar"] == "pass"
    assert report["oldHidden"]["numbers"]["markedCells"] == 0.0


# ───────────── no test can pay (PIN-22) ─────────────

def test_the_provider_key_and_the_network_are_blocked_under_pytest(monkeypatch):
    monkeypatch.setenv(ev.KEY_ENV, "a made-up key")
    for blocked in (ev._provider_key, ev._http_client):
        with pytest.raises(ev.EvalError, match="no test may make a paid call"):
            blocked()
    with pytest.raises(RuntimeError, match="network"):
        socket.create_connection(("127.0.0.1", 9))


def test_a_process_that_a_test_starts_cannot_pay_either():
    code = ("import os, sys; sys.path.insert(0, sys.argv[1]); import sheet_eval as ev\n"
            "os.environ[ev.KEY_ENV] = 'a made-up key'; print(ev.LEDGER)\n"
            "try: ev._http_client()\n"
            "except ev.EvalError as e: print(e)")
    out = subprocess.run([sys.executable, "-c", code, str(JP)], capture_output=True, text=True,
                         check=True).stdout
    assert "no test may make a paid call" in out
    assert str(Path.home() / ".cache") not in out and "sheet_eval_tests_" in out


def test_the_ledger_and_the_journal_sit_in_a_temp_folder():
    assert "sheet_eval_tests_" in str(ev.LEDGER)
    assert os.environ["SHEET_EVAL_LEDGER"] == str(ev.LEDGER)


# ───────────── the final run ─────────────

def _no_run(*args, **kwargs):
    raise AssertionError("run was called")


def test_run_final_refuses_when_the_report_covers_the_deciding_group(final, capsys):
    final.patch.setattr(ev, "run", _no_run)
    assert ev.main(["run", "--final", "--confirm-paid-run"], sheets_dir=final.folder) == 1
    assert "the final run runs once" in capsys.readouterr().err


def test_the_deploy_doc_names_no_run_that_clears_a_changed_bound_value(final, capsys):
    """docs/deploy.md says what each command does after a change to a bound value. The doc's
    phrases are compared with what the commands print."""
    bullet = _deploy_doc_bullet()
    assert "until a new" not in bullet
    key = ev.sheet_folder(ev.DECIDING[0], final.folder) / ev.KEY_FILE_NAME
    scored = key.read_bytes()
    key.write_bytes(scored + b" ")
    final.patch.setattr(ev, "run", _no_run)
    final.patch.setattr(ev, "_http_client", _no_run)
    assert not final.check()[0]
    for command, phrase in ((["run", "--final", "--confirm-paid-run"], "the final run runs once"),
                            (["rescore"], "the saved outputs do not count")):
        assert ev.main(command, sheets_dir=final.folder) == 1
        assert phrase in capsys.readouterr().err
        assert f"`{' '.join(command[:2 if command[0] == 'run' else 1])}` refuses, because " \
               f"{phrase}" in bullet
    key.write_bytes(scored)
    assert final.check()[0]
    assert "Only the value that the report scored passes" in bullet


def test_run_final_needs_the_confirm_flag(lab, capsys):
    lab.patch.setattr(ev, "run", _no_run)
    assert ev.main(["run", "--final"], sheets_dir=lab.folder) == 1
    assert "--confirm-paid-run" in capsys.readouterr().err


def test_the_final_run_starts_with_the_first_report_and_replaces_it(lab):
    model = FakeModel()
    assert ev.is_first_report(lab.report_path)
    assert lab.run(model) == 0
    assert ev.covers_deciding(_read(lab.report_path))
    assert sorted(model.made("read")) == sorted(model.made("judge")) == \
        sorted(ev.sheets_for("final"))
    record = _read(lab.folder / ev.RUN_RECORD_NAME)
    assert record["attempts"] == dict.fromkeys(ev.sheets_for("final"), 1)
    assert lab.spent() == pytest.approx(1.32)
    assert _read(lab.report_path)["spentUsd"] == pytest.approx(1.32)


def test_a_missing_report_stops_the_run(lab, capsys):
    lab.report_path.unlink()
    lab.patch.setattr(ev, "run", _no_run)
    assert lab.run(FakeModel()) == 1
    assert "restore it with git" in capsys.readouterr().err


LAST = ev.sheets_for("final")[-1]


def _one_by_one(lab: Lab) -> None:
    """Makes the run take one sheet at a time, so a stop falls at a known call."""
    real = ev.run
    lab.patch.setattr(ev, "run", lambda *args, **more: real(*args, workers=1, **more))


def test_a_stop_after_the_last_answer_costs_only_the_last_judge_call(lab):
    _one_by_one(lab)
    with pytest.raises(Stopped):
        lab.run(FakeModel(fail={("judge", LAST): [Stopped()]}))
    assert ev.is_first_report(lab.report_path)
    assert not (lab.folder / ev.RUN_RECORD_NAME).exists()
    again = FakeModel()
    assert lab.run(again) == 0
    assert again.calls == [("judge", LAST)]
    assert lab.check(require_final=True)[1][-1] == "FINAL_OK"


def test_a_restart_reads_only_the_sheets_with_no_answer(lab):
    _one_by_one(lab)
    sheets = ev.sheets_for("final")
    with pytest.raises(Stopped):
        lab.run(FakeModel(fail={("read", s): [Stopped()] for s in sheets[2:]}))
    again = FakeModel()
    assert lab.run(again) == 0
    assert again.made("read") == again.made("judge") == sheets[2:]
    attempts = _read(lab.folder / ev.RUN_RECORD_NAME)["attempts"]
    assert [attempts[s] for s in sheets[:3]] == [1, 1, 2]


def test_a_fresh_worktree_sees_the_earlier_reads(lab):
    """The journal sits beside the ledger, so a second worktree makes no second read. It needs
    no key, no ledger and no budget, because nothing is missing."""
    assert lab.run(FakeModel()) == 0
    first = _read(lab.report_path)
    lab.folder = lab.worktree("two")
    assert lab.journal.parent == lab.ledger.parent and not lab.report_path.samefile(
        lab.tmp / "one" / "sheets" / ev.REPORT_NAME)
    lab.ledger.unlink()
    model = FakeModel()
    lab.patch.setattr(ev, "FIRST_REPORT_SHA256", ev.file_sha256(lab.report_path))
    assert lab.run(model) == 0
    assert model.calls == []
    second = _read(lab.report_path)
    assert second["runId"] == first["runId"] and second["deciding"] == first["deciding"]
    assert lab.check(require_final=True)[0]


def _deep(levels: int) -> str:
    """A reply that is valid but for an unknown field, which holds [levels] nested lists."""
    doc = json.dumps({"sheets": [], "unread": [{"page": 1, "reason": "blurry"}]})
    return f'{doc[:-1]}, "x": {"[" * levels}{"]" * levels}}}'


@pytest.mark.parametrize(
    "reply", ["", "not json", '{"sheets": []}', '{"sheets": [{"items": 1}]}', _deep(100_000),
              _deep(900)],
    ids=["empty", "not-json", "no-records", "bad-items", "too-deep-to-read", "too-deep-to-write"])
def test_an_empty_or_broken_answer_is_the_one_read(lab, reply):
    sheet = ev.DECIDING[0]
    _one_by_one(lab)
    with pytest.raises(Stopped):
        lab.run(FakeModel({sheet: reply}, {("judge", LAST): [Stopped()]}))
    again = FakeModel()
    assert lab.run(again) == 0
    assert again.made("read") == []
    output = _read(lab.folder / ev.OUTPUTS_NAME / f"{sheet}.json")
    assert output["reply"] == reply and output["extraction"] is None and output["errors"]
    assert lab.check()[0]


def test_half_a_surrogate_pair_in_a_reply_is_saved_as_a_question_mark(lab):
    sheet = ev.DECIDING[0]
    doc = perfect_reply(sheet)
    # An unknown field passes through, and so does its name.
    doc["sheets"][0]["items"][0].update({"en": "a\ud83d", "x\ud83d": ["\U0001f600"]})
    reply = json.dumps(doc)
    assert r"a\ud83d" in reply
    assert lab.run(FakeModel({sheet: reply})) == 0
    output = _read(lab.folder / ev.OUTPUTS_NAME / f"{sheet}.json")
    item = output["extraction"]["sheets"][0]["items"][0]
    assert item["en"] == "a?" and item["x?"] == ["\U0001f600"] and output["reply"] == reply
    assert lab.check()[0]


def test_a_call_with_no_answer_runs_again_and_is_counted(lab, capsys):
    sheet = ev.DECIDING[0]
    busy, lost = ev.NoAnswer("HTTP 429", retry=True), ev.NoAnswer("no full reply", billed=True)
    model = FakeModel(fail={("read", sheet): [busy, lost]})
    # The first failure runs again at once. The second ends the run, and the others finish.
    assert lab.run(model) == 1
    assert f"{sheet}: " in capsys.readouterr().err
    assert model.made("read").count(sheet) == 2 and len(model.made("judge")) == 15
    # The lost call may still be billed, so the ledger counts its estimate.
    assert lab.spent() == pytest.approx(1.30 + ev.READ_COST_USD)
    again = FakeModel()
    assert lab.run(again) == 0
    assert again.calls == [("read", sheet), ("judge", sheet)]
    assert _read(lab.folder / ev.RUN_RECORD_NAME)["attempts"][sheet] == 3


def test_a_reply_with_no_message_is_no_answer(lab):
    ledger = ev._Ledger(lab.ledger, ev.SPEND_CAP_USD)
    replies = [{"error": "overloaded"}, {"choices": [{"message": {"content": None}}]}]
    answers = []
    text = ev._ask(lambda body: replies.pop(0), ledger, "a/b", "s", [], 1, 0.02,
                   on_answer=lambda text, cost: answers.append((text, cost)))
    # A message with no text is an answer. A reply with no cost counts as its estimate.
    assert text == "" and answers == [("", 0.02)]
    assert lab.spent() == pytest.approx(1.04)


class CutBody(io.BytesIO):
    """A reply body whose connection drops."""

    def read(self, *args):
        raise http.client.IncompleteRead(b"")


@pytest.mark.parametrize("code, body, retry, billed", [
    (400, io.BytesIO(b"why"), False, False), (429, io.BytesIO(b"why"), True, False),
    (499, io.BytesIO(b"why"), False, False), (500, io.BytesIO(b"why"), True, True),
    (502, CutBody(), True, True), (400, CutBody(), False, False)])
def test_an_http_error_is_no_answer_and_a_server_error_may_be_billed(
        monkeypatch, code, body, retry, billed):
    def refuse(request, timeout):
        raise urllib.error.HTTPError("u", code, "m", {}, body)
    monkeypatch.setattr(ev, "_provider_key", lambda: "a made-up key")
    monkeypatch.setattr(urllib.request, "urlopen", refuse)
    with pytest.raises(ev.NoAnswer, match=f"HTTP {code}") as stop:
        ev._http_client()({})
    assert (stop.value.retry, stop.value.billed) == (retry, billed)
    assert ("why" in str(stop.value)) != isinstance(body, CutBody)


def test_a_provider_reply_nested_too_deep_is_no_answer(monkeypatch):
    monkeypatch.setattr(ev, "_provider_key", lambda: "a made-up key")
    monkeypatch.setattr(urllib.request, "urlopen",
                        lambda request, timeout: io.BytesIO(b"[" * 100_000))
    with pytest.raises(ev.NoAnswer) as stop:
        ev._http_client()({})
    assert stop.value.billed


def test_a_change_after_an_answer_stops_the_run(lab, capsys):
    _one_by_one(lab)
    with pytest.raises(Stopped):
        lab.run(FakeModel(fail={("judge", LAST): [Stopped()]}))
    with open(lab.folder / "hidden-2" / ev.TRUE_BOXES_NAME, "a", encoding="utf-8") as f:
        f.write(" ")
    model = FakeModel()
    assert lab.run(model) == 1
    assert "a change of hidden-2/true_boxes.json" in capsys.readouterr().err
    assert model.calls == []


def test_a_change_before_any_answer_starts_a_new_run(lab):
    _one_by_one(lab)
    with pytest.raises(Stopped):
        lab.run(FakeModel(fail={("read", s): [Stopped()] for s in ev.sheets_for("final")}))
    with open(lab.folder / "hidden-2" / ev.TRUE_BOXES_NAME, "a", encoding="utf-8") as f:
        f.write(" ")
    assert lab.run(FakeModel()) == 0
    assert lab.check()[0]


def test_a_cut_journal_stops_the_run(lab, capsys):
    """A half-written answer is an answer, so the sheet must not be read again."""
    assert lab.run(FakeModel()) == 0
    lab.folder = lab.worktree("two")
    lab.journal.write_bytes(lab.journal.read_bytes()[:-5])
    model = FakeModel()
    assert lab.run(model) == 1
    assert "the last line is cut" in capsys.readouterr().err and model.calls == []


# ───────────── the budget (PIN-20) ─────────────

def _refused(lab: Lab, capsys, *args) -> str:
    model = FakeModel()
    assert lab.run(model, *args) == 1
    assert model.calls == []
    return capsys.readouterr().err


@pytest.mark.parametrize("args", [(), ("--tune",)], ids=["final", "tune"])
def test_a_paid_run_needs_a_ledger_that_knows_the_earlier_spend(lab, capsys, args):
    _write(lab.ledger, {"spentUsd": 0.5})
    assert "less than the $1.0000" in _refused(lab, capsys, *args)
    lab.ledger.unlink()
    assert "no spend ledger" in _refused(lab, capsys, *args)


@pytest.mark.parametrize("cost", ["NaN", "-1", "Infinity", "true"])
def test_a_cost_that_is_no_amount_counts_as_the_estimate(lab, cost):
    """json.loads accepts NaN, and a NaN in the ledger would pass every budget check."""
    reply = json.loads('{"choices": [{"message": {"content": "x"}}], "usage": {"cost": %s}}'
                       % cost)
    answers = []
    ev._ask(lambda body: reply, ev._Ledger(lab.ledger, ev.SPEND_CAP_USD), "a/b", "s", [], 1,
            0.02, on_answer=lambda text, cost: answers.append(cost))
    assert answers == [0.02]
    assert lab.spent() == pytest.approx(1.02)


@pytest.mark.parametrize("args", [(), ("--tune",)], ids=["final", "tune"])
@pytest.mark.parametrize("spent", ["NaN", "-1", "Infinity"])
def test_a_ledger_that_holds_no_amount_refuses_a_paid_run(lab, capsys, spent, args):
    _write(lab.ledger, {"spentUsd": float(spent)})
    assert "cannot read the spend ledger" in _refused(lab, capsys, *args)


def test_the_ledger_is_compared_at_the_places_the_report_keeps(lab):
    """The first run left 2.824653 in the ledger and 2.8247 in the report."""
    _write(lab.ledger, {"spentUsd": 2.824653})
    ev._Ledger(lab.ledger, ev.SPEND_CAP_USD).admit(2.8247, 1.0)


def test_a_run_that_the_budget_does_not_cover_stops_before_the_first_call(lab, capsys):
    whole = 16 * (ev.READ_COST_USD + ev.JUDGE_COST_USD)
    assert whole == pytest.approx(2.0)
    _write(lab.ledger, {"spentUsd": ev.SPEND_CAP_USD - whole + 0.01})
    assert "the budget does not cover" in _refused(lab, capsys)


def test_calls_that_run_together_stay_under_the_cap(lab):
    ledger = ev._Ledger(lab.ledger, 1.1)
    ledger.hold(0.06)
    with pytest.raises(ev.EvalError, match="the budget"):
        ledger.hold(0.06)
    ledger.settle(0.06, 0.01)
    ledger.hold(0.06)


def test_a_killed_run_leaves_its_open_calls_in_the_ledger(lab):
    ledger = ev._Ledger(lab.ledger, ev.SPEND_CAP_USD)
    ledger.hold(0.06)
    assert ev._Ledger(lab.ledger, ev.SPEND_CAP_USD).spent == pytest.approx(1.06)
    ledger.hold(0.03)
    ledger.settle(0.06, 0.01)
    # The second call is still open.
    assert ev._Ledger(lab.ledger, ev.SPEND_CAP_USD).spent == pytest.approx(1.04)
    ledger.settle(0.03, 0.02)
    assert lab.spent() == pytest.approx(1.03)


def test_a_second_paid_run_waits_for_the_lock(lab, capsys):
    with ev._paid_lock():
        assert "another paid run holds" in _refused(lab, capsys)
        assert "another paid run holds" in _refused(lab, capsys, "--tune")
    assert lab.run(FakeModel()) == 0


# ───────────── the practice run ─────────────

def test_a_practice_run_reads_no_hidden_sheet_and_writes_nothing_in_the_repo(lab, capsys):
    """PIN-24: the run works with every hidden folder and every hidden true box gone."""
    for sheet in ev.HELD_OUT:
        shutil.rmtree(lab.folder / sheet)
    shutil.rmtree(lab.folder / ev.DECIDING_FOLDER)
    boxes = _read(lab.folder / ev.TRUE_BOXES_NAME)
    _write(lab.folder / ev.TRUE_BOXES_NAME,
           {s: b for s, b in boxes.items() if s not in ev.HELD_OUT})
    before = {p: p.read_bytes() for p in lab.folder.rglob("*") if p.is_file()}
    model = FakeModel()
    assert lab.run(model, "--tune") == 0
    assert sorted(model.made("read")) == sorted(ev.sheets_for("tune"))
    assert {p: p.read_bytes() for p in lab.folder.rglob("*") if p.is_file()} == before
    assert not lab.journal.exists()
    out = capsys.readouterr().out
    assert '"share": 1.0' in out and '"badPagesListed": 2' in out
    assert len(list(lab.ledger.with_name("tune").glob("*.json"))) == 1


def test_a_practice_run_reads_each_sheet_again(lab):
    for _ in range(2):
        model = FakeModel()
        assert lab.run(model, "--tune") == 0
        assert len(model.made("read")) == 10


# ───────────── rescore ─────────────

def test_rescore_gives_the_same_report_with_no_model_call(final):
    final.patch.setattr(ev, "_http_client", _no_run)
    before = _read(final.report_path)
    assert ev.main(["rescore"], sheets_dir=final.folder) == 0
    assert _read(final.report_path) == before and final.check()[0]


def test_rescore_repairs_the_scores_from_the_saved_replies(final):
    name = f"{ev.OUTPUTS_NAME}/{ev.DECIDING[0]}.json"

    def drop_parts(output):
        for entry in output["extraction"]["sheets"][0]["items"]:
            entry.pop("part")
    before = _read(final.report_path)
    final.edit(drop_parts, name)
    assert not final.check()[0]
    assert ev.main(["rescore"], sheets_dir=final.folder) == 0
    assert _read(final.report_path) == before and final.check()[0]


def test_rescore_refuses_the_first_report_and_a_changed_key(lab, capsys):
    assert ev.main(["rescore"], sheets_dir=lab.folder) == 1
    assert "nothing to rescore" in capsys.readouterr().err
    assert lab.run(FakeModel()) == 0
    with open(lab.folder / "jlpt-02-counters" / ev.KEY_FILE_NAME, "a", encoding="utf-8") as f:
        f.write(" ")
    assert ev.main(["rescore"], sheets_dir=lab.folder) == 1
    assert "the key of jlpt-02-counters changed since" in capsys.readouterr().err


def test_rescore_stops_when_the_judge_read_other_records(final, capsys):
    final.edit(lambda output: output["lines"].pop(), f"{ev.OUTPUTS_NAME}/{ev.DECIDING[0]}.json")
    assert ev.main(["rescore"], sheets_dir=final.folder) == 1
    assert "its verdicts do not fit" in capsys.readouterr().err


# ───────────── the reply, as the function reads it ─────────────

def test_a_reply_gets_the_page_repairs_that_extract_js_makes():
    """The expected values are what extract.js's stampPages gives."""
    doc = {"sheets": [{"parts": [{"id": "a", "page": 3, "pair": ["x", "1-y"]}],
                       "items": [{"part": "a", "pairKey": "x", "picture": {"page": 9}}]}],
           "unread": [{"page": 2, "reason": "damaged"}]}
    assert ev._stamp_pages(copy.deepcopy(doc), pages=1) == {
        "sheets": [{"parts": [{"id": "1-a", "page": 1, "pair": ["1-x", "1-y"]}],
                    "items": [{"part": "1-a", "pairKey": "1-x", "picture": {"page": 1}}]}],
        "unread": [{"page": 1, "reason": "unclear"}]}
    assert ev._stamp_pages(copy.deepcopy(doc), pages=3) == {
        "sheets": [{"parts": [{"id": "3-a", "page": 3, "pair": ["3-x", "3-1-y"]}],
                    "items": [{"part": "3-a", "pairKey": "3-x"}]}],
        "unread": [{"page": 2, "reason": "unclear"}]}


@pytest.mark.parametrize("source", ["file", "photo", None])
def test_the_page_sources_that_the_model_writes_are_dropped_as_extract_js_does(source):
    page = {"page": 2, "reason": "blurry"}
    text = json.dumps({"sheets": [], "pages": [{"page": 1}],
                       "unread": [{**page, "source": source}]})
    assert ev.read_reply(text, "s", pages=2) == ({"sheets": [], "unread": [page]}, [])


def test_a_reply_that_names_a_page_the_model_did_not_get_scores_as_nothing_found():
    text = json.dumps({"sheets": [], "unread": [{"page": 3, "reason": "blurry"}]})
    assert ev.read_reply(text, "s", pages=3)[1] == []
    doc, errors = ev.read_reply(text, "s", pages=2)
    assert doc is None and errors == ["'unread' names page 3, which the model did not get"]


# ───────────── the bar and the upload switch ─────────────


def test_the_bar_outcome_reads_the_recorded_result_and_the_upload_switch():
    """D20: a pass is fine either way; a recorded miss is fine only while upload stays off."""
    good = {"itemRecall": 0.9, "itemPrecision": 0.95, "judgeWrong": 0.01, "markedCells": 1.0}
    bad = {**good, "itemRecall": 0.5}
    assert ev.bar_outcome("pass", good, upload_ready=True) == (True, "PASS")
    assert ev.bar_outcome("pass", good, upload_ready=False) == (True, "PASS")
    assert ev.bar_outcome("miss", bad, upload_ready=False) == (True, "MISS: upload stays off")
    ok, message = ev.bar_outcome("miss", bad, upload_ready=True)
    assert not ok and "kSheetUploadReady" in message
    # The recorded result must be the one the numbers give.
    assert not ev.bar_outcome("pass", bad, upload_ready=False)[0]
    assert not ev.bar_outcome("miss", good, upload_ready=False)[0]
    assert ev.bar_outcome("maybe", good, upload_ready=False) == (
        False, "the report's bar is 'maybe', not 'pass' or 'miss'")
