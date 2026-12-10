"""Every data file has a catalog entry with live counts, and the lesson doc restates none (PIN-13).

The catalog (pipeline/jp/catalog.py) emits one `source_file` entry per data file: the
five extraction bundles, each draft, uses.json, the kanji list, corrections.json,
particle_clozes.json, particle_sentences.json, class_notes.json when it exists, and
jp_lessons.json.
Each entry carries its role, its origin and counts computed from the file. These tests
recompute the counts here, straight from the files, so a hand-typed count in the
catalog fails.

The files sit in the course input folder and the course folder, outside the repo (plan
2026-11-30-learning-mastery-build, Task 28). CI runs these tests on the made-up set in
tests/fixtures/. docs/japanese-lessons.md describes Mark's course, so the scan for a count
copied into its prose (a number that goes stale without failing anything else) runs only
when JP_COURSE_INPUT_DIR names his folder, as does the check of his published app file.
"""

from __future__ import annotations

import json
import re
import sys
import typing
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import pytest  # noqa: E402

import extraction_schemas as xs  # noqa: E402
from catalog import (  # noqa: E402
    COURSE_LABEL,
    INPUT_LABEL,
    SOURCE_BUNDLES,
    TYPES,
    build as build_catalog,
    count_label,
)
from common import BUNDLE_DIR, COURSE_DIR, INPUT_DIR  # noqa: E402

REPO = JP.parents[1]
DOC = REPO / "docs" / "japanese-lessons.md"

real_course = pytest.mark.real_course


def _read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def expected_counts() -> dict[str, dict[str, int]]:
    """Counts per data file, keyed by the catalog's `file` path, computed independently."""
    out: dict[str, dict[str, int]] = {}
    for src in SOURCE_BUNDLES:
        b = _read(BUNDLE_DIR / src / "lesson_bundle.json")
        c = {"items": len(b["items"])}
        if src == "s04_mari_checklist":
            c |= {"particles": len(b["particles"]), "lessons": len(b["lessons"])}
        out[f"{INPUT_LABEL}/bundles/{src}/lesson_bundle.json"] = c
    for f in sorted((INPUT_DIR / "drafts").glob("*.json")):
        d = _read(f)
        if isinstance(d, list):
            c = {"points": len(d)}
        else:
            c = {"points": len(d["points"]),
                 "examples": sum(len(p.get("examples", [])) for p in d["points"]),
                 "practice items": sum(len(p.get("practice", [])) for p in d["points"])}
        out[f"{INPUT_LABEL}/drafts/{f.name}"] = c
    u = _read(INPUT_DIR / "uses.json")
    out[f"{INPUT_LABEL}/uses.json"] = {
        "uses": len(u["uses"]), "points tagged": len(u["points"]),
        "particles tagged": len(u.get("particles", {}))}
    k = _read(JP / "kanji_n5_n4.json")
    out["pipeline/jp/kanji_n5_n4.json"] = {
        "N5 kanji": len(k["N5"]), "N4 kanji": len(k["N4"]),
        "operator additions": len(k.get("operator_additions", {}))}
    r = _read(INPUT_DIR / "corrections.json")
    out[f"{INPUT_LABEL}/corrections.json"] = {"approved sources": len(r["approved_sources"]),
                                              "corrections": len(r["corrections"])}
    c = _read(INPUT_DIR / "particle_clozes.json")
    out[f"{INPUT_LABEL}/particle_clozes.json"] = {"clozes": len(c["clozes"])}
    ps = _read(INPUT_DIR / "particle_sentences.json")["sentences"]
    out[f"{INPUT_LABEL}/particle_sentences.json"] = {
        "particles": len(ps), "sentences": sum(len(v) for v in ps.values())}
    # Optional (design update plan 2026-12-06, Task 16): an entry only when the file exists.
    if (INPUT_DIR / "class_notes.json").exists():
        cn = _read(INPUT_DIR / "class_notes.json")
        out[f"{INPUT_LABEL}/class_notes.json"] = {"points": len(cn["points"]),
                                                  "words": len(cn["words"])}
    v = _read(COURSE_DIR / "jp_lessons.json")
    out[f"{COURSE_LABEL}/jp_lessons.json"] = {
        "lessons": len(v["lessons"]), "words": sum(len(l["items"]) for l in v["lessons"]),
        "missing lessons": len(v.get("missingLessons", []))}
    return out


@pytest.fixture(scope="module")
def sources() -> list[dict]:
    return [e for e in build_catalog()["entries"] if e["type"] == "source_file"]


def test_every_data_file_has_one_entry(sources):
    files = [e["file"] for e in sources]
    assert len(files) == len(set(files)), "two entries name the same file"
    assert sorted(files) == sorted(expected_counts())


def test_no_entry_names_a_course_file_by_a_repo_path(sources):
    # Course material never enters the repo (D4), so an input or course file is named by
    # the variable that names its folder. Only the public kanji list is a repo file.
    for e in sources:
        if e["file"].startswith("pipeline/"):
            assert e["file"] == "pipeline/jp/kanji_n5_n4.json", e["file"]
        else:
            assert e["file"].split("/")[0] in (INPUT_LABEL, COURSE_LABEL), e["file"]


def test_every_entry_carries_live_counts(sources):
    want = expected_counts()
    for e in sources:
        assert e["counts"] == want[e["file"]], e["file"]
        for k, n in e["counts"].items():
            said = f"{n} {count_label(k, n)}"
            assert said in e["summary"], f"{e['file']}: summary omits {said}"


def test_a_count_of_one_reads_singular():
    # The summary is prose in the summary field: "1 operator addition", not "1 operator
    # additions". A key with no plural `s` is the same in both numbers.
    assert count_label("operator additions", 1) == "operator addition"
    assert count_label("operator additions", 2) == "operator additions"
    assert count_label("points tagged", 1) == "point tagged"
    assert count_label("N5 kanji", 1) == "N5 kanji"
    assert count_label("items", 0) == "items"


def test_every_entry_has_role_origin_and_a_search_target(sources):
    for e in sources:
        assert e["role"] and e["origin"] and e["source"] == e["origin"], e["file"]
        name = e["file"].rsplit("/", 1)[-1]
        # Named in its own title or search terms, so `from` and the open query can name it.
        # No app screen searches source_file entries (topic_index.dart skips them).
        assert any(name in s for s in [e["title"], *e["search"]]), e["file"]
        assert e["open"]["screen"] == "search" and e["open"]["query"], e["file"]


def test_open_query_finds_the_file_and_what_came_from_it(sources):
    # `from` records which data files an entry came from. No app screen searches by it.
    # The open query, matched against `from`, must at least find the file's own entry.
    entries = build_catalog()["entries"]
    for e in sources:
        q = e["open"]["query"]
        hits = [x for x in entries if q in x.get("from", [])]
        assert e in hits, e["file"]
    by_file = {e["file"]: e for e in sources}
    checklist = by_file[f"{INPUT_LABEL}/bundles/s04_mari_checklist/lesson_bundle.json"]
    q = checklist["open"]["query"]
    grammar = [x for x in entries if x["type"] == "grammar_point" and q in x.get("from", [])]
    assert len(grammar) == checklist["counts"]["items"]


def test_every_from_key_names_a_data_file_entry(sources):
    # `from` lists the data files an entry came from, so each key must be the key of a
    # source_file entry (its id minus the "file." prefix). A stale key, such as a gold
    # set the published drill never reads, fails here.
    keys = {e["id"].removeprefix("file.") for e in sources}
    for e in build_catalog()["entries"]:
        for k in e.get("from", []):
            assert k in keys, f"{e['id']}: from names {k!r}, which is not a data file entry"


def test_catalog_entries_validate_against_the_typed_contract(sources):
    # catalog.py builds plain dicts. CatalogEntry in pipeline/extraction_schemas.py is
    # the typed contract for them (STAGE_IO: Cataloging yields CatalogEntry). The two
    # drifted once, when source_file reached TYPES but not the Literal, and nothing
    # failed. So: every built entry validates, the Literal equals TYPES in order, and
    # every key an entry carries comes back from the model, so a field catalog.py emits
    # that the schema does not declare (pydantic drops extras silently) fails here.
    entries = build_catalog()["entries"]
    checked = xs.ResultList.model_validate({"entries": entries}).entries
    assert len(checked) == len(entries)
    assert typing.get_args(xs.CatalogEntry.model_fields["type"].annotation) == tuple(TYPES)
    for raw, model in zip(entries, checked):
        dumped = model.model_dump(by_alias=True)
        for key, value in raw.items():
            assert key in dumped and dumped[key] == value, (
                f"{raw['id']}: {key} did not survive validation"
            )
    kept = {m.file: m.counts for m in checked if m.type == "source_file"}
    assert kept == {e["file"]: e["counts"] for e in sources}


@real_course
def test_published_app_file_carries_the_source_entries(sources):
    committed = _read(COURSE_DIR / "jp_grammar.json")
    shipped = [e for e in committed["catalog"] if e["type"] == "source_file"]
    assert shipped == sources, "run: python pipeline/jp/publish.py, then upload the course"
    assert any(t["id"] == "source_file" for t in committed["types"])
    assert committed["words"] == build_catalog()["words"]


def test_every_word_has_one_catalog_word_entry():
    # Plan Task 4: beside the per-lesson vocabulary rows, the catalog carries one entry per
    # word (id, reading, gloss, lesson, verb group), keyed by the word's image-stem id.
    cat = build_catalog()
    vocab = _read(COURSE_DIR / "jp_lessons.json")
    all_words = [(l["lesson"], w) for l in vocab["lessons"] for w in l["items"]]
    assert len(cat["words"]) == len(all_words)
    assert len({w["id"] for w in cat["words"]}) == len(all_words), "two word entries share an id"
    for entry, (lesson, w) in zip(cat["words"], all_words):
        # A class word's row also names class_notes.json (Task 16).
        from_ = {"from": ["class_notes.json"]} if w["id"].startswith("class_") else {}
        assert entry == {"id": w["id"], "reading": w["kana"], "gloss": w["gloss"],
                         "lesson": lesson, "verbGroup": w.get("verbGroup"), **from_}
    rows = [e for e in cat["entries"] if e["type"] == "vocabulary"]
    assert len(rows) == len(vocab["lessons"]), "the per-lesson rows stay"


# ───────────── the lesson doc (PIN-13) ─────────────

# The words just before a number that make it a plan task or an issue number.
TASK_OR_ISSUE = re.compile(r"(?:\btask\s+|#)$", re.I)


def _prose_numbers(text: str) -> list[tuple[int, str, str]]:
    """Integers in the doc's prose, each with the words after it and its line.

    Code fences and inline code are skipped: a path or a date is not a count. A number
    glued to a word character or a hyphen (L26, s04, 8課, 3.3, PIN-13) is part of a
    name, not a count. A number after "Task" or "#" (Task 16, #359) names a plan task or an
    issue, not a count. A period that ends the sentence ("holds 620.") does not hide the
    number.
    """
    text = re.sub(r"```.*?```", "", text, flags=re.S)
    found = []
    for line in text.splitlines():
        prose = re.sub(r"`[^`]*`", "", line)
        for m in re.finditer(r"(?<![\w.{/-])\d+(?![\w}/]|\.\w)", prose):
            if TASK_OR_ISSUE.search(prose[:m.start()]):
                continue
            found.append((int(m.group()), prose[m.end():].lower(), line.strip()))
    return found


COUNT_NOUNS = ("item", "particle", "lesson", "point", "example", "practice", "use",
               "source", "correction", "word", "missing", "file", "draft", "verb", "pair")


def _restates(n: int, after: str, counts: set[int]) -> bool:
    """A count is restated when the number is one, and it is either large enough not to be
    an ordinal in prose ("Task 5", "sources 1 and 2") or it is followed by a counted noun."""
    if n not in counts:
        return False
    nxt = " ".join(re.findall(r"[a-z]+", after)[:2])
    return n >= 10 or any(nxt.startswith(w) or f" {w}" in nxt for w in COUNT_NOUNS)


def test_lesson_doc_points_to_the_catalog():
    doc = DOC.read_text(encoding="utf-8")
    assert "pipeline/jp/catalog.py" in doc and "`catalog`" in doc
    assert "not yet emitted" not in doc, "delete the Task 10 callout: the entries are emitted"
    assert "JP_COURSE_INPUT_DIR" in doc, "the doc names the course input folder"
    # The data-file table names every cataloged file.
    for f in expected_counts():
        name = f.rsplit("/", 1)[-1]
        if "/drafts/L" in f:
            name = "L<n>.json"
        elif f.endswith("lesson_bundle.json"):
            name = f.split("/")[-2]
        assert name in doc, f"the data-file table does not name {f}"


@real_course
def test_lesson_doc_restates_no_count():
    counts = {n for c in expected_counts().values() for n in c.values()}
    restated = [(n, line) for n, after, line in _prose_numbers(DOC.read_text(encoding="utf-8"))
                if _restates(n, after, counts)]
    assert not restated, f"docs/japanese-lessons.md restates catalog counts: {restated}"


def test_the_doc_scan_catches_a_restated_count():
    # The scan above must be able to fail: a copied count in prose is caught, whether
    # it is large or small and followed by what it counts, or large and ending the
    # sentence. The counts here are a course's shape, so the probe needs no real folder.
    words, small = 620, 3
    counts = {words, small, 15, 89}
    for text in (f"The vocabulary has {words} words.", f"It holds {small} items.",
                 f"The vocabulary holds {words}.", f"({small} items)",
                 f"a {words}-word vocabulary", f"Task 16 added {words} words (#89)."):
        assert any(_restates(n, a, counts) for n, a, _ in _prose_numbers(text)), text
    # Every number in the negative probe is treated as a live count, so each one must be
    # skipped on its form alone (an ordinal, a path, a dotted section, a hyphenated id, a
    # plan task or an issue number), whatever the data files count today.
    probe = ("Run sources 1 and 2 before 3 and 4. See `docs/plans/2026-10-24-x.md`, "
             "section 3.3. The rule is binding (PIN-13). Task 16 added the words, "
             "see #89 and task 15.")
    probe_counts = counts | {int(n) for n in re.findall(r"\d+", probe)}
    assert not any(_restates(n, a, probe_counts) for n, a, _ in _prose_numbers(probe))


def test_particle_sentences_has_a_source_entry(sources):
    # Plan Task 8: the drafted particle sentences are a data file with an entry of its own.
    by_file = {e["file"]: e for e in sources}
    e = by_file[f"{INPUT_LABEL}/particle_sentences.json"]
    s = _read(INPUT_DIR / "particle_sentences.json")["sentences"]
    assert e["counts"] == {"particles": len(s), "sentences": sum(len(v) for v in s.values())}
    assert e["id"] == "file.particle_sentences.json"
