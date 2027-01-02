"""The shared lean cases (plan 2026-12-16-sheet-upload-and-extraction, Task 2, D10, PIN-10,
End state 3).

The extraction function validates the model's output with lean.js, a port of lean.py's rules.
tests/fixtures/lean_cases.json binds the two: this file runs every case through lean.py, and
firebase/sheet_functions/lean.test.js runs the same cases through lean.js. Each case names the
exact errors, and for a valid doc the exact warnings, so the two validators agree word for word.
A case with `counts` passes them to warnings(), so the count gaps agree too.
Both suites also check the made-up course's lean file and the 12 sheet answer keys, each
wrapped as {"sheets": [key]}, against the validator: when one side refuses a key and the other
passes it, one suite goes red.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import lean  # noqa: E402

FIXTURES = Path(__file__).parent / "fixtures"
CASES = json.loads((FIXTURES / "lean_cases.json").read_text(encoding="utf-8"))["cases"]
COURSE_LEAN = FIXTURES / "course" / lean.LEAN_FILE
SHEET_KEYS = sorted((FIXTURES / "sheets").glob("*/gold.json"))


def test_the_cases_cover_valid_invalid_and_warned_docs():
    assert len(CASES) >= 20
    names = [c["name"] for c in CASES]
    assert len(set(names)) == len(names), "two cases share a name"
    assert any(not c["errors"] and not c.get("warnings") for c in CASES)
    assert any(c["errors"] for c in CASES)
    assert any(c.get("warnings") for c in CASES)


@pytest.mark.parametrize("case", CASES, ids=[c["name"] for c in CASES])
def test_lean_py_gives_the_case_errors(case):
    assert lean.errors(case["doc"]) == case["errors"]


@pytest.mark.parametrize("case", [c for c in CASES if not c["errors"]],
                         ids=[c["name"] for c in CASES if not c["errors"]])
def test_lean_py_gives_the_case_warnings(case):
    assert lean.warnings(case["doc"], case.get("counts")) == case.get("warnings", [])


def test_the_cases_hold_valid_sheets_with_and_without_parts():
    valid = [c["doc"] for c in CASES if not c["errors"]]
    assert any(s.get("parts") for doc in valid for s in doc["sheets"])
    assert any(doc.get("unread") and doc["sheets"] and not any("parts" in s for s in doc["sheets"])
               for doc in valid)


def test_the_cases_hold_a_count_gap():
    assert any(w.startswith("count gap:") for c in CASES for w in c.get("warnings", []))


def test_the_course_lean_file_is_valid():
    assert lean.errors(lean.load(COURSE_LEAN)) == []


def test_there_are_twelve_sheet_keys():
    assert len(SHEET_KEYS) == 12


@pytest.mark.parametrize("key", SHEET_KEYS, ids=[k.parent.name for k in SHEET_KEYS])
def test_each_sheet_key_is_valid(key):
    record = json.loads(key.read_text(encoding="utf-8"))
    assert lean.errors({"sheets": [record]}) == []
