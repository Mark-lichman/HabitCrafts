"""Shared test setup: which input folder and course folder the pipeline modules read.

Course material never enters the repo (plan 2026-11-30-learning-mastery-build, D4). So the
pipeline reads its inputs from the folder named by JP_COURSE_INPUT_DIR (common.INPUT_DIR)
and the course from the folder named by JP_COURSE_DIR (common.COURSE_DIR), both outside
the repo (Task 28). By default the tests run on a small made-up set: the inputs in
tests/fixtures/inputs/ and the course in tests/fixtures/course/.

When JP_COURSE_INPUT_DIR names a real folder, the tests run on it instead, with the course
folder JP_COURSE_DIR names (or common.py's default). Only then do the tests marked
`real_course` run: the counts of Mark's course and the checks that prove its content, such
as 頭が痛いんです (backstop 6). Without a real folder they skip, and say why.

No test can pay for a model call (plan 2027-01-01-sheet-upload-flow, PIN-22). The sheet eval
refuses its provider key, its ledger and its journal sit in a temp folder, and no test opens a
network connection. A process that a test starts inherits the first two.

This runs before any test module imports common.py or sheet_eval.py.
"""

from __future__ import annotations

import os
import socket
import tempfile
from pathlib import Path

import pytest

from course_mode import COURSE_FIXTURE, INPUT_FIXTURE, REAL_INPUTS, SKIP_REASON

if not REAL_INPUTS:
    os.environ["JP_COURSE_INPUT_DIR"] = str(INPUT_FIXTURE)
    os.environ["JP_COURSE_DIR"] = str(COURSE_FIXTURE)

# Python removes the folder when this object goes, at the end of the test run.
_EVAL_DIR = tempfile.TemporaryDirectory(prefix="sheet_eval_tests_")
os.environ["SHEET_EVAL_OFFLINE"] = "1"
os.environ["SHEET_EVAL_LEDGER"] = str(Path(_EVAL_DIR.name) / "spend.json")
os.environ.pop("OPENROUTER_API_KEY", None)


@pytest.fixture(scope="session", autouse=True)
def no_network():
    """Any connection that a test opens raises."""
    def refuse(*args, **kwargs):
        raise RuntimeError("a test opened a network connection")

    with pytest.MonkeyPatch.context() as patch:
        for name in ("connect", "connect_ex"):
            patch.setattr(socket.socket, name, refuse)
        for name in ("create_connection", "getaddrinfo"):
            patch.setattr(socket, name, refuse)
        yield


def pytest_configure(config):
    config.addinivalue_line(
        "markers", "real_course: runs only when JP_COURSE_INPUT_DIR names a real folder")


def pytest_collection_modifyitems(config, items):
    if REAL_INPUTS:
        return
    skip = pytest.mark.skip(reason=SKIP_REASON)
    for item in items:
        if "real_course" in item.keywords:
            item.add_marker(skip)
