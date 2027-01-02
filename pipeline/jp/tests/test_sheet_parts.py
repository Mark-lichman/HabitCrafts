"""The eval's placement and unread scores (plan 2027-01-01-sheet-upload-flow, Task 1.3, End state
2, PIN-7, PIN-37, A8), and the true boxes of the 12 first sheets.

`true_boxes.json` has the format of `hidden-2/true_boxes.json` (test_hidden_sheets.py). Each box
was measured in Chrome on the page the extractor gets: `sheet.png` when the sheet has one, else
`sheet.pdf`. It holds the printed text of the entry. An entry whose Japanese and English stand in
two places of the page has the box of its Japanese, so the center never falls between the two.
"""

from __future__ import annotations

import copy
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import lean  # noqa: E402
import sheet_eval as ev  # noqa: E402

# Each kind of entry, with the field that names one in true_boxes.json.
KINDS = {"items": "surface", "examples": "text", "patterns": "pattern", "tables": "title"}
TOP, BOTTOM = [0, 0, 1, 0.5], [0, 0.5, 1, 1]


def _item(surface: str, kana: str, **more) -> dict:
    return {"kind": "word", "surface": surface, "kana": kana, "en": "x", **more}


def _part(pid: str, page: int, box: list) -> dict:
    return {"id": pid, "page": page, "box": box, "name": "a block"}


def _doc(parts: list, unread: list | None = None, **fields) -> dict:
    sheet = {"id": "s", "title": "t", "items": [], "examples": [], "patterns": [], "tables": [],
             "parts": parts, **fields}
    return {"sheets": [sheet], **({"unread": unread} if unread else {})}


def _key(**fields) -> dict:
    return {"items": [], "examples": [], "patterns": [], "tables": [], **fields}


def _boxes(**fields) -> dict:
    return {"items": [], "examples": [], "patterns": [], "tables": [], **fields}


# ───────────── the true boxes of the 12 first sheets ─────────────

def test_the_true_boxes_cover_the_twelve_first_sheets_and_no_other():
    assert sorted(ev.load_true_boxes()) == sorted(ev.all_sheets())


@pytest.mark.parametrize("sheet", ev.all_sheets())
def test_each_key_entry_has_one_true_box_on_a_page_of_its_sheet(sheet):
    key, boxes = ev.load_key(sheet), ev.load_true_boxes()[sheet]
    assert set(boxes) == set(KINDS)
    pages = ev.page_count(ev.sheet_folder(sheet))
    for kind, field in KINDS.items():
        assert [b["entry"] for b in boxes[kind]] == [e[field] for e in key[kind]], kind
        for n, box in enumerate(boxes[kind]):
            assert lean._place_errors(box, f"{kind}:{n}") == []
            assert box["page"] <= pages, f"{kind}:{n}"


def test_a_true_box_holds_the_picture_that_the_key_measured():
    """The keys of two sheets hold picture boxes, measured apart from this file."""
    held = 0
    for sheet in ("jlpt-02-counters", "talk-03-jikoshoukai"):
        for item, true in zip(ev.load_key(sheet)["items"], ev.load_true_boxes()[sheet]["items"]):
            if "picture" in item:
                held += 1
                left, top, right, bottom = item["picture"]["box"]
                box = true["box"]
                assert true["page"] == item["picture"]["page"]
                assert box[0] <= (left + right) / 2 <= box[2], item["surface"]
                assert box[1] <= (top + bottom) / 2 <= box[3], item["surface"]
    assert held == 25


# ───────────── placement ─────────────

KEY = _key(items=[_item("水", "みず"), _item("山", "やま")])
BOXES = _boxes(items=[{"entry": "水", "page": 1, "box": [0.1, 0.1, 0.3, 0.2]},
                      {"entry": "山", "page": 1, "box": [0.1, 0.7, 0.3, 0.8]}])


def test_a_matched_item_is_inside_when_its_part_holds_the_center_of_its_true_box():
    parts = [_part("1-a", 1, TOP), _part("1-b", 1, BOTTOM)]
    right = _doc(parts, items=[_item("水", "みず", part="1-a"), _item("山", "やま", part="1-b")])
    assert ev.score_placement(KEY, BOXES, right) == {"matched": 2, "inside": 2}
    swapped = _doc(parts, items=[_item("水", "みず", part="1-b"), _item("山", "やま", part="1-a")])
    assert ev.score_placement(KEY, BOXES, swapped) == {"matched": 2, "inside": 0}


def test_only_the_center_must_lie_in_the_part():
    # The box of 水 runs from 0.1 to 0.3, and its center is 0.2.
    holds, misses = [0.19, 0, 0.21, 1], [0.21, 0, 1, 1]
    for box, inside in ((holds, 1), (misses, 0)):
        doc = _doc([_part("1-a", 1, box)], items=[_item("水", "みず", part="1-a")])
        assert ev.score_placement(KEY, BOXES, doc) == {"matched": 1, "inside": inside}


def test_a_part_on_another_page_does_not_hold_the_item():
    doc = _doc([_part("2-a", 2, [0, 0, 1, 1])], items=[_item("水", "みず", part="2-a")])
    assert ev.score_placement(KEY, BOXES, doc) == {"matched": 1, "inside": 0}


def test_an_item_with_no_part_is_outside_and_an_unmatched_item_does_not_count():
    doc = _doc([_part("1-a", 1, [0, 0, 1, 1])],
               items=[_item("水", "みず"), _item("川", "かわ", part="1-a")])
    assert ev.score_placement(KEY, BOXES, doc) == {"matched": 1, "inside": 0}
    assert ev.score_placement(KEY, BOXES, None) == {"matched": 0, "inside": 0}


def test_two_words_of_one_reading_are_placed_by_their_own_boxes():
    key = _key(items=[_item("橋", "はし"), _item("箸", "はし")])
    boxes = _boxes(items=[{"entry": "橋", "page": 1, "box": [0.1, 0.1, 0.2, 0.2]},
                          {"entry": "箸", "page": 1, "box": [0.1, 0.8, 0.2, 0.9]}])
    doc = _doc([_part("1-a", 1, TOP), _part("1-b", 1, BOTTOM)],
               items=[_item("箸", "はし", part="1-b"), _item("橋", "はし", part="1-a")])
    assert ev.score_placement(key, boxes, doc) == {"matched": 2, "inside": 2}


def test_examples_patterns_and_tables_are_placed_too():
    cells = [["", "a"], ["1", "いち"]]
    fields = {"examples": [{"text": "水{みず}です。", "en": "x"}],
              "patterns": [{"pattern": "N が", "explain": "x", "key": "が"}],
              "tables": [{"title": "t", "cells": cells, "marked": []}]}
    box = {"entry": "x", "page": 1, "box": [0.1, 0.1, 0.2, 0.2]}
    placed = {kind: [{**entries[0], "part": "1-a"}] for kind, entries in fields.items()}
    doc = _doc([_part("1-a", 1, TOP)], **placed)
    boxes = _boxes(**{kind: [box] for kind in fields})
    assert ev.score_placement(_key(**fields), boxes, doc) == {"matched": 3, "inside": 3}


def perfect_reply(sheet: str) -> dict:
    """The key of [sheet] as a reply: one part per page, and each entry on its true page."""
    key, boxes = copy.deepcopy(ev.load_key(sheet)), ev.load_boxes(sheet)
    pages = set()
    for kind in KINDS:
        for entry, box in zip(key[kind], boxes[kind]):
            entry["part"] = f"{box['page']}-a"
            pages.add(box["page"])
    key["parts"] = [_part(f"{p}-a", p, [0, 0, 1, 1]) for p in sorted(pages)]
    unread = key.pop("unread", None)
    return {"sheets": [key], **({"unread": unread} if unread else {})}


def test_a_perfect_reply_places_every_entry_of_all_sixteen_sheets():
    docs = {s: perfect_reply(s) for s in ev.sheets_for("final")}
    for sheet, doc in docs.items():
        assert lean.errors(doc) == [], sheet
    block = ev.placement_block(docs)
    assert block["bar"] == "pass" and block["barValue"] == 0.90
    for group in ("deciding", "oldHidden", "practice"):
        assert block[group]["share"] == 1.0 and block[group]["matched"] > 30, group


def _drop_parts(doc: dict) -> dict:
    for kind in KINDS:
        for entry in doc["sheets"][0][kind]:
            entry.pop("part")
    return doc


def test_the_deciding_group_alone_sets_the_placement_bar():
    docs = {s: perfect_reply(s) for s in ev.sheets_for("final")}
    others = {s: d if s in ev.DECIDING else _drop_parts(copy.deepcopy(d)) for s, d in docs.items()}
    block = ev.placement_block(others)
    assert block["bar"] == "pass"
    assert block["oldHidden"]["share"] == block["practice"]["share"] == 0.0
    deciding = {s: _drop_parts(copy.deepcopy(d)) if s in ev.DECIDING else d
                for s, d in docs.items()}
    block = ev.placement_block(deciding)
    assert block["bar"] == "miss" and block["practice"]["share"] == 1.0


def _deciding_entries(docs: dict) -> list[dict]:
    """Each entry of the deciding sheets in [docs], in sheet order then kind order."""
    return [entry for sheet in sorted(ev.DECIDING) for kind in KINDS
            for entry in docs[sheet]["sheets"][0][kind]]


def test_a_partial_share_passes_the_placement_bar_and_one_more_miss_fails_it():
    docs = {s: perfect_reply(s) for s in ev.sheets_for("final")}
    n = ev.placement_block(docs)["deciding"]["matched"]
    entries = _deciding_entries(docs)
    assert len(entries) == n and n >= 10
    tenth = n // 10
    for entry in entries[:tenth]:
        entry.pop("part")
    block = ev.placement_block(docs)
    assert block["deciding"]["matched"] == n and block["deciding"]["inside"] == n - tenth
    assert (n - tenth) / n >= ev.PLACEMENT_BAR
    assert block["bar"] == "pass" and block["deciding"]["share"] < 1.0
    entries[tenth].pop("part")
    block = ev.placement_block(docs)
    assert block["deciding"]["inside"] == n - tenth - 1
    assert (n - tenth - 1) / n < ev.PLACEMENT_BAR
    assert block["bar"] == "miss" and block["deciding"]["share"] > 0.5


def test_a_share_equal_to_the_placement_bar_passes():
    docs = {s: perfect_reply(s) for s in ev.sheets_for("final")}
    n = ev.placement_block(docs)["deciding"]["matched"]
    # Remove items from the reply until the matched count divides by ten.
    items = docs[sorted(ev.DECIDING)[0]]["sheets"][0]["items"]
    assert len(items) > n % 10
    del items[len(items) - n % 10:]
    entries = _deciding_entries(docs)
    tenth = len(entries) // 10
    for entry in entries[:tenth]:
        entry.pop("part")
    block = ev.placement_block(docs)
    assert block["deciding"]["matched"] == len(entries) == tenth * 10
    assert block["deciding"]["inside"] == tenth * 9
    assert block["deciding"]["share"] == ev.PLACEMENT_BAR and block["bar"] == "pass"


def test_no_matched_entry_gives_no_share_and_misses_the_bar():
    block = ev.placement_block({s: None for s in ev.sheets_for("final")})
    assert block["deciding"] == {"matched": 0, "inside": 0, "share": None}
    assert block["bar"] == "miss"


def test_the_new_scores_add_no_key_to_the_pooled_numbers():
    sheet = ev.DECIDING[0]
    score = ev.score_sheet(ev.load_key(sheet), perfect_reply(sheet))
    assert set(score) == {"items", "examples", "patterns", "marks", "judge"}
    assert set(ev.pooled([score])) == {
        "itemRecall", "itemPrecision", "judgeWrong", "markedCells", "exampleRecall",
        "examplePrecision", "patternRecall", "patternPrecision"}


# ───────────── unread pages ─────────────

BAD_SECOND = _key(items=[_item("水", "みず")], unread=[{"page": 2, "reason": "blurry"}])
ALL_BAD = _key(unread=[{"page": 1, "reason": "blurry"}])


def _unread(**counts) -> dict:
    return {"badPages": 1, "badPagesListed": 0, "goodPagesListed": 0, "entriesOnBadPages": 0,
            "entriesWithNoPage": 0, "repliesRefused": 0, **counts}


def test_a_bad_page_that_the_reply_lists_counts_whatever_the_reason():
    doc = _doc([_part("1-a", 1, TOP)], [{"page": 2, "reason": "unclear"}],
               items=[_item("水", "みず", part="1-a")])
    assert ev.score_unread(BAD_SECOND, doc) == _unread(badPagesListed=1)


def test_a_good_page_that_the_reply_lists_is_counted_apart():
    doc = _doc([], [{"page": 1, "reason": "blurry"}])
    assert ev.score_unread(BAD_SECOND, doc) == _unread(goodPagesListed=1)


def test_entries_written_for_a_bad_page_are_counted():
    doc = _doc([_part("1-a", 1, TOP), _part("2-a", 2, TOP)],
               items=[_item("水", "みず", part="1-a"), _item("川", "かわ", part="2-a")],
               examples=[{"text": "水{みず}です。", "en": "x", "part": "2-a"}])
    assert ev.score_unread(BAD_SECOND, doc) == _unread(entriesOnBadPages=2)


def test_an_entry_with_no_part_is_on_a_bad_page_only_when_no_page_is_good():
    doc = _doc([], items=[_item("川", "かわ")])
    assert ev.score_unread(BAD_SECOND, doc) == _unread(entriesWithNoPage=1)
    assert ev.score_unread(ALL_BAD, doc) == _unread(entriesOnBadPages=1)


def test_a_sheet_with_no_bad_page_counts_no_entry():
    doc = _doc([], items=[_item("川", "かわ")])
    assert ev.score_unread(KEY, doc) == _unread(badPages=0)


def test_a_refused_reply_is_counted_so_its_zeros_do_not_read_as_nothing_listed():
    assert ev.score_unread(BAD_SECOND, None) == _unread(repliesRefused=1)
    assert ev.score_unread(KEY, None) == _unread(badPages=0, repliesRefused=1)
    block = ev.unread_block({s: None for s in ev.sheets_for("final")})
    assert block["deciding"] == _unread(repliesRefused=len(ev.DECIDING))


def test_the_unread_block_sums_each_group_and_sets_no_bar():
    block = ev.unread_block({s: perfect_reply(s) for s in ev.sheets_for("final")})
    assert block["deciding"] == _unread(badPagesListed=1)
    assert block["oldHidden"] == block["practice"] == _unread(badPages=0)
    assert "bar" not in block
    block = ev.unread_block({s: perfect_reply(s) for s in ev.sheets_for("tune")})
    assert block["practice"] == _unread(badPages=2, badPagesListed=2)
