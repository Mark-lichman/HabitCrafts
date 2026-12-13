"""The starter course (plan 2026-12-11-onboarding, Task 6, D6, A1).

starter_kana.py writes assets/jsons/starter_course/jp_lessons.json: the hiragana lessons by
row, then the katakana lessons by row. Each character is a word item: its kana is the
character, and its gloss is its sound in romaji ("the sound a"). These tests pin that shape
and prove the checked-in file equals a fresh run of the script.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))

import starter_kana  # noqa: E402

ASSET = HERE.parents[2] / "assets" / "jsons" / "starter_course" / "jp_lessons.json"

# The 46 base characters of each script: no dakuten, no small kana, no obsolete ゐ or ゑ.
HIRAGANA_46 = set(
    "あいうえお かきくけこ さしすせそ たちつてと なにぬねの はひふへほ まみむめも"
    " やゆよ らりるれろ わを ん".replace(" ", ""))
KATAKANA_46 = set(
    "アイウエオ カキクケコ サシスセソ タチツテト ナニヌネノ ハヒフヘホ マミムメモ"
    " ヤユヨ ラリルレロ ワヲ ン".replace(" ", ""))
ROMAJI = re.compile(r"^[a-z]+$")
GLOSS = re.compile(r"^the sound ([a-z]+)$")


def _doc() -> dict:
    return json.loads(ASSET.read_text(encoding="utf-8"))


def _items(doc: dict) -> list[dict]:
    return [item for lesson in doc["lessons"] for item in lesson["items"]]


def test_the_base_sets_hold_46_each():
    assert len(HIRAGANA_46) == 46
    assert len(KATAKANA_46) == 46


def test_every_base_character_of_each_script_appears_once():
    kana = [item["kana"] for item in _items(_doc())]
    hira = [k for k in kana if k in HIRAGANA_46]
    kata = [k for k in kana if k in KATAKANA_46]
    assert sorted(hira) == sorted(HIRAGANA_46)
    assert sorted(kata) == sorted(KATAKANA_46)
    assert len(kana) == 92, "the file holds only the 92 base characters"


def test_hiragana_lessons_come_first_then_katakana_by_row():
    lessons = _doc()["lessons"]
    assert len(lessons) == 20
    scripts = [
        "hira" if all(i["kana"] in HIRAGANA_46 for i in l["items"]) else
        "kata" if all(i["kana"] in KATAKANA_46 for i in l["items"]) else "mixed"
        for l in lessons
    ]
    assert scripts == ["hira"] * 10 + ["kata"] * 10
    assert [i["kana"] for i in lessons[0]["items"]] == list("あいうえお")
    assert [i["kana"] for i in lessons[1]["items"]] == list("かきくけこ")
    assert [i["kana"] for i in lessons[9]["items"]] == list("わをん")
    assert [i["kana"] for i in lessons[10]["items"]] == list("アイウエオ")
    assert [i["kana"] for i in lessons[19]["items"]] == list("ワヲン")


def test_every_item_is_a_word_whose_reading_is_romaji():
    for item in _items(_doc()):
        assert set(item) == {"id", "kana", "gloss"}, item
        match = GLOSS.match(item["gloss"])
        assert match, f'{item["kana"]}: gloss "{item["gloss"]}" is not "the sound <romaji>"'
        assert ROMAJI.match(match.group(1))
    first = _items(_doc())[0]
    assert first["gloss"] == "the sound a"


def test_a_character_and_its_twin_share_one_sound():
    by_kana = {i["kana"]: i["gloss"] for i in _items(_doc())}
    for h, k in zip("あしちつふんを", "アシチツフンヲ"):
        assert by_kana[h] == by_kana[k]
    assert by_kana["し"] == "the sound shi"
    assert by_kana["つ"] == "the sound tsu"
    assert by_kana["ふ"] == "the sound fu"


def test_item_ids_are_unique_and_never_look_like_a_course_word():
    ids = [i["id"] for i in _items(_doc())]
    assert len(ids) == len(set(ids))
    for item_id in ids:
        assert not re.match(r"^L\d", item_id), item_id


def test_lesson_numbers_sort_before_lesson_1_in_file_order():
    numbers = [l["lesson"] for l in _doc()["lessons"]]
    assert all(isinstance(n, int) and n < 1 for n in numbers)
    assert numbers == sorted(numbers)
    assert len(set(numbers)) == len(numbers)


def test_the_counts_match_the_lessons():
    doc = _doc()
    assert doc["lessonCount"] == len(doc["lessons"])
    assert doc["itemCount"] == len(_items(doc))
    assert doc["missingLessons"] == []


def test_the_course_name_never_says_kana():
    assert "kana" not in _doc()["course"].lower()


def test_the_file_equals_a_fresh_script_run(tmp_path):
    out = tmp_path / "jp_lessons.json"
    starter_kana.main(["--out", str(out)])
    # A Windows checkout with core.autocrlf gives the file CRLF line ends, so the compare
    # reads both files with their line ends made one.
    fresh = out.read_bytes().replace(b"\r\n", b"\n")
    checked_in = ASSET.read_bytes().replace(b"\r\n", b"\n")
    assert fresh == checked_in
