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

This runs before any test module imports common.py.
"""

from __future__ import annotations

import os

import pytest

from course_mode import COURSE_FIXTURE, INPUT_FIXTURE, REAL_INPUTS, SKIP_REASON

if not REAL_INPUTS:
    os.environ["JP_COURSE_INPUT_DIR"] = str(INPUT_FIXTURE)
    os.environ["JP_COURSE_DIR"] = str(COURSE_FIXTURE)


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
