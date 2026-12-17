"""Shared pieces for the Japanese lesson sources.

Every source runs the same SD path from docs/opm-lesson-extraction.md:
Ingesting -> Normalizing -> (Classifying, fixed per source here) -> Mining ->
Validating -> Assembling. Each stage writes ONE json file under out/<source>/, so a
stage can be re-run from its input alone (the asynchrony rule).

Reviewing and Publishing are deliberately not here: a bundle leaves this folder in
state "needs_review", and only a person moves it to "approved".
"""

from __future__ import annotations

import hashlib
import json
import os
import unicodedata
from datetime import datetime, timezone
from pathlib import Path

SOURCE_DIR = Path("C:/Users/markl/Desktop/Japanese")
# Where the extractors write each stage's file. JP_OUT_DIR moves it.
OUT_DIR = Path(os.environ.get("JP_OUT_DIR", Path(__file__).parent / "out"))
# The course input folder: what publish.py and catalog.py read to build the course. It holds
# the reviewed extraction bundles (bundles/<source>/lesson_bundle.json, copied from out/ by
# refresh_fixtures.py), the drafts (drafts/), the judge files (review/), corrections.json,
# particle_clozes.json, particle_english.json, particle_sentences.json, uses.json and the
# optional class_notes.json (design update plan 2026-12-06, Task 16). It sits
# outside the repo: course material never enters the repo again (plan
# 2026-11-30-learning-mastery-build, Task 28, D4). JP_COURSE_INPUT_DIR names it
# (docs/runbooks/course-material-upload.md). The tests use the made-up set in
# tests/fixtures/inputs/ unless JP_COURSE_INPUT_DIR names a real folder (tests/conftest.py).
INPUT_DIR = Path(os.environ.get("JP_COURSE_INPUT_DIR", Path.home() / "habitcrafts-course-input"))
# The reviewed extraction bundles publish.py and catalog.py read, one folder per source.
BUNDLE_DIR = INPUT_DIR / "bundles"
# The course folder: jp_lessons.json, jp_grammar.json, img/ and, when it has one,
# jp_lessons_lean.json (lean.LEAN_FILE), the files the app loads from the learner's account
# (plan 2026-11-30-learning-mastery-build, Task 19, D4).
# It sits outside the repo: course material never enters the repo again. publish.py and
# vocab_clean.py write it, and course_upload.py uploads it to an account. JP_COURSE_DIR
# names it (docs/runbooks/course-material-upload.md).
COURSE_DIR = Path(os.environ.get("JP_COURSE_DIR", Path.home() / "habitcrafts-course"))

HIRAGANA = range(0x3041, 0x3097)
KATAKANA = range(0x30A1, 0x30FB)
KANA_EXTRA = set("ー〜～（）()・／ 　")


def is_kana(text: str) -> bool:
    """True if every character is kana or allowed punctuation. No kanji, no Latin."""
    return bool(text) and all(
        ord(ch) in HIRAGANA or ord(ch) in KATAKANA or ch in KANA_EXTRA for ch in text
    )


def nfc(text: str) -> str:
    return unicodedata.normalize("NFC", text).strip()


def ingest(path: Path, source_id: str) -> dict:
    """Ingesting: fetch once, hash it. The hash is what later stages cite."""
    data = path.read_bytes()
    raw = {
        "source_id": source_id,
        "origin": str(path),
        "sha256": hashlib.sha256(data).hexdigest(),
        "bytes_len": len(data),
        "fetched_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
    }
    write(source_id, "raw_asset", raw)
    return raw


def write(source_id: str, stage: str, payload: object) -> Path:
    out = OUT_DIR / source_id / f"{stage}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(payload, ensure_ascii=False, indent=1), encoding="utf-8")
    return out


def bundle(source_id: str, raw: dict, items: list[dict], failures: list[dict],
           review_notes: list[str], **extra) -> dict:
    """Assembling: the gate. A bundle with validation failures is still written, so a
    reviewer can see why, but its state says it cannot be approved as is."""
    b = {
        "source_id": source_id,
        "sha256": raw["sha256"],
        "state": "needs_review" if not failures else "blocked",
        "item_count": len(items),
        "validation": {"passed": not failures, "failures": failures},
        "review_notes": review_notes,
        **extra,
        "items": items,
    }
    write(source_id, "lesson_bundle", b)
    return b
