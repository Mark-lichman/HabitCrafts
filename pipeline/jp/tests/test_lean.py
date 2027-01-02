"""The lean contract on the made-up course (plan 2026-12-16-lessons-and-learning-tree, Task 3,
D16, End state 11).

The extraction model writes lean records: items, examples, patterns and tables. lean.py checks
them and builds, in code, what a lesson's tries need: tiles from an example's spaces, hiragana
from its braces (ruby.kana_of), romaji, word choices from the same sheet, and table tries from
the marked cells. These cases read tests/fixtures/course/jp_lessons_lean.json in place, the
file the Dart reader parses too (Task 4), so both sides share one fixture. The fixture path is
fixed here, not read from JP_COURSE_DIR, so a real course folder never changes these pins.
"""

from __future__ import annotations

import copy
import html
import json
import re
import shutil
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import course_upload  # noqa: E402
import lean  # noqa: E402
from ruby import kana_of, plain_of  # noqa: E402

COURSE = Path(__file__).parent / "fixtures" / "course"
LEAN = COURSE / lean.LEAN_FILE
LESSON_DOC = JP.parents[1] / "docs" / "japanese-lessons.md"


@pytest.fixture
def doc() -> dict:
    return json.loads(LEAN.read_text(encoding="utf-8"))


def _sheet(built: dict, sheet_id: str) -> dict:
    return next(s for s in built["sheets"] if s["id"] == sheet_id)


def _example(built: dict, text: str) -> dict:
    return next(e for s in built["sheets"] for e in s["examples"] if e["text"] == text)


def test_the_file_name_is_the_one_the_upload_sends():
    assert lean.LEAN_FILE == "jp_lessons_lean.json"


def test_the_made_up_course_has_valid_lean_records(doc):
    assert lean.errors(doc) == []
    assert lean.load(LEAN) == doc


def test_lean_items_share_the_made_up_course_ids_and_readings(doc):
    # The lean file and jp_lessons.json describe one made-up course: a word in both keeps
    # one id and one reading, so the app joins them without a second key.
    words = {w["id"]: w for l in json.loads(
        (COURSE / "jp_lessons.json").read_text(encoding="utf-8"))["lessons"] for w in l["items"]}
    shared = [i for s in doc["sheets"] for i in s["items"] if i["id"] in words]
    assert {i["id"] for i in shared} == set(words)
    for item in shared:
        assert item["kana"] == words[item["id"]]["kana"], item["id"]


def test_tiles_are_the_examples_phrases_split_at_its_spaces(doc):
    built = lean.build(doc)
    ex = _example(built, "水{みず}を 飲{の}みます。")
    assert [t["text"] for t in ex["tiles"]] == ["水を", "飲みます。"]
    assert [t["ruby"] for t in ex["tiles"]] == ["水{みず}を", "飲{の}みます。"]
    assert [t["kana"] for t in ex["tiles"]] == ["みずを", "のみます。"]
    for s in built["sheets"]:
        for e in s["examples"]:
            # The tiles join back to the sentence as printed.
            assert "".join(t["text"] for t in e["tiles"]) == e["plain"]
            assert len(e["tiles"]) == len(e["text"].split())


def test_hiragana_comes_from_the_braces_by_kana_of(doc):
    built = lean.build(doc)
    for s in built["sheets"]:
        for e in s["examples"]:
            assert e["kana"] == kana_of(e["text"]).replace(" ", "")
            assert e["plain"] == plain_of(e["text"]).replace(" ", "")
            assert not lean.HAS_KANJI.search(e["kana"])
    assert _example(built, "頭{あたま}が いたいんです。")["kana"] == "あたまがいたいんです。"


def test_romaji_is_built_per_tile_and_reads_a_closing_wa_and_o(doc):
    built = lean.build(doc)
    assert _example(built, "水{みず}を 飲{の}みます。")["romaji"] == "mizuo nomimasu."
    assert _example(built, "わたしは 犬{いぬ}が すきです。")["romaji"] == \
        "watashiwa inuga sukidesu."
    assert _example(built, "なにを 飲{の}みますか。")["romaji"] == "nanio nomimasuka."
    items = {i["id"]: i for i in _sheet(built, "L02")["items"]}
    assert items["L02_00"]["romaji"] == "neko"
    assert items["w.nomu"]["romaji"] == "nomimasu"
    # A word is read as written: only a tile's closing は or へ is a particle.
    assert lean.romaji_of("はは") == "haha"
    assert lean.romaji_of("わたしは") == "watashiha"
    assert lean.romaji_of("わたしは", tile=True) == "watashiwa"
    assert lean.romaji_of("うちへ", tile=True) == "uchie"
    assert lean.romaji_of("は", tile=True) == "ha"


def test_a_tile_reads_a_printed_closing_wa_and_e_but_never_one_in_braces():
    def tile_romaji(text: str) -> list[str]:
        return [t["romaji"] for t in lean._tiles(text)]
    # A は or へ in braces is the word's reading.
    assert tile_romaji("母{はは}。") == ["haha."]
    assert tile_romaji("母{はは}") == ["haha"]
    assert tile_romaji("上{うえ}へ") == ["uee"]
    # A printed は or へ, before punctuation or not, is the particle.
    assert tile_romaji("わたしは") == ["watashiwa"]
    assert tile_romaji("母{はは}は。") == ["hahawa."]
    assert tile_romaji("うちへ。") == ["uchie."]
    assert tile_romaji("母{はは}が") == ["hahaga"]


def _phrase(kana: str, kind: str = "phrase") -> dict:
    return {"kind": kind, "surface": kana, "kana": kana, "en": f"en {kana}"}


@pytest.mark.parametrize("kana", ["○○をください。", "○○はどこですか？", "○○を ください"])
def test_a_phrase_frame_with_its_slot_and_sentence_marks_passes_the_check(doc, kana):
    # Ruling (a), 2026-12-17: the slot mark ○ and the marks 。 and ？ upload as printed.
    doc["sheets"][0]["items"].append(_phrase(kana))
    assert lean.errors(doc) == []
    built = lean.build(doc)["sheets"][0]["items"][-1]
    assert built["kana"] == kana
    assert built["romaji"].startswith("○○")


@pytest.mark.parametrize("kana", ["○○", "。", "○？", "○○を猫", "○○をkudasai", "○○を!"])
def test_the_item_kana_check_keeps_every_other_rule(doc, kana):
    # Only the three marks join the kana set: marks alone, a kanji, Latin or another mark
    # still fail.
    doc["sheets"][0]["items"].append(_phrase(kana))
    assert any("'kana' is not kana" in e for e in lean.errors(doc)), kana


def test_a_phrase_reads_a_closing_wa_and_e_and_a_word_reads_as_written(doc):
    # Ruling (b), 2026-12-17: a phrase reads a closing は or へ as wa or e, as a tile does.
    doc["sheets"][0]["items"] += [_phrase("こんにちは"), _phrase("こんばんは。"),
                                  _phrase("うちへ"), _phrase("はは", kind="vocabulary"),
                                  _phrase("わたしは", kind="vocabulary")]
    romaji = {i["kana"]: (i["kind"], i["romaji"])
              for i in lean.build(doc)["sheets"][0]["items"]}
    assert romaji["こんにちは"] == ("phrase", "konnichiwa")
    assert romaji["こんばんは。"] == ("phrase", "konbanwa.")
    assert romaji["うちへ"] == ("phrase", "uchie")
    # A word ending in は still reads ha.
    assert romaji["はは"] == ("vocabulary", "haha")
    assert romaji["わたしは"] == ("vocabulary", "watashiha")


def test_speakers_stay_on_their_lines(doc):
    built = lean.build(doc)
    assert _example(built, "なにを 飲{の}みますか。")["speaker"] == "staff"
    assert _example(built, "水{みず}を ください。")["speaker"] == "you"
    assert _example(built, "水{みず}を 飲{の}みます。")["speaker"] is None


def test_word_choices_come_from_the_same_sheet(doc):
    built = lean.build(doc)
    for s, source in zip(built["sheets"], doc["sheets"]):
        own = {(i["kana"], i["en"]) for i in source["items"]}
        for item in s["items"]:
            choices = item["choices"]
            # The answer first, then other words of this sheet, never another sheet's.
            assert choices[0] == {"id": item["id"], "kana": item["kana"], "en": item["en"]}
            assert {(c["kana"], c["en"]) for c in choices} <= own
            assert len({c["en"] for c in choices}) == len(choices)
            assert len(choices) == min(lean.CHOICES, len(own))
    l02 = {i["id"]: i for i in _sheet(built, "L02")["items"]}
    # Same kind first, in sheet order after the item: the counter is the last pick.
    assert [c["id"] for c in l02["L02_00"]["choices"]] == ["L02_00", "L02_01", "w.nomu", "L02_inu"]
    assert [c["id"] for c in l02["L02_mizu"]["choices"]] == ["L02_mizu", "L02_00", "L02_01", "w.nomu"]
    assert [c["id"] for c in l02["L02_hon"]["choices"]] == ["L02_hon", "L02_00", "L02_01", "w.nomu"]
    l03 = {i["id"]: i for i in _sheet(built, "L03")["items"]}
    assert [c["id"] for c in l03["L03_ame"]["choices"]] == ["L03_ame", "L03_kaze"]


def test_table_tries_come_from_the_marked_cells(doc):
    # Contract v2 (D13): the other choices come from the marked cell's own column only, so
    # いちまい and さんまい of the まい column never stand beside a ほん answer.
    built = lean.build(doc)
    tries = _sheet(built, "L02")["tableTries"]
    assert tries == [
        {"table": 0, "row": 1, "col": 1, "prompt": ["1", "ほん"], "answer": "いっぽん",
         "choices": ["いっぽん", "にほん"]},
        {"table": 0, "row": 3, "col": 1, "prompt": ["3", "ほん"], "answer": "さんぼん",
         "choices": ["さんぼん", "にほん"]},
    ]
    assert _sheet(built, "L03")["tableTries"] == []


@pytest.mark.parametrize("cells, marked", [
    # The only body cell is the marked one.
    ([["", "ほん"], ["1", "いっぽん"]], [[1, 1]]),
    # The other body cells of the row and column are marked too.
    ([["", "ほん", "まい"], ["1", "いっぽん", "いちまい"]], [[1, 1], [1, 2]]),
    # The other body cell of the column repeats the answer.
    ([["", "ほん"], ["1", "いっぽん"], ["2", "いっぽん"]], [[1, 1]]),
    # The other body cell of the column repeats the answer once its braces are dropped.
    ([["", "本"], ["1", "一本{いっぽん}"], ["2", "一本"]], [[1, 1]]),
    # The only other choices sit in the marked cell's row, in another column.
    ([["", "ほん", "まい"], ["1", "いっぽん", "いちまい"]], [[1, 1]]),
])
def test_a_marked_cell_with_no_other_choice_gets_no_try(doc, cells, marked):
    doc["sheets"][0]["tables"] = [{"cells": cells, "marked": marked}]
    assert lean.errors(doc) == []
    assert lean.build(doc)["sheets"][0]["tableTries"] == []


def test_a_marked_cell_with_one_other_choice_gets_a_try(doc):
    doc["sheets"][0]["tables"] = [{"cells": [["", "ほん", "まい"], ["1", "いっぽん", "いちまい"],
                                             ["2", "にほん", "にまい"]],
                                   "marked": [[1, 1]]}]
    assert lean.build(doc)["sheets"][0]["tableTries"] == [
        {"table": 0, "row": 1, "col": 1, "prompt": ["1", "ほん"], "answer": "いっぽん",
         "choices": ["いっぽん", "にほん"]},
    ]


def test_patterns_pass_through_with_their_key(doc):
    built = lean.build(doc)
    assert [p["key"] for p in _sheet(built, "L02")["patterns"]] == ["を", "んです"]


def test_the_build_is_the_same_every_time(doc):
    assert lean.build(doc) == lean.build(copy.deepcopy(doc))
    # The build never changes its input.
    before = copy.deepcopy(doc)
    lean.build(doc)
    assert doc == before


def test_an_unknown_kind_and_an_unknown_field_stay_opaque(doc):
    doc["sheets"][0]["items"][0]["kind"] = "symbol-from-a-later-build"
    doc["sheets"][0]["items"][0]["level"] = "N5"
    assert lean.errors(doc) == []
    item = lean.build(doc)["sheets"][0]["items"][0]
    assert item["kind"] == "symbol-from-a-later-build"
    assert item["level"] == "N5"


def _edit(doc: dict, path: str, value) -> dict:
    """[doc] with the value at the dotted [path] replaced (a missing value deletes it)."""
    doc = copy.deepcopy(doc)
    *head, last = path.split(".")
    node = doc
    for key in head:
        node = node[int(key)] if isinstance(node, list) else node[key]
    if isinstance(node, list):
        node[int(last)] = value
    elif value is MISSING:
        del node[last]
    else:
        node[last] = value
    return doc


MISSING = object()


def test_a_reading_in_katakana_passes_and_a_bad_reading_is_named_once(doc):
    assert lean.errors(_edit(doc, "sheets.0.examples.0.text", "水{ミズ}を 飲{の}みます。")) == []
    for text in ("水{水}を のみます。", "水{}を のみます。"):
        found = lean.errors(_edit(doc, "sheets.0.examples.0.text", text))
        assert len(found) == 1, found


@pytest.mark.parametrize("path, value, reason", [
    ("sheets", {}, "'sheets'"),
    ("sheets.0.id", "", "'id'"),
    ("sheets.1.id", "L02", "twice"),
    ("sheets.0.items.0.kind", "", "'kind'"),
    ("sheets.0.items.0.surface", MISSING, "'surface'"),
    ("sheets.0.items.0.kana", "猫", "'kana'"),
    ("sheets.0.items.0.en", " ", "'en'"),
    ("sheets.0.examples.0.text", "水を 飲{の}みます。", "no reading"),
    ("sheets.0.examples.0.text", "みず{みず}を のみます。", "does not follow a kanji"),
    ("sheets.0.examples.0.text", "水{水}を のみます。", "holds a kanji"),
    ("sheets.0.examples.0.text", "水{mizu}を 飲{の}みます。", "not kana"),
    ("sheets.0.examples.0.en", MISSING, "'en'"),
    ("sheets.0.examples.2.speaker", "waiter", "'speaker'"),
    ("sheets.0.patterns.0.key", "", "'key'"),
    ("sheets.0.tables.0.marked", [[0, 1]], "label"),
    ("sheets.0.tables.0.marked", [[1, 0]], "label"),
    ("sheets.0.tables.0.marked", [[9, 1]], "outside"),
    ("sheets.0.tables.0.marked", [[1, 1], [1, 1]], "twice"),
    ("sheets.0.tables.0.marked", [["1", 1]], "row and column"),
    ("sheets.0.tables.0.cells", [["", "ほん"], ["1"]], "row"),
])
def test_a_broken_record_is_named(doc, path, value, reason):
    found = lean.errors(_edit(doc, path, value))
    assert found, f"{path}={value!r} passed"
    assert any(reason in e for e in found), found
    with pytest.raises(lean.LeanRefused):
        lean.build(_edit(doc, path, value))


def test_a_marked_empty_cell_is_refused(doc):
    doc["sheets"][0]["tables"][0]["cells"][2][2] = ""
    doc["sheets"][0]["tables"][0]["marked"] = [[2, 2]]
    assert any("empty" in e for e in lean.errors(doc))


# No try gives its answer away (plan 2026-12-16-lessons-and-learning-tree, Task 25, D18 to
# D20, End state 17). The made-up course gains a same-kana pair that merges, a same-kana
# pair that stays two, a pattern keyed on its fixed tail, and a staff line about a hospital.
# test/lesson_try_fairness_test.dart adds the same records and pins the same results.

FAIR_ITEMS = [
    {"id": "L02_shippai", "kind": "vocabulary", "surface": "失敗します", "kana": "しっぱいします",
     "en": "to fail"},
    {"id": "L02_shippai2", "kind": "vocabulary", "surface": "失敗します", "kana": "しっぱいします",
     "en": "to fail an exam"},
    {"id": "L02_miru", "kind": "vocabulary", "surface": "見ます", "kana": "みます", "en": "to see"},
    {"id": "L02_shin", "kind": "vocabulary", "surface": "診ます", "kana": "みます",
     "en": "to examine"},
]
FAIR_PATTERN = {"pattern": "Vた ほうが いいです", "explain": "Gives advice.", "key": "いいです"}
FAIR_EXAMPLES = [
    {"text": "早{はや}く 寝{ね}た ほうが いいです。", "en": "You should go to bed early."},
    {"text": "病院{びょういん}へ 行{い}った ほうが いいです。", "en": "You should go to the hospital."},
    {"text": "病院{びょういん}は どこですか。", "en": "Where is the hospital?", "speaker": "staff"},
]


def _fair(doc: dict) -> dict:
    """The made-up course with the Task 25 records added to its sheet L02."""
    doc = copy.deepcopy(doc)
    sheet = doc["sheets"][0]
    sheet["items"] += copy.deepcopy(FAIR_ITEMS)
    sheet["patterns"].append(copy.deepcopy(FAIR_PATTERN))
    sheet["examples"] += copy.deepcopy(FAIR_EXAMPLES)
    return doc


def test_the_added_records_are_valid_lean_records(doc):
    assert lean.errors(_fair(doc)) == []


def test_two_items_with_one_kana_and_one_surface_merge_into_one_with_both_meanings(doc):
    # D18: しっぱいします "to fail" and しっぱいします "to fail an exam" showed as two
    # identical rows. They are one item, first in sheet order, its meanings joined.
    items = _sheet(lean.build(_fair(doc)), "L02")["items"]
    merged = [i for i in items if i["kana"] == "しっぱいします"]
    assert len(merged) == 1
    assert merged[0]["id"] == "L02_shippai"
    assert merged[0]["en"] == "to fail; to fail an exam"
    assert merged[0]["choices"][0] == {"id": "L02_shippai", "kana": "しっぱいします",
                                       "en": "to fail; to fail an exam"}
    assert "L02_shippai2" not in {i["id"] for i in items}


def test_two_items_with_one_kana_and_two_surfaces_stay_two_and_never_choose_each_other(doc):
    items = {i["id"]: i for i in _sheet(lean.build(_fair(doc)), "L02")["items"]}
    assert items["L02_miru"]["en"] == "to see"
    assert items["L02_shin"]["en"] == "to examine"
    for a, b in (("L02_miru", "L02_shin"), ("L02_shin", "L02_miru")):
        assert b not in {c["id"] for c in items[a]["choices"]}


def test_the_made_up_course_has_no_warning(doc):
    # を and んです sit inside a phrase that changes: no fixed tail.
    assert lean.warnings(doc) == []


def test_a_key_that_is_the_fixed_tail_of_every_example_is_warned(doc):
    # D19: the blank fell on いいです, which every example ends with, so the try tested a
    # fixed phrase, not the rule.
    found = lean.warnings(_fair(doc))
    assert len(found) == 1, found
    assert "sheet L02 pattern 2" in found[0]
    assert "'いいです'" in found[0]
    assert "fixed tail" in found[0]
    # A warning never refuses the records.
    assert lean.errors(_fair(doc)) == []
    lean.build(_fair(doc))


@pytest.mark.parametrize("key, warned", [
    ("ほうが いいです", True),    # the whole fixed tail, two phrases
    ("いいです", True),
    ("た ほうが いいです", False),  # starts inside a phrase that changes
    ("です", False),               # ends a phrase, but starts inside it
])
def test_the_fixed_tail_check_reads_whole_phrases(doc, key, warned):
    fair = _fair(doc)
    fair["sheets"][0]["patterns"][2]["key"] = key
    assert bool(lean.warnings(fair)) == warned, key


def test_an_alternative_in_keys_that_is_the_fixed_tail_of_every_example_is_warned(doc):
    # The app's builder blanks a key or any of its keys (p.allKeys), so an alternative that is
    # the fixed tail of every example that holds it gives the same answer away.
    fair = _fair(doc)
    fair["sheets"][0]["patterns"][2].update({"key": "ほうが", "keys": ["た", "いいです"]})
    found = lean.warnings(fair)
    assert len(found) == 1, found
    assert "sheet L02 pattern 2" in found[0]
    assert "'いいです'" in found[0]
    assert "'ほうが'" not in found[0]
    assert lean.errors(fair) == []
    # With no alternative on the tail, nothing is warned.
    fair["sheets"][0]["patterns"][2]["keys"] = ["た"]
    assert lean.warnings(fair) == []


@pytest.mark.parametrize("key,keys", [
    ("いいです", ["いいです"]),               # `keys` lists the key again
    ("た", ["いいです", "いいです"]),          # `keys` lists one alternative twice
    ("いいです", ["た", "いいです", "いいです"]),
])
def test_a_fixed_tail_key_that_keys_repeats_is_warned_once(doc, key, keys):
    # The app's builder blanks one key per example (_keyOf takes the first match), so a
    # repeated key adds no second blank, and one warning names it.
    fair = _fair(doc)
    fair["sheets"][0]["patterns"][2].update({"key": key, "keys": keys})
    assert lean.errors(fair) == []
    found = lean.warnings(fair)
    assert [w.count("'いいです'") for w in found] == [1], found


def test_a_key_that_ends_only_some_examples_is_not_warned(doc):
    fair = _fair(doc)
    fair["sheets"][0]["examples"].append(
        {"text": "いいです ね。", "en": "That is nice, isn't it."})
    assert lean.warnings(fair) == []


def _held(sheet: dict) -> dict:
    """What a sheet record holds, as a count-only call would count it."""
    return {"items": len(sheet.get("items", [])), "examples": len(sheet.get("examples", [])),
            "tableRows": sum(len(t["cells"]) for t in sheet.get("tables", []))}


def test_counts_that_match_each_record_give_no_count_gap(doc):
    assert lean.warnings(doc, [_held(s) for s in doc["sheets"]]) == []


def test_a_sheet_that_prints_more_than_its_record_holds_is_a_count_gap(doc):
    # #567: jlpt-02-counters.pdf lost 3 of its 6 example sentences and 4 items, and the
    # review gave no sign. The count-only call reads what the sheet prints.
    counts = [_held(s) for s in doc["sheets"]]
    first = doc["sheets"][0]
    counts[0] = {**counts[0], "items": counts[0]["items"] + 4,
                 "examples": counts[0]["examples"] + 3}
    found = lean.warnings(doc, counts)
    assert found == [
        f"count gap: sheet {first['id']} items: the sheet prints {counts[0]['items']}, "
        f"the record holds {counts[0]['items'] - 4}",
        f"count gap: sheet {first['id']} examples: the sheet prints {counts[0]['examples']}, "
        f"the record holds {counts[0]['examples'] - 3}",
    ]
    assert all(w.startswith(lean.COUNT_GAP) for w in found)
    # A gap never refuses the records.
    assert lean.errors(doc) == []
    lean.build(doc)


def test_a_table_row_gap_counts_label_rows_too():
    doc = {"sheets": [{"id": "t", "tables": [
        {"cells": [["", "polite"], ["drink", "飲{の}みます"]], "marked": [[1, 1]]}]}]}
    assert lean.warnings(doc, [{"tableRows": 2}]) == []
    assert lean.warnings(doc, [{"tableRows": 3}]) == [
        "count gap: sheet t table rows: the sheet prints 3, the record holds 2"]


@pytest.mark.parametrize("counts", [
    None, {}, "6", [], [None], [{"items": "9"}], [{"items": 9.0}], [{"items": True}],
    [{"items": -1}], [{"items": 0}],
])
def test_counts_that_are_absent_or_not_whole_numbers_give_no_gap(counts):
    doc = {"sheets": [{"id": "s", "items": [
        {"kind": "word", "surface": "かさ", "kana": "かさ", "en": "umbrella"}]}]}
    assert lean.warnings(doc, counts) == []


def test_count_gaps_follow_the_fixed_tail_warnings(doc):
    fair = _fair(doc)
    counts = [{"items": 999}]
    found = lean.warnings(fair, counts)
    assert "fixed tail" in found[0]
    assert found[1].startswith("count gap: sheet L02 items: the sheet prints 999")
    assert found[1:] == lean.count_gaps(fair, counts)


def test_a_staff_lines_wrong_meanings_share_its_words_first(doc):
    # D20: "You should go to the hospital" was the only choice about a hospital. The staff
    # line takes its wrong meanings from sentences that share a word with it first, then the
    # rest of the sheet in sheet order.
    built = lean.build(_fair(doc))
    assert _example(built, "病院{びょういん}は どこですか。")["choices"] == [
        "Where is the hospital?", "You should go to the hospital.", "I drink water.",
        "I like dogs."]
    # 飲みます is shared with the first example, so it leads; the rest follow in sheet order.
    assert _example(built, "なにを 飲{の}みますか。")["choices"] == [
        "What will you drink?", "I drink water.", "I like dogs.", "Water, please."]
    # Only a staff line picks a meaning, so only it carries choices.
    assert "choices" not in _example(built, "水{みず}を ください。")
    assert "choices" not in _example(built, "水{みず}を 飲{の}みます。")


# Contract v2 (plan 2026-12-16-sheet-upload-and-extraction, Task 15, D13, PIN-13, End state 13).
# The made-up course gains a kanji item, a correction and a table with three label columns.
# test/lesson_builder_test.dart adds the same records and pins the same choices.

V2_KANJI = {"id": "L02_k_hi", "kind": "kanji", "surface": "日", "kana": "ひ", "en": "sun; day",
            "on": ["ニチ", "ジツ"], "kun": ["ひ", "か"], "strokes": 4}
V2_CORRECTION = {"text": "映画館{えいがかん}へ 行{い}きました。", "en": "I went to the cinema.",
                 "wrong": "映画館{えいがかん}を 行{い}きました。",
                 "why": "行く takes へ or に, not を."}
V2_TABLE = {
    "title": "The te form",
    "labelCols": 3,
    "cells": [
        ["Group", "Ending", "Verb", "て form", "た form"],
        ["u-verb", "う・つ・る", "かう", "かって", "かった"],
        ["u-verb", "む・ぶ・ぬ", "のむ", "のんで", "のんだ"],
        ["u-verb", "く", "かく", "かいて", "かいた"],
        ["exception", "く", "行{い}く", "行{い}って", "行{い}った"],
    ],
    "marked": [[4, 3, "行く is the one く verb that takes って"]],
}


def _v2(doc: dict) -> dict:
    """The made-up course with the contract v2 records added to its sheet L02."""
    doc = copy.deepcopy(doc)
    sheet = doc["sheets"][0]
    sheet["notes"] = ["を marks the object."]
    sheet["items"].append(copy.deepcopy(V2_KANJI))
    sheet["items"][2].update({"class": "u-verb", "from": "page"})
    sheet["items"][5].update({"variants": ["ぽん", "ぼん"]})
    sheet["items"][4].update({"parent": "水", "picture": {"page": 1, "box": [0.1, 0.2, 0.4, 0.5]}})
    sheet["examples"].append(copy.deepcopy(V2_CORRECTION))
    sheet["patterns"][0]["keys"] = ["で"]
    sheet["tables"].append(copy.deepcopy(V2_TABLE))
    return doc


def test_the_v2_records_are_valid_and_every_v1_record_stays_valid(doc):
    assert lean.errors(_v2(doc)) == []
    # The made-up course writes no v2 field, and stays valid.
    assert lean.errors(doc) == []


def test_a_table_try_takes_its_choices_from_the_marked_cells_column_only(doc):
    # TRIAL-2: the 行って try offered the Ending and Meaning cells of its row, so it gave its
    # answer away. Its choices now come from its column, read without braces.
    tries = [t for t in _sheet(lean.build(_v2(doc)), "L02")["tableTries"] if t["table"] == 1]
    assert tries == [
        {"table": 1, "row": 4, "col": 3, "prompt": ["exception", "く", "行く", "て form"],
         "answer": "行って", "choices": ["行って", "かって", "のんで", "かいて"]},
    ]


def test_a_table_with_two_label_rows_skips_both_for_choices_and_joins_both_in_the_prompt(doc):
    doc["sheets"][0]["tables"] = [{
        "labelRows": 2,
        "cells": [["", "long"], ["", "ほん"], ["1", "いっぽん"], ["2", "にほん"]],
        "marked": [[2, 1]]}]
    assert lean.errors(doc) == []
    assert lean.build(doc)["sheets"][0]["tableTries"] == [
        {"table": 0, "row": 2, "col": 1, "prompt": ["1", "long", "ほん"], "answer": "いっぽん",
         "choices": ["いっぽん", "にほん"]},
    ]


def test_a_kanji_item_gets_its_reading_choices_and_reads_one_reading(doc):
    items = {i["id"]: i for i in _sheet(lean.build(_v2(doc)), "L02")["items"]}
    kanji = items["L02_k_hi"]
    assert kanji["readingChoices"] == ["ひ", "ニチ", "ジツ", "か"]
    assert kanji["romaji"] == "hi"
    # Only a kanji item gets reading choices.
    assert "readingChoices" not in items["L02_mizu"]


def test_a_kanji_kana_in_katakana_or_hiragana_is_one_reading(doc):
    doc["sheets"][0]["items"].append({**V2_KANJI, "kana": "にち"})
    assert lean.errors(doc) == []
    kanji = lean.build(doc)["sheets"][0]["items"][-1]
    assert kanji["readingChoices"] == ["にち", "ジツ", "ひ", "か"]


def test_a_kanji_with_one_reading_gets_no_reading_choices(doc):
    doc["sheets"][0]["items"].append({**V2_KANJI, "on": [], "kun": ["ひ"]})
    assert "readingChoices" not in lean.build(doc)["sheets"][0]["items"][-1]


def test_a_kanji_with_no_on_and_no_kun_is_valid_and_skips_the_reading_check(doc):
    # PIN-13: a kanji whose readings the page does not print stays a valid item.
    kanji = {k: v for k, v in V2_KANJI.items() if k not in ("on", "kun")}
    doc["sheets"][0]["items"].append({**kanji, "kana": "ひ"})
    assert lean.errors(doc) == []
    assert "readingChoices" not in lean.build(doc)["sheets"][0]["items"][-1]


def test_a_kanji_and_a_word_of_one_surface_and_kana_stay_two(doc):
    doc["sheets"][0]["items"].append({"id": "L02_k_mizu", "kind": "kanji", "surface": "水",
                                      "kana": "みず", "en": "water (kanji)", "on": ["スイ"],
                                      "kun": ["みず"]})
    ids = [i["id"] for i in lean.build(doc)["sheets"][0]["items"]]
    assert "L02_mizu" in ids and "L02_k_mizu" in ids


def test_a_correction_gets_its_right_and_wrong_sentence_as_choices(doc):
    built = _example(lean.build(_v2(doc)), V2_CORRECTION["text"])
    assert built["correctionChoices"] == ["映画館へ 行きました。", "映画館を 行きました。"]
    assert built["why"] == V2_CORRECTION["why"]
    assert "correctionChoices" not in _example(lean.build(doc), "水{みず}を 飲{の}みます。")


@pytest.mark.parametrize("kana", ["○○を△する", "はい！", "はい、そうです。"])
def test_item_kana_allows_the_v2_marks(doc, kana):
    doc["sheets"][0]["items"].append(_phrase(kana))
    assert lean.errors(doc) == []


def test_a_mark_may_carry_a_reason(doc):
    doc["sheets"][0]["tables"][0]["marked"] = [[1, 1, "ぽん after い"], [3, 1]]
    assert lean.errors(doc) == []
    assert len(lean.build(doc)["sheets"][0]["tableTries"]) == 2


def test_a_v2_field_passes_through_the_build(doc):
    sheet = lean.build(_v2(doc))["sheets"][0]
    assert sheet["notes"] == ["を marks the object."]
    assert sheet["patterns"][0]["keys"] == ["で"]
    items = {i["id"]: i for i in sheet["items"]}
    assert items["w.nomu"]["class"] == "u-verb"
    assert items["L02_hon"]["variants"] == ["ぽん", "ぼん"]
    assert items["L02_mizu"]["picture"] == {"page": 1, "box": [0.1, 0.2, 0.4, 0.5]}
    assert sheet["tables"][1]["marked"][0][2] == V2_TABLE["marked"][0][2]


@pytest.mark.parametrize("path, value, reason", [
    ("sheets.0.notes", "a tip", "'notes'"),
    ("sheets.0.notes", ["a tip", ""], "'notes'"),
    ("sheets.0.items.0.from", "ocr", "'from'"),
    ("sheets.0.items.0.class", "verb", "'class'"),
    ("sheets.0.items.0.on", "ニチ", "'on'"),
    ("sheets.0.items.0.kun", ["hi"], "not kana"),
    ("sheets.0.items.0.strokes", 0, "'strokes'"),
    ("sheets.0.items.0.strokes", "4", "'strokes'"),
    ("sheets.0.items.0.strokes", True, "'strokes'"),
    ("sheets.0.items.0.variants", ["pon"], "not kana"),
    ("sheets.0.items.0.parent", "", "'parent'"),
    ("sheets.0.items.0.picture", "p1", "'picture'"),
    ("sheets.0.items.0.picture", {"page": 0, "box": [0, 0, 1, 1]}, "'page'"),
    ("sheets.0.items.0.picture", {"page": 1, "box": [0, 0, 1]}, "'box'"),
    ("sheets.0.items.0.picture", {"page": 1, "box": [0, 0, 1.5, 1]}, "'box'"),
    ("sheets.0.items.0.picture", {"page": 1, "box": [0.5, 0, 0.2, 1]}, "left, top"),
    ("sheets.0.items.6.kana", "みず", "not one of its 'on' or 'kun'"),
    ("sheets.0.examples.0.from", "ocr", "'from'"),
    ("sheets.0.examples.5.wrong", "", "'wrong'"),
    ("sheets.0.examples.5.wrong", "映画館を 行{い}きました。", "no reading"),
    ("sheets.0.examples.5.wrong", "映画館{えいがかん}へ 行{い}きました。", "same sentence"),
    ("sheets.0.examples.5.why", 3, "'why'"),
    ("sheets.0.patterns.0.keys", "で", "'keys'"),
    ("sheets.0.tables.1.labelCols", 5, "'labelCols'"),
    ("sheets.0.tables.1.labelCols", 0, "'labelCols'"),
    ("sheets.0.tables.1.labelRows", 5, "'labelRows'"),
    ("sheets.0.tables.1.marked", [[4, 2]], "label"),
    ("sheets.0.tables.1.marked", [[4, 3, ""]], "reason"),
    ("sheets.0.tables.1.marked", [[4, 3, "why", "more"]], "row and column"),
    ("sheets.0.tables.1.cells.4.3", "行{itte}って", "not kana"),
    ("sheets.0.tables.1.cells.4.3", "{いって}", "does not follow a kanji"),
    ("sheets.0.tables.1.cells.4.3", "行{}って", "no reading"),
])
def test_a_broken_v2_record_is_named(doc, path, value, reason):
    found = lean.errors(_edit(_v2(doc), path, value))
    assert found, f"{path}={value!r} passed"
    assert any(reason in e for e in found), found
    with pytest.raises(lean.LeanRefused):
        lean.build(_edit(_v2(doc), path, value))


def test_lean_docstring_names_every_v2_field_and_value():
    # The OPM points at this docstring for the fields and their values (drift-guard rule 8).
    doc = lean.__doc__
    for name in ("notes", "from", "class", "on", "kun", "strokes", "variants", "parent",
                 "picture", "wrong", "why", "keys", "labelCols", "labelRows", *lean.FROM_VALUES,
                 *lean.CLASSES):
        assert f"`{name}`" in doc, name


def test_lean_docstring_names_every_part_and_page_field_and_value():
    doc = lean.__doc__
    for name in ("parts", "part", "id", "page", "box", "name", "pair", "pairKey", "unread",
                 "source", "pages", "file", "place", *lean.UNREAD_REASONS, *lean.PAGE_SOURCES):
        assert f"`{name}`" in doc, name
    assert f"to {lean.MAX_PAGE_PARTS} parts on a page" in doc


def test_parts_and_unread_pages_pass_through_the_build(doc):
    sheet = doc["sheets"][0]
    sheet["parts"] = [{"id": "1-a", "page": 1, "box": [0, 0, 1, 0.5], "name": "Words"}]
    sheet["items"][0]["part"] = "1-a"
    doc["unread"] = [{"page": 2, "reason": "blurry"}]
    built = lean.build(doc)
    assert built["unread"] == doc["unread"]
    assert built["sheets"][0]["parts"] == sheet["parts"]
    assert built["sheets"][0]["items"][0]["part"] == "1-a"


_CONTRACT_NAMES = ("surface", "kana", "speaker", "staff", "key", "marked", "labelCols", "wrong",
                   "kanji", "braces", "pairKey", *lean.FROM_VALUES[1:], *lean.CLASSES)


def test_the_opm_restates_no_contract_field():
    # De-mirror: the OPM's contract bullet points at lean.py and names no field or value.
    opm = (JP.parents[1] / "docs" / "opm-sheet-extraction.md").read_text(encoding="utf-8")
    raw = re.search(r"^- \*\*Raw Items\*\*.*?(?=^- )", opm, flags=re.S | re.M).group()
    assert "pipeline/jp/lean.py" in raw
    for name in _CONTRACT_NAMES:
        assert name not in raw, name


def test_the_opm_diagram_restates_no_contract_field():
    # De-mirror: the drawn Raw Items box points at lean.py too, and names no field or value.
    drawio = (JP.parents[1] / "docs" / "opm-sheet-extraction.drawio").read_text(encoding="utf-8")
    value = re.search(r'<mxCell id="RIT" value="([^"]*)"', drawio).group(1)
    box = html.unescape(html.unescape(value))
    assert box.startswith("<b>Raw Items</b>"), box
    assert "pipeline/jp/lean.py" in box
    for name in _CONTRACT_NAMES:
        assert name not in box, name


def test_the_opm_item_mining_bullet_carries_the_picture_cue_exception():
    # The oracle is the contract docstring: its copy rule carries the picture-only exception
    # of the sheet upload plan's D17, and the OPM's Item Mining bullet restates that rule.
    rule = "invents nothing, except a picture-only cue, which the model writes and marks"
    assert rule in " ".join(lean.__doc__.split())
    docs = JP.parents[1] / "docs"
    opm = (docs / "opm-sheet-extraction.md").read_text(encoding="utf-8")
    mining = re.search(r"^- \*\*Item Mining\*\*.*?(?=^- )", opm, flags=re.S | re.M).group()
    mining = " ".join(mining.split())
    assert rule in mining, mining
    # Two plans carry the date 2026-12-16 and each has its own D17, so the bullet names the plan.
    cite = re.search(r"\(plan (2026-12-16) ([a-z-]+), D17\)", mining)
    assert cite, mining
    plan = docs / "plans" / f"{cite.group(1)}-{cite.group(2)}.md"
    assert "| D17 | Picture-only cues |" in plan.read_text(encoding="utf-8"), plan.name
    # No other line of the OPM states the copy rule without the exception.
    flat = " ".join(opm.split())
    assert flat.count("invents nothing") == flat.count(rule)


# The upload: course_upload.py publishes the lean file per account, beside the course files.


class FakeAccounts:
    """Storage and Firestore of one project, as the upload sees them."""

    def __init__(self):
        self.files: dict[str, bytes] = {}
        self.manifests: dict[str, dict] = {}
        self.log: list[str] = []

    def manifest(self, uid):
        return self.manifests.get(uid)

    def put_file(self, path, data, content_type):
        self.files[path] = data
        self.log.append(path)

    def set_manifest(self, uid, manifest):
        self.manifests[uid] = manifest
        self.log.append(f"manifest {uid}")


@pytest.fixture
def course(tmp_path) -> Path:
    return Path(shutil.copytree(COURSE, tmp_path / "course"))


def test_the_upload_publishes_the_lean_file_beside_the_course_files(course):
    accounts = FakeAccounts()
    course_upload.upload(course, "alice", accounts)
    for name in ("jp_lessons.json", "jp_grammar.json", lean.LEAN_FILE):
        assert accounts.files[f"users/alice/course/{name}"] == (course / name).read_bytes()
    assert accounts.manifests["alice"]["files"][lean.LEAN_FILE] == \
        course_upload.sha256((course / lean.LEAN_FILE).read_bytes())
    assert accounts.log[-1] == "manifest alice"


def test_a_course_without_a_lean_file_still_uploads(course):
    (course / lean.LEAN_FILE).unlink()
    accounts = FakeAccounts()
    course_upload.upload(course, "alice", accounts)
    assert f"users/alice/course/{lean.LEAN_FILE}" not in accounts.files
    assert set(accounts.manifests["alice"]["files"]) == {"jp_lessons.json", "jp_grammar.json"}


def test_broken_lean_records_stop_the_upload_before_any_write(course, doc):
    doc["sheets"][0]["examples"][0]["text"] = "水を 飲{の}みます。"
    (course / lean.LEAN_FILE).write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    accounts = FakeAccounts()
    with pytest.raises(course_upload.CourseRefused, match="no reading"):
        course_upload.upload(course, "alice", accounts)
    assert accounts.log == []


def test_a_lean_warning_is_printed_and_the_upload_still_runs(course, doc, capsys):
    (course / lean.LEAN_FILE).write_text(json.dumps(_fair(doc), ensure_ascii=False),
                                         encoding="utf-8")
    accounts = FakeAccounts()
    course_upload.upload(course, "alice", accounts)
    assert "fixed tail" in capsys.readouterr().out
    assert accounts.log[-1] == "manifest alice"


def test_a_lean_file_that_is_not_json_stops_the_upload(course):
    (course / lean.LEAN_FILE).write_text("not json", encoding="utf-8")
    accounts = FakeAccounts()
    with pytest.raises(course_upload.CourseRefused, match="JSON"):
        course_upload.upload(course, "alice", accounts)
    assert accounts.log == []


def test_a_lean_item_whose_picture_is_missing_stops_the_upload(course, doc):
    doc["sheets"][1]["items"][0]["image"] = "assets/lessons/img/L03_ame.webp"
    (course / lean.LEAN_FILE).write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    accounts = FakeAccounts()
    with pytest.raises(course_upload.CourseRefused, match="L03_ame.webp"):
        course_upload.upload(course, "alice", accounts)
    assert accounts.log == []


def _course_folder_names(text: str) -> tuple[set[str], set[str]]:
    """The names in docs/japanese-lessons.md's data-file table rows, and the names in its
    sentence that lists the course folder (`JP_COURSE_DIR` names: ...)."""
    rows = set(re.findall(r"^\| `([^`]+)` \|", text, flags=re.M))
    flat = " ".join(text.split())
    listed = re.search(r"that `JP_COURSE_DIR` names: (.*?)\. Only", flat)
    return rows, set(re.findall(r"`([^`]+)`", listed.group(1))) if listed else set()


def test_the_lesson_doc_names_every_file_the_upload_sends():
    # The test reads the file names from the upload's own tuples and checks that the doc's
    # course folder list and its data-file table each name them, so a file the upload sends
    # cannot drop out of the doc.
    rows, listed = _course_folder_names(LESSON_DOC.read_text(encoding="utf-8"))
    sent = {*course_upload.COURSE_FILES, *course_upload.OPTIONAL_FILES,
            f"{course_upload.PICTURES}/"}
    assert sent - rows == set(), "the data-file table lacks a row for a file the upload sends"
    assert sent - listed == set(), "the course folder list lacks a file the upload sends"


def test_the_doc_scan_catches_a_dropped_file():
    # The scan above must be able to fail: a doc without the lean row or its list entry is
    # caught on each site alone.
    text = LESSON_DOC.read_text(encoding="utf-8")
    no_row = "\n".join(line for line in text.splitlines()
                       if not line.startswith(f"| `{lean.LEAN_FILE}` |"))
    assert lean.LEAN_FILE not in _course_folder_names(no_row)[0]
    no_list = " ".join(text.split()).replace(f", when it has one, `{lean.LEAN_FILE}`", "")
    assert lean.LEAN_FILE not in _course_folder_names(no_list)[1]


def test_a_file_that_is_not_json_is_refused(tmp_path):
    bad = tmp_path / lean.LEAN_FILE
    bad.write_text("not json", encoding="utf-8")
    with pytest.raises(lean.LeanRefused, match="JSON"):
        lean.load(bad)
