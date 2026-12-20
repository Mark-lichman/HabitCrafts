"""The sheet extraction eval (plan 2026-12-16-sheet-upload-and-extraction, Task 16, D18, D19,
D20, PIN-18, PIN-19, PIN-20, End state 14).

Every test here runs offline: it scores made-up extractions and the recorded outputs of the
final run, and runs `check` on the committed report, so CI runs it with requirements-test.txt
alone.
"""

from __future__ import annotations

import copy
import json
import subprocess
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import lean  # noqa: E402
import sheet_eval as ev  # noqa: E402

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


def test_tune_scores_only_the_eight_tuning_sheets():
    tune = ev.sheets_for("tune")
    assert len(tune) == 8
    assert not set(tune) & set(ev.HELD_OUT)
    assert sorted(ev.sheets_for("final")) == sorted(ev.all_sheets())
    assert len(ev.all_sheets()) == 12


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


def test_run_final_refuses_when_the_report_exists(capsys):
    """The final run runs once (D19): the committed report makes main refuse before run."""
    assert REPORT.exists()
    assert ev.main(["run", "--final"]) == 1
    assert "the final run runs once" in capsys.readouterr().err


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
    assert message.endswith("[row, column, reason] when the page says why.\n")


def test_check_and_the_tests_import_no_model_client():
    code = ("import sys; sys.path.insert(0, sys.argv[1]); import sheet_eval; "
            "print(sorted(m for m in ('urllib.request', 'http.client', 'requests', 'openai') "
            "if m in sys.modules))")
    out = subprocess.run([sys.executable, "-c", code, str(JP)], capture_output=True, text=True,
                         check=True)
    assert out.stdout.strip() == "[]"


# ───────────── the committed report ─────────────

def test_check_passes_on_the_committed_report():
    """End state 14: the committed report meets the bar or records a miss while upload stays
    off, and its hashes match the committed prompt and keys."""
    result = subprocess.run([sys.executable, str(JP / "sheet_eval.py"), "check", str(REPORT)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def test_the_committed_report_scores_the_recorded_outputs():
    report = json.loads(REPORT.read_text(encoding="utf-8"))
    rescored = ev.score_recorded(SHEETS)
    assert rescored["heldOut"] == report["heldOut"]["numbers"]
    assert rescored["tuning"] == report["tuning"]["numbers"]
    assert set(report["keySha256"]) == set(ev.all_sheets())


def _report() -> dict:
    return json.loads(REPORT.read_text(encoding="utf-8"))


def _check(tmp_path, report: dict, upload_ready: bool = False) -> tuple[bool, list[str]]:
    path = tmp_path / "eval_report.json"
    path.write_text(json.dumps(report), encoding="utf-8")
    step = tmp_path / "material_step.dart"
    step.write_text(f"const bool kSheetUploadReady = {str(upload_ready).lower()};\n",
                    encoding="utf-8")
    return ev.check(path, sheets_dir=SHEETS, material_step=step)


def test_check_fails_when_the_prompt_hash_differs(tmp_path):
    report = _report()
    report["promptSha256"] = "0" * 64
    ok, messages = _check(tmp_path, report)
    assert not ok and any("prompt.md" in m for m in messages)


def test_check_fails_when_a_key_hash_differs(tmp_path):
    report = _report()
    report["keySha256"]["jlpt-02-counters"] = "0" * 64
    ok, messages = _check(tmp_path, report)
    assert not ok and any("jlpt-02-counters" in m for m in messages)


def test_check_fails_when_the_judge_shares_the_extractor_vendor(tmp_path):
    report = _report()
    report["judge"] = ev.vendor(report["extractor"]) + "/another-model"
    ok, messages = _check(tmp_path, report)
    assert not ok and any("vendor" in m for m in messages)


def test_check_fails_when_the_held_out_numbers_are_edited(tmp_path):
    report = _report()
    report["heldOut"]["numbers"]["itemRecall"] = 1.0 if \
        report["heldOut"]["numbers"]["itemRecall"] != 1.0 else 0.5
    ok, messages = _check(tmp_path, report)
    assert not ok and any("recorded outputs" in m for m in messages)


def test_check_fails_below_the_bar_unless_a_miss_is_recorded_with_upload_off(tmp_path):
    report = _report()
    numbers = report["heldOut"]["numbers"]
    passed = ev.meets_bar(numbers)
    # A report that claims the other outcome fails.
    claim = copy.deepcopy(report)
    claim["bar"] = "miss" if passed else "pass"
    ok, messages = _check(tmp_path, claim)
    assert not ok and any("bar" in m for m in messages)
    # A recorded miss passes only while upload stays off.
    if not passed:
        assert _check(tmp_path, report, upload_ready=False)[0]
        ok, messages = _check(tmp_path, report, upload_ready=True)
        assert not ok and any("kSheetUploadReady" in m for m in messages)
    else:
        assert _check(tmp_path, report, upload_ready=True)[0]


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
    assert not ev.bar_outcome("maybe", good, upload_ready=False)[0]
