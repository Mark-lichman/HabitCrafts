"""The second hidden set and the bad practice pages (plan 2027-01-01-sheet-upload-flow, Task
1.2, PIN-8, A8).

`hidden-2/` holds 4 made-up sheets that decide the upload switch. `practice-unread/` holds 2
made-up pages that nobody can read. Both folders sit one level below the 12 first sheets, so
sheet_eval.all_sheets() never lists them.

A key is one sheet record, as in the 12 first sheets. A key may also hold `unread`, the pages
nobody can read. The contract keeps `unread` beside `sheets`, so `_doc` moves it there.

`hidden-2/true_boxes.json` maps each sheet to its boxes, one list per kind of entry, in the
order of the key:

    {sheet: {"items": [{"entry", "page", "box": [left, top, right, bottom]}], "examples": [...],
             "patterns": [...], "tables": [...]}}

`entry` repeats the key's text, so a moved key entry fails here. `page` is the real page, and
`box` is in fractions of that page. In `sheet.html`, `data-e="items:0"` names the element that
prints the key's first item. The box is the rectangle around each element with that name,
measured in Chrome with print media on.
"""

from __future__ import annotations

import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import lean  # noqa: E402
import sheet_eval as ev  # noqa: E402
from ruby import plain_of  # noqa: E402

HIDDEN = ev.SHEETS / "hidden-2"
PRACTICE = ev.SHEETS / "practice-unread"
HIDDEN_SHEETS = ("gram-04-potential-form", "jlpt-04-time-readings", "talk-04-hair-salon",
                 "tutor-04-pointing-words")
PRACTICE_SHEETS = {"unread-01-blurry": "blurry", "unread-02-too-small": "too-small"}
# Each kind of entry, with the field that names one in true_boxes.json.
KINDS = {"items": "surface", "examples": "text", "patterns": "pattern", "tables": "title"}


class _Page(HTMLParser):
    """What the tests read in a sheet.html: its `page` blocks, the entry names on each, and
    the text of each marked cell. A cell is marked when its class list holds `hot`."""

    def __init__(self, html: str):
        super().__init__()
        self.pages = 0
        self.entries: dict[str, set[int]] = {}
        self.hot: list[str] = []
        self._in_hot = self._in_rt = False
        self.feed(html)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        classes = (attrs.get("class") or "").split()
        if "page" in classes:
            self.pages += 1
        for name in (attrs.get("data-e") or "").split():
            self.entries.setdefault(name, set()).add(self.pages)
        if tag == "rt":
            self._in_rt = True
        if tag in ("td", "th") and "hot" in classes:
            self._in_hot = True
            self.hot.append("")

    def handle_endtag(self, tag):
        if tag == "rt":
            self._in_rt = False
        if tag in ("td", "th"):
            self._in_hot = False

    def handle_data(self, data):
        if self._in_hot and not self._in_rt:
            self.hot[-1] += data


def _load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _key(sheet: str) -> dict:
    return _load(HIDDEN / sheet / "gold.json")


def _html(folder: Path) -> _Page:
    return _Page((folder / "sheet.html").read_text(encoding="utf-8"))


def _doc(key: dict) -> dict:
    """The lean file a key stands for."""
    record = {k: v for k, v in key.items() if k != "unread"}
    return {"sheets": [record], **({"unread": key["unread"]} if "unread" in key else {})}


def _pdf_pages(folder: Path) -> list[bytes]:
    """The page objects of a sheet.pdf, which Chrome writes uncompressed and in page order."""
    data = (folder / "sheet.pdf").read_bytes()
    return re.findall(rb"<<(?:(?!endobj).)*?/Type /Page\b(?:(?!endobj).)*", data, re.S)


def _marked_tables(key: dict) -> list[dict]:
    """The key's tables with marked cells and more than one label column."""
    return [t for t in key["tables"] if t["marked"] and t.get("labelCols", 1) > 1]


def test_the_folders_hold_the_four_sheets_and_the_two_bad_pages():
    assert sorted(p.name for p in HIDDEN.iterdir() if p.is_dir()) == sorted(HIDDEN_SHEETS)
    assert sorted(p.name for p in PRACTICE.iterdir() if p.is_dir()) == sorted(PRACTICE_SHEETS)
    for folder in [HIDDEN / s for s in HIDDEN_SHEETS] + [PRACTICE / s for s in PRACTICE_SHEETS]:
        for name in ("gold.json", "notes.md", "sheet.html", "sheet.pdf"):
            assert (folder / name).stat().st_size > 0, f"{folder.name}/{name}"


def test_the_loader_of_the_first_sheets_never_lists_the_nested_ones():
    assert not set(ev.all_sheets()) & {HIDDEN.name, PRACTICE.name, *HIDDEN_SHEETS,
                                       *PRACTICE_SHEETS}


@pytest.mark.parametrize("sheet", HIDDEN_SHEETS)
def test_each_hidden_key_holds_to_the_contract(sheet):
    key = _key(sheet)
    assert key["id"] == sheet
    assert lean.errors(_doc(key)) == []
    assert all(key[kind] for kind in KINDS)


@pytest.mark.parametrize("sheet", HIDDEN_SHEETS)
def test_each_key_entry_has_one_true_box_on_a_page_it_can_be_read_on(sheet):
    key, boxes, html = _key(sheet), _load(HIDDEN / "true_boxes.json")[sheet], _html(HIDDEN / sheet)
    unread = {p["page"] for p in key.get("unread", [])}
    assert set(boxes) == set(KINDS)
    names = set()
    for kind, field in KINDS.items():
        assert [b["entry"] for b in boxes[kind]] == [e[field] for e in key[kind]], kind
        for n, box in enumerate(boxes[kind]):
            where = f"{kind}:{n}"
            names.add(where)
            # The contract's own check of a page and its box.
            assert lean._place_errors(box, where) == []
            assert box["page"] not in unread, where
            # The html prints the entry on the page the box names, and on no other.
            assert html.entries.get(where) == {box["page"]}, where
    assert set(html.entries) == names


def test_the_true_boxes_cover_the_hidden_sheets_and_no_other():
    assert sorted(_load(HIDDEN / "true_boxes.json")) == sorted(HIDDEN_SHEETS)


def test_three_sheets_hold_a_marked_table_with_more_than_one_label_column():
    assert sum(bool(_marked_tables(_key(s))) for s in HIDDEN_SHEETS) >= 3


@pytest.mark.parametrize("sheet", HIDDEN_SHEETS)
def test_the_key_marks_exactly_the_cells_the_sheet_highlights(sheet):
    marked = [plain_of(t["cells"][r][c]) for t in _key(sheet)["tables"]
              for r, c, *_ in sorted(t["marked"])]
    assert [text.strip() for text in _html(HIDDEN / sheet).hot] == marked


def test_a_hidden_sheet_has_a_blurry_second_page_that_its_key_lists():
    bad = [s for s in HIDDEN_SHEETS if _key(s).get("unread")]
    assert bad
    for sheet in bad:
        assert _key(sheet)["unread"] == [{"page": 2, "reason": "blurry"}]


@pytest.mark.parametrize("sheet, reason", PRACTICE_SHEETS.items())
def test_each_bad_practice_page_is_listed_unread_with_no_entry(sheet, reason):
    key = _load(PRACTICE / sheet / "gold.json")
    assert key["id"] == sheet
    assert key["unread"] == [{"page": 1, "reason": reason}]
    assert lean.errors(_doc(key)) == []
    assert not any(key[kind] for kind in KINDS) and not key.get("notes")
    # The eval sends sheet.png when the folder holds one.
    assert (PRACTICE / sheet / "sheet.png").exists()


@pytest.mark.parametrize("folder", [*(HIDDEN / s for s in HIDDEN_SHEETS),
                                    *(PRACTICE / s for s in PRACTICE_SHEETS)],
                         ids=lambda folder: folder.name)
def test_the_rendered_pages_are_the_pages_of_the_html(folder):
    pages = _pdf_pages(folder)
    assert len(pages) == _html(folder).pages
    # A sheet.png is the whole sheet, so only a sheet of one page may have one.
    if (folder / "sheet.png").exists():
        assert len(pages) == 1
    # A bad page has no font, so no text layer gives its words away.
    for bad in _load(folder / "gold.json").get("unread", []):
        assert b"/Font" not in pages[bad["page"] - 1]
