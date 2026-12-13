"""Writes the starter course: the hiragana and katakana lessons (plan 2026-12-11-onboarding,
Task 6, D6).

The file has the jp_lessons.json shape the app reads (lib/quiet_room/lesson_catalog.dart,
JpLessonsDoc). It holds the hiragana lessons by row, then the katakana lessons by row. Each
of the 46 base characters of a script is a word item (A1): its kana is the character and its
gloss is its sound in romaji, "the sound a". The existing word probes then ask for the
character from its sound, and the hear card asks for the sound.

The lesson numbers run from -19 to 0, so they sort before lesson 1 of any course. The item
ids start with "starter_", so they never meet a course word's id (L30_02).

The file is checked in at assets/jsons/starter_course/jp_lessons.json, and
tests/test_starter_kana.py proves it equals a fresh run. Run from pipeline/:

    python jp/starter_kana.py
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

ASSET = Path(__file__).resolve().parents[2] / "assets" / "jsons" / "starter_course" / "jp_lessons.json"

COURSE = "Starter course"
NOTE = ("The first sounds: each character with its sound. Written by pipeline/jp/starter_kana.py, "
        "do not edit by hand.")

# The rows of the chart, in order: (row name, [(hiragana, katakana, romaji), ...]).
ROWS: list[tuple[str, list[tuple[str, str, str]]]] = [
    ("a", [("あ", "ア", "a"), ("い", "イ", "i"), ("う", "ウ", "u"), ("え", "エ", "e"), ("お", "オ", "o")]),
    ("ka", [("か", "カ", "ka"), ("き", "キ", "ki"), ("く", "ク", "ku"), ("け", "ケ", "ke"), ("こ", "コ", "ko")]),
    ("sa", [("さ", "サ", "sa"), ("し", "シ", "shi"), ("す", "ス", "su"), ("せ", "セ", "se"), ("そ", "ソ", "so")]),
    ("ta", [("た", "タ", "ta"), ("ち", "チ", "chi"), ("つ", "ツ", "tsu"), ("て", "テ", "te"), ("と", "ト", "to")]),
    ("na", [("な", "ナ", "na"), ("に", "ニ", "ni"), ("ぬ", "ヌ", "nu"), ("ね", "ネ", "ne"), ("の", "ノ", "no")]),
    ("ha", [("は", "ハ", "ha"), ("ひ", "ヒ", "hi"), ("ふ", "フ", "fu"), ("へ", "ヘ", "he"), ("ほ", "ホ", "ho")]),
    ("ma", [("ま", "マ", "ma"), ("み", "ミ", "mi"), ("む", "ム", "mu"), ("め", "メ", "me"), ("も", "モ", "mo")]),
    ("ya", [("や", "ヤ", "ya"), ("ゆ", "ユ", "yu"), ("よ", "ヨ", "yo")]),
    ("ra", [("ら", "ラ", "ra"), ("り", "リ", "ri"), ("る", "ル", "ru"), ("れ", "レ", "re"), ("ろ", "ロ", "ro")]),
    ("wa", [("わ", "ワ", "wa"), ("を", "ヲ", "wo"), ("ん", "ン", "n")]),
]

# The two scripts, in lesson order: (id part, index into a ROWS entry's tuple).
SCRIPTS = [("hira", 0), ("kata", 1)]


def build() -> dict:
    """The starter course, as the dict the file holds."""
    lessons = []
    number = 1 - len(SCRIPTS) * len(ROWS)
    for script, column in SCRIPTS:
        for row, chars in ROWS:
            lessons.append({
                "lesson": number,
                "source": f"starter {script} {row}",
                "items": [
                    {"id": f"starter_{script}_{c[2]}", "kana": c[column],
                     "gloss": f"the sound {c[2]}"}
                    for c in chars
                ],
            })
            number += 1
    return {
        "course": COURSE,
        "note": NOTE,
        "lessonCount": len(lessons),
        "itemCount": sum(len(l["items"]) for l in lessons),
        "missingLessons": [],
        "lessons": lessons,
    }


def render(doc: dict) -> str:
    """The file text: one lesson's header per line, one item per line."""
    lines = ["{"]
    for key in ("course", "note", "lessonCount", "itemCount", "missingLessons"):
        lines.append(f" {json.dumps(key)}: {json.dumps(doc[key], ensure_ascii=False)},")
    lines.append(' "lessons": [')
    for i, lesson in enumerate(doc["lessons"]):
        lines.append("  {")
        lines.append(f'   "lesson": {lesson["lesson"]},')
        lines.append(f'   "source": {json.dumps(lesson["source"])},')
        lines.append('   "items": [')
        items = lesson["items"]
        for j, item in enumerate(items):
            comma = "," if j < len(items) - 1 else ""
            lines.append(f"    {json.dumps(item, ensure_ascii=False)}{comma}")
        lines.append("   ]")
        lines.append("  }" + ("," if i < len(doc["lessons"]) - 1 else ""))
    lines.append(" ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=ASSET, help="where to write the file")
    args = parser.parse_args(argv)
    doc = build()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(render(doc).encode("utf-8"))
    print(f"wrote {args.out}: {doc['lessonCount']} lessons, {doc['itemCount']} items")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
