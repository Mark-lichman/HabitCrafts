"""Which inputs the pipeline tests run on: the made-up set, or a real course input folder.

conftest.py reads this before any test module imports common.py. A test that pins a value
of one set reads REAL_INPUTS to pick it. A test that only holds for Mark's course is
marked `real_course`, and conftest.py skips it unless REAL_INPUTS is true.
"""

from __future__ import annotations

import os
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent / "fixtures"
# The made-up inputs and course. Neither is course material (plan 2026-11-30, D4).
INPUT_FIXTURE = FIXTURES / "inputs"
COURSE_FIXTURE = FIXTURES / "course"


def _real_inputs(named: str | None) -> bool:
    """True when [named] is a folder that is not the made-up set."""
    if not named:
        return False
    path = Path(named).expanduser()
    return path.is_dir() and path.resolve() != INPUT_FIXTURE.resolve()


_NAMED = os.environ.get("JP_COURSE_INPUT_DIR")
REAL_INPUTS = _real_inputs(_NAMED)
SKIP_REASON = (
    "needs Mark's course: set JP_COURSE_INPUT_DIR to the course input folder and "
    "JP_COURSE_DIR to the course folder (docs/runbooks/course-material-upload.md)"
    if not _NAMED else
    f"JP_COURSE_INPUT_DIR={_NAMED} is not a real course input folder, so the tests ran on "
    "the made-up set")
