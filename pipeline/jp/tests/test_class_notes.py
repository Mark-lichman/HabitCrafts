"""Class notes as a course input (design update plan 2026-12-06, Task 16).

`class_notes.json` sits at the top of the course input folder (JP_COURSE_INPUT_DIR). It
holds grammar points and words from Mark's classes, beside Mari's points and the Langoal
words, and a `reviewed` flag. A class point (`class.L<n>.<k>`) passes the same draft rules
as Mari's points and publishes in its lesson's `points`, after Mari's (D10). A class word
joins its lesson's word list as `class_L<n>_<k>`, with no image (D11). The catalog gives
each class point and word an entry whose `from` names `class_notes.json`. With no file, the
course publishes as it did before.

CI runs these on the made-up class notes in tests/fixtures/inputs/class_notes.json.

A test marked `made_up` pins those notes, so it skips when JP_COURSE_INPUT_DIR names a real
folder (course_mode.REAL_INPUTS). The file is optional there, and Mark's own notes hold
other values. The tests in RUN_ON_ANY_INPUTS carry no mark and run on a real folder too.
"""

from __future__ import annotations

import copy
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import pytest  # noqa: E402

import catalog  # noqa: E402
import publish  # noqa: E402
from common import COURSE_DIR, INPUT_DIR, is_kana  # noqa: E402
from course_mode import COURSE_FIXTURE, INPUT_FIXTURE, REAL_INPUTS  # noqa: E402
from vocab_clean import add_class_words, clean, clean_item  # noqa: E402

REPO = JP.parents[1]
RUNBOOK = REPO / "docs" / "runbooks" / "course-material-upload.md"
LESSON_DOC = REPO / "docs" / "japanese-lessons.md"
NOTES = INPUT_DIR / "class_notes.json"

# A test that reads the made-up class notes or pins a value of them. On a real course input
# folder the file may be absent, and Mark's notes hold other lessons and another flag.
made_up = pytest.mark.skipif(
    REAL_INPUTS, reason="pins the made-up class notes in tests/fixtures/inputs/")
# The tests with no `made_up` mark: they hold on any input folder, with or without the file.
RUN_ON_ANY_INPUTS = {
    "test_a_missing_file_publishes_the_course_as_today",
    "test_the_runbook_copies_class_notes_in_step_3",
    "test_the_lesson_doc_names_class_notes",
    "test_the_catalog_punctuation_set_is_publishs",
    "test_the_catalog_bracket_set_is_the_word_file_tests",
}


def _read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def notes() -> dict:
    return _read(NOTES)


def _write_notes(tmp_path, monkeypatch, edit) -> Path:
    """Point the pipeline at a copy of class_notes.json after `edit` changed it."""
    doc = copy.deepcopy(notes())
    edit(doc)
    path = tmp_path / "class_notes.json"
    path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    monkeypatch.setattr(catalog, "CLASS_NOTES", path)
    return path


@pytest.fixture(scope="module")
def published(tmp_path_factory):
    out = tmp_path_factory.mktemp("pub") / "jp_grammar.json"
    doc, skipped = publish.run(out)
    return _read(out), skipped


@pytest.fixture()
def merged_course(tmp_path, monkeypatch) -> Path:
    """A copy of the course folder whose word file holds the class words, as
    publish.py's main writes it, with the catalog reading it."""
    course = tmp_path / "course"
    shutil.copytree(COURSE_DIR, course)
    publish.publish_class_words(course / "jp_lessons.json")
    monkeypatch.setattr(catalog, "ASSETS", course)
    return course


# ───────────── the input ─────────────

@made_up
def test_the_made_up_notes_hold_points_and_words():
    doc = notes()
    assert doc["points"] and doc["words"]
    assert doc["reviewed"] is False
    loaded = catalog.load_class_notes()
    assert [p["id"] for p in loaded["points"]] == [p["id"] for p in doc["points"]]
    assert loaded["reviewed"] is False


@made_up
def test_class_points_pass_the_draft_rules():
    pts = catalog.load_class_notes()["points"]
    assert publish.check_draft({"points": pts}, {p["id"]: p for p in pts}) == []


def _drop_second_example(doc):
    doc["points"][0]["examples"].pop()


def _one_practice_item(doc):
    del doc["points"][0]["practice"][1:]


def _drop_a_twin(doc):
    del doc["points"][0]["examples"][1]["jp_ruby"]


def _kanji_example(doc):
    doc["points"][0]["examples"][1]["jp"] = "出かける まえに でんわします。"


def _first_example_not_its_own(doc):
    doc["points"][0]["example"] = "ねる まえに ほんを よみます。"


@made_up
@pytest.mark.parametrize("edit, why", [
    (_drop_second_example, "first example must be"),
    (_one_practice_item, "at least 2 practice items"),
    (_drop_a_twin, "missing jp_ruby"),
    (_kanji_example, "example not kana"),
    (_first_example_not_its_own, "first example must be"),
], ids=["one-example", "one-practice-item", "no-kanji-twin", "kanji-example",
        "first-example-not-its-own"])
def test_a_class_point_that_breaks_a_draft_rule_fails_the_publish(tmp_path, monkeypatch,
                                                                    edit, why):
    _write_notes(tmp_path, monkeypatch, edit)
    with pytest.raises(SystemExit, match=f"class_notes.json: .*{why}"):
        publish.run(tmp_path / "jp_grammar.json")


def _set(field, value, where="points", **more):
    def edit(doc):
        doc[where][0][field] = value
        doc[where][0].update(more)
    return edit


@made_up
@pytest.mark.parametrize("edit, why", [
    (_set("id", "class.L1.1"), "is not class.L2.<k>"),
    (_set("id", "made.L2.9"), "is not class.L2.<k>"),
    (_set("lesson", 99, id="class.L99.1"), "no lesson 99"),
    (_set("goal", ""), "no goal"),
    (_set("uses", []), "no uses"),
    (_set("uses", ["bogus"]), "unknown uses"),
    (_set("kana", "矢印", "words"), "not kana"),
    (_set("gloss", "", "words"), "no gloss"),
    (_set("kanji", "", "words"), "no kanji"),
    (_set("lesson", "2", "words"), "no lesson number"),
    (_set("kana", "（お）さけ", "words"), "kana holds a hyphen or bracket"),
    (_set("context", "(drink)", "words"), "context holds a hyphen or bracket"),
    (_set("context", "to drink - casual", "words"), "context holds a hyphen or bracket"),
], ids=["id-lesson-differs", "id-not-class", "lesson-not-in-checklist", "no-goal",
        "no-uses", "unknown-use", "word-not-kana", "word-no-gloss", "word-no-kanji",
        "word-lesson-not-a-number", "word-kana-bracket", "word-context-bracket",
        "word-context-hyphen"])
def test_a_malformed_class_note_fails_the_publish(tmp_path, monkeypatch, edit, why):
    _write_notes(tmp_path, monkeypatch, edit)
    with pytest.raises(SystemExit, match=why):
        publish.run(tmp_path / "jp_grammar.json")


def test_the_catalog_punctuation_set_is_publishs():
    # catalog._PUNCT mirrors publish.JP_PUNCT, so a class example passes the same check.
    assert catalog._PUNCT.pattern == publish.JP_PUNCT.pattern


def test_the_catalog_bracket_set_is_the_word_file_tests():
    # catalog.HYPHEN_OR_BRACKET mirrors the set test_vocab_clean.py refuses in a word file.
    from test_vocab_clean import HYPHEN_OR_BRACKET
    assert catalog.HYPHEN_OR_BRACKET.pattern == HYPHEN_OR_BRACKET.pattern


@made_up
def test_two_class_points_with_one_id_fail(tmp_path, monkeypatch):
    _write_notes(tmp_path, monkeypatch,
                 lambda doc: doc["points"].append(copy.deepcopy(doc["points"][0])))
    with pytest.raises(SystemExit, match="two class points share an id"):
        catalog.load_class_notes()


# ───────────── the grammar file ─────────────

@made_up
def test_no_class_point_is_skipped(published):
    _, skipped = published
    assert skipped == []


@made_up
def test_class_points_publish_after_maris_points_in_their_lesson(published):
    doc, _ = published
    s04 = _read(INPUT_DIR / "bundles" / "s04_mari_checklist" / "lesson_bundle.json")
    for p in notes()["points"]:
        g = next(g for g in doc["grammar"] if g["lesson"] == p["lesson"])
        ids = [q["id"] for q in g["points"]]
        mari = [m["id"] for m in s04["items"] if m["lesson"] == p["lesson"]]
        assert ids[:len(mari)] == mari, "Mari's points come first"
        assert p["id"] in ids[len(mari):]


@made_up
def test_a_class_point_carries_its_draft_uses_prereqs_and_review_flag(published):
    doc, _ = published
    src = notes()["points"][0]
    p = next(q for g in doc["grammar"] for q in g["points"] if q["id"] == src["id"])
    assert p["pattern"] == src["pattern"] and p["goal"] == src["goal"]
    assert p["example"] == src["example"]
    assert p["uses"] == src["uses"]
    assert p["prereqs"] == publish.prereqs(src)
    assert p["examples"][0]["jp"] == src["example"]
    assert [q["prompt"] for q in p["practice"]] == [q["prompt"] for q in src["practice"]]
    assert p["reviewed"] is False
    # Only the published shape: the input's lesson and form list stay behind.
    assert "lesson" not in p and "requires_forms" not in p
    # The speech-only forms are drafted for class points too.
    assert any("jp_speech" in e for e in p["examples"])


@made_up
def test_the_catalog_gives_each_class_point_an_entry_from_class_notes(published):
    doc, _ = published
    entries = {e["id"]: e for e in doc["catalog"]}
    for p in notes()["points"]:
        e = entries[p["id"]]
        assert e["type"] == "grammar_point" and e["lesson"] == p["lesson"]
        assert e["title"] == p["pattern"] and e["summary"] == p["goal"]
        assert e["uses"] == p["uses"] and e["search"] == [p["example"]]
        assert e["from"] == ["class_notes.json"]
        assert e["open"] == {"screen": "grammar", "lesson": p["lesson"], "point": p["id"]}


@made_up
def test_class_notes_has_a_source_entry_with_live_counts(published):
    doc, _ = published
    src = notes()
    e = next(e for e in doc["catalog"] if e["id"] == "file.class_notes.json")
    assert e["type"] == "source_file"
    assert e["file"] == f"{catalog.INPUT_LABEL}/class_notes.json"
    assert e["counts"] == {"points": len(src["points"]), "words": len(src["words"])}


# ───────────── the word file ─────────────

@made_up
def test_class_words_join_their_lesson_with_class_ids_and_no_image(merged_course):
    vocab = _read(merged_course / "jp_lessons.json")
    before = _read(COURSE_DIR / "jp_lessons.json")
    by_n = {l["lesson"]: l for l in vocab["lessons"]}
    seen: dict[int, int] = {}
    for w in notes()["words"]:
        n = w["lesson"]
        seen[n] = seen.get(n, 0) + 1
        item = next(i for i in by_n[n]["items"] if i["id"] == f"class_L{n}_{seen[n]}")
        assert item["kana"] == w["kana"] and item["gloss"] == w["gloss"]
        assert item["kanji"] == [w["kanji"]]
        assert item.get("context") == w.get("context")
        assert "image" not in item
    # A lesson that had words keeps them first, in order. A lesson with no word list gets one.
    old = {l["lesson"]: l for l in before["lessons"]}
    for n, l in old.items():
        assert by_n[n]["items"][:len(l["items"])] == l["items"]
    new = sorted({w["lesson"] for w in notes()["words"]} - set(old))
    assert new, "the made-up notes add words to a lesson with no word list"
    assert [l["lesson"] for l in vocab["lessons"]] == sorted(by_n)
    assert vocab["itemCount"] == sum(len(l["items"]) for l in vocab["lessons"])
    assert vocab["lessonCount"] == len(vocab["lessons"])


@made_up
def test_the_word_merge_is_a_no_op_on_its_own_output(merged_course):
    path = merged_course / "jp_lessons.json"
    once = path.read_text(encoding="utf-8")
    publish.publish_class_words(path)
    assert path.read_text(encoding="utf-8") == once
    doc = json.loads(once)
    assert clean(doc) == doc, "vocab_clean keeps a class word's id and adds no image"
    # test_vocab_clean.py compares the key order too, on a real word file after a publish.
    class_words = [w for l in doc["lessons"] for w in l["items"]
                   if w["id"].startswith("class_")]
    assert any("context" in w for w in class_words), "a class word with a context is merged"
    for w in class_words:
        assert list(clean_item(w)) == list(w), w["id"]


@made_up
def test_the_word_merge_drops_a_class_word_the_notes_no_longer_hold():
    before = _read(COURSE_DIR / "jp_lessons.json")
    merged = add_class_words(before, catalog.load_class_notes()["words"])
    assert add_class_words(merged, []) == before


@made_up
def test_the_catalog_gives_each_class_word_an_entry_from_class_notes(merged_course):
    cat = catalog.build()
    rows = {w["id"]: w for w in cat["words"]}
    class_rows = [w for w in cat["words"] if w["id"].startswith("class_")]
    assert len(class_rows) == len(notes()["words"])
    for w in class_rows:
        assert re.fullmatch(r"class_L\d+_\d+", w["id"])
        assert w["from"] == ["class_notes.json"]
        assert is_kana(w["reading"])
    assert all("from" not in w for i, w in rows.items() if not i.startswith("class_"))
    lessons = {w["lesson"] for w in notes()["words"]}
    for e in cat["entries"]:
        if e["type"] == "vocabulary":
            assert ("class_notes.json" in e["from"]) == (e["lesson"] in lessons), e["id"]


# ───────────── no file ─────────────

def _without_class(doc: dict) -> dict:
    out = copy.deepcopy(doc)
    for g in out["grammar"]:
        g["points"] = [p for p in g["points"] if not p["id"].startswith("class.")]
    out["catalog"] = [e for e in out["catalog"] if not e["id"].startswith("class.")
                      and e["id"] != "file.class_notes.json"]
    return out


def test_a_missing_file_publishes_the_course_as_today(tmp_path, monkeypatch, published):
    monkeypatch.setattr(catalog, "CLASS_NOTES", tmp_path / "class_notes.json")
    assert catalog.load_class_notes() == {"reviewed": False, "points": [], "words": []}
    out = tmp_path / "jp_grammar.json"
    publish.run(out)
    bare = _read(out)
    assert not any(p["id"].startswith("class.") for g in bare["grammar"] for p in g["points"])
    assert not any(e["id"] == "file.class_notes.json" for e in bare["catalog"])
    with_notes, _ = published
    # The uses list is the same file either way, so the rest matches the run with notes.
    assert bare == _without_class(with_notes)
    # The made-up word file holds no class word, whichever course folder the run reads. A
    # real word file may hold some, and the merge would then take them out.
    words = tmp_path / "jp_lessons.json"
    shutil.copy(COURSE_FIXTURE / "jp_lessons.json", words)
    text = words.read_text(encoding="utf-8")
    assert publish.publish_class_words(words) == 0
    assert words.read_text(encoding="utf-8") == text, "the word file is not rewritten"


# ───────────── a real course input folder ─────────────

def _real_folders(tmp_path, edit_notes, class_word) -> dict:
    """A copy of the made-up inputs and course outside tests/fixtures/, so course_mode
    reads it as a real folder. [edit_notes] returns the class notes to write, or None for
    no file. [class_word] joins the word file's first lesson, as a publish wrote it."""
    inputs, course = tmp_path / "inputs", tmp_path / "course"
    shutil.copytree(INPUT_FIXTURE, inputs)
    shutil.copytree(COURSE_FIXTURE, course)
    doc = edit_notes(_read(inputs / "class_notes.json"))
    (inputs / "class_notes.json").unlink()
    if doc is not None:
        (inputs / "class_notes.json").write_text(
            json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    if class_word:
        vocab = _read(course / "jp_lessons.json")
        vocab["lessons"][0]["items"].append(class_word)
        vocab["itemCount"] += 1
        (course / "jp_lessons.json").write_text(
            json.dumps(vocab, ensure_ascii=False, indent=1), encoding="utf-8")
    return {**os.environ, "JP_COURSE_INPUT_DIR": str(inputs), "JP_COURSE_DIR": str(course)}


def _no_file(doc):
    return None


def _reviewed_notes_with_one_word_in_a_sheet_lesson(doc):
    # Mark's notes after his review: the flag is set, and no word opens a new word lesson.
    sheet_lesson = _read(COURSE_FIXTURE / "jp_lessons.json")["lessons"][0]["lesson"]
    return {**doc, "reviewed": True,
            "words": [w for w in doc["words"] if w["lesson"] == sheet_lesson][:1]}


@made_up
@pytest.mark.parametrize("edit_notes, class_word", [
    (_no_file, None),
    (_reviewed_notes_with_one_word_in_a_sheet_lesson,
     {"id": "class_L2_1", "kana": "やじるし", "gloss": "arrow", "kanji": ["矢印"]}),
], ids=["no-class-notes", "reviewed-notes-and-a-published-class-word"])
def test_this_file_passes_on_a_real_course_input_folder(tmp_path, edit_notes, class_word):
    # Backstop 6 runs the whole suite with JP_COURSE_INPUT_DIR naming the real folder
    # (docs/runbooks/course-material-upload.md). This runs this file that way, in a child
    # pytest, and reads each test's result from its own report line. The child leaves this
    # test out by name, so a lost `made_up` mark here cannot start a child of the child.
    env = _real_folders(tmp_path, edit_notes, class_word)
    run = subprocess.run(
        [sys.executable, "-m", "pytest", str(Path(__file__).resolve()), "-v",
         "-p", "no:cacheprovider",
         "-k", "not test_this_file_passes_on_a_real_course_input_folder"],
        cwd=REPO, env=env, capture_output=True, text=True, encoding="utf-8", timeout=300)
    results = dict(re.findall(r"::(\w+)(?:\[[^\]]*\])? (PASSED|SKIPPED|FAILED|ERROR)",
                              run.stdout))
    assert run.returncode == 0, run.stdout[-3000:] + run.stderr[-1000:]
    assert {name for name, result in results.items() if result == "PASSED"} == RUN_ON_ANY_INPUTS
    assert set(results.values()) == {"PASSED", "SKIPPED"}
    assert "test_the_made_up_notes_hold_points_and_words" in results, "the child ran this file"


# ───────────── the docs ─────────────

def test_the_runbook_copies_class_notes_in_step_3():
    text = RUNBOOK.read_text(encoding="utf-8")
    step3 = text[text.index("3. **Name the folder"):text.index("4. **")]
    assert "`class_notes.json`" in step3


def test_the_lesson_doc_names_class_notes():
    assert "`class_notes.json`" in LESSON_DOC.read_text(encoding="utf-8")
