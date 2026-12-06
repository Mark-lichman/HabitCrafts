"""Shared test setup: which course folder the pipeline modules read (common.COURSE_DIR).

The course folder sits outside the repo (plan 2026-11-30-learning-mastery-build, Task 19,
D4). test_course_upload.py checks the upload against the made-up course in
tests/fixtures/course/ and passes that folder in itself. The older evals still compare a
fresh publish with the course the repo ships until Task 20 removes it, so this points
JP_COURSE_DIR there unless the run names another folder. It runs before any test module
imports common.py.
"""

from __future__ import annotations

import os
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
os.environ.setdefault("JP_COURSE_DIR", str(REPO / "assets" / "lessons"))
