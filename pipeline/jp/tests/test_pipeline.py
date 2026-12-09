"""Pipeline evals that run in CI, on the course inputs.

The extractors need the source PDFs and Mari's exported sheet, which live outside the
repo, so CI cannot re-run them. Their reviewed outputs sit in the course input folder
(JP_COURSE_INPUT_DIR/bundles/<source>/lesson_bundle.json, common.BUNDLE_DIR), outside the
repo with the drafts and the other inputs (plan 2026-11-30-learning-mastery-build, Task
28). Everything downstream of extraction is tested here: the conjugation engine against
the tutor's gold, the draft validator, the catalog and publishing with corrections.

CI runs these on the made-up inputs in tests/fixtures/inputs/ (see conftest.py). The tests
marked `real_course` check Mark's course itself, its counts and its published file, and
run only when JP_COURSE_INPUT_DIR names his folder (backstop 6).

Refresh the bundles after re-running an extractor (refuses a missing or blocked bundle):
    pipeline/.venv/Scripts/python pipeline/jp/refresh_fixtures.py
"""

from __future__ import annotations

import copy
import json
import re
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import pytest  # noqa: E402

from catalog import TYPES, build as build_catalog  # noqa: E402
from common import BUNDLE_DIR, COURSE_DIR, INPUT_DIR  # noqa: E402
from conjugate import MARI_DRILLS, conjugate, group  # noqa: E402
from course_mode import REAL_INPUTS  # noqa: E402

real_course = pytest.mark.real_course

# Values each input set pins. Mark's course is the real one, the made-up set is in
# tests/fixtures/inputs/.
if REAL_INPUTS:
    TYPE_COUNTS = {"grammar_point": 89, "particle": 15, "reference_table": 4,
                   "verb_pair": 35, "conjugation": 12}
    # A reviewed correction that rewrote part of a point's example, and its cell and verb.
    CORRECTED_POINT = ("mari.L42.3", "みっかも", "3にち")
    CORRECTED_CELL = ("months", "11", "〜か月")
    # The sign a reviewed correction writes in hiragana (plan A7).
    SIGN = ("mari.L33.3", "「たちいりきんし」")
else:
    TYPE_COUNTS = {"grammar_point": 3, "particle": 2, "reference_table": 4,
                   "verb_pair": 4, "conjugation": 12}
    CORRECTED_POINT = ("made.L1.1", "みっかも", "3にち")
    CORRECTED_CELL = ("months", "1", "〜か月")
    SIGN = ("made.L2.1", "「いりぐち」")


def bundle(source: str) -> dict:
    return json.loads((BUNDLE_DIR / source / "lesson_bundle.json").read_text(encoding="utf-8"))


def vocabulary() -> dict:
    return json.loads((COURSE_DIR / "jp_lessons.json").read_text(encoding="utf-8"))


def class_points() -> list[dict]:
    """The grammar points of class_notes.json (Task 16), none when the file is absent."""
    path = INPUT_DIR / "class_notes.json"
    return json.loads(path.read_text(encoding="utf-8"))["points"] if path.exists() else []


def blankable(s04: dict) -> dict:
    """The first particle whose example holds its expression, so publish blanks it."""
    return next(pa for pa in s04["particles"] if pa["expression"] in pa["example"])


def hand_cloze_id() -> str:
    """The first particle with a hand-written cloze that accepts another spelling."""
    clozes = json.loads((INPUT_DIR / "particle_clozes.json").read_text(encoding="utf-8"))["clozes"]
    return next(pid for pid, c in clozes.items() if c.get("accepted"))


# ───────────── conjugation engine vs the tutor ─────────────

PAST_TO_DIC = {"いった": "いく", "かった": "かう", "あった": "ある", "おきた": "おきる",
               "した": "する", "きた": "くる"}


def mari_rows() -> list[dict]:
    return [i for i in bundle("s05_mari_verb_forms")["items"]
            if not i["section"].startswith("long_short")]


@pytest.mark.parametrize("row", mari_rows(), ids=lambda r: f"{r['dictionary']}-{r['section']}")
def test_engine_matches_every_mari_conjugation(row):
    assert conjugate(row["dictionary"], row["group"])[row["section"]] == row["result"]


def long_short_rows() -> list[dict]:
    return [i for i in bundle("s05_mari_verb_forms")["items"]
            if i["section"].startswith("long_short") and isinstance(i["group"], int)]


@pytest.mark.parametrize("row", long_short_rows(), ids=lambda r: f"{r['short_affirmative']}-{r['section']}")
def test_engine_matches_mari_long_and_short_forms(row):
    past = row["section"].endswith("past")
    dic = PAST_TO_DIC[row["short_affirmative"]] if past else row["short_affirmative"]
    c = conjugate(dic, row["group"])
    stem = c["masu"][:-2]
    assert row["long_affirmative"] == stem + ("ました" if past else "ます")
    assert row["long_negative"] == stem + ("ませんでした" if past else "ません")
    assert row["short_affirmative"] == (c["ta"] if past else dic)
    assert row["short_negative"] == c["nai"][:-1] + ("かった" if past else "い")


def test_both_gold_sets_have_rows():
    # The made-up set holds rows of both kinds, so the two tests above never pass on none.
    assert mari_rows() and long_short_rows()


@real_course
def test_gold_set_is_complete():
    # 150 single-form cells + 12 verb rows of 4 long/short forms = 198 conjugations.
    # A smaller number means the bundle lost rows, and the engine tests above would
    # pass on less evidence.
    assert len(mari_rows()) == 150
    assert len(long_short_rows()) == 12


@real_course
@pytest.mark.parametrize("pattern", list(MARI_DRILLS))
def test_engine_reproduces_mari_checklist_examples(pattern):
    point = next(p for p in bundle("s04_mari_checklist")["items"] if p["pattern"] == pattern)
    given = [s.strip().rstrip("！") for s in point["example"].split("／")]
    assert given == [conjugate(v, group(v).pop())[f] for v, f in MARI_DRILLS[pattern]]


def test_group_agrees_with_lesson_30_hand_labels():
    lessons = vocabulary()["lessons"]
    verbs = [i for l in lessons for i in l["items"] if "verbGroup" in i]
    assert verbs
    for v in verbs:
        assert v["verbGroup"] in group(v["dictionary"]), v["dictionary"]
        assert conjugate(v["dictionary"], v["verbGroup"])["masu"] == v["kana"]
        assert conjugate(v["dictionary"], v["verbGroup"])["te"] == v["teForm"]


def test_ambiguous_verbs_never_resolve_silently():
    assert group("かえる") == {1, 2}
    assert group("はいる") == {1}
    assert group("でる") == {2}


# ───────────── catalog ─────────────

def test_catalog_types_and_uses():
    cat = build_catalog()
    known_uses = {u["id"] for u in cat["uses"]}
    by_type = {}
    for e in cat["entries"]:
        assert e["type"] in TYPES
        assert set(e["uses"]) <= known_uses, e["id"]
        if e["type"] == "source_file":
            continue  # data files carry no uses; test_catalog_sources.py covers them
        if e["type"] != "vocabulary":
            assert e["uses"], f"{e['id']} has no uses, so sort by use never finds it"
        by_type[e["type"]] = by_type.get(e["type"], 0) + 1
    # One vocabulary entry per word lesson, measured from the file so a new lesson moves both.
    word_lessons = len(vocabulary()["lessons"])
    # TYPE_COUNTS pins Mari's points. The class points (Task 16) add theirs, measured from
    # class_notes.json, which is optional.
    assert by_type == {**TYPE_COUNTS, "vocabulary": word_lessons,
                       "grammar_point": TYPE_COUNTS["grammar_point"] + len(class_points())}


# ───────────── publishing ─────────────

@pytest.fixture(scope="module")
def published(tmp_path_factory):
    import publish
    out = tmp_path_factory.mktemp("pub") / "jp_grammar.json"
    doc, skipped = publish.run(out)
    return doc, skipped, out


@pytest.fixture(scope="module")
def doc(published):
    """The app file a fresh publish of the inputs writes."""
    return json.loads(published[2].read_text(encoding="utf-8"))


def test_no_draft_is_skipped(published):
    _, skipped, _ = published
    assert skipped == []


def test_every_lesson_is_drafted_with_four_items(doc):
    assert [g["lesson"] for g in doc["grammar"]] == bundle("s04_mari_checklist")["lessons"]
    for g in doc["grammar"]:
        assert g["status"] == "draft"
        for p in g["points"]:
            assert len(p["practice"]) >= 4, p["id"]


@real_course
def test_the_course_drafts_lessons_26_to_50(doc):
    assert [g["lesson"] for g in doc["grammar"]] == list(range(26, 51))


def test_reviewed_corrections_are_applied(doc):
    pid, fixed, stale = CORRECTED_POINT
    ex = next(p for g in doc["grammar"] for p in g["points"] if p["id"] == pid)
    assert fixed in ex["example"] and stale not in ex["example"]
    table, row, col = CORRECTED_CELL
    cells = next(t for t in doc["reference"] if t["id"] == table)["cells"]
    cell = next(c for c in cells if c["row"] == row and c["col"] == col)
    assert cell["mark"] == "sound_change"
    assert any(v["dictionary"] == "かえる" and v["group"] == 2
               for v in doc["conjugation"]["verbs"])


def test_every_correction_lands_on_its_item():
    # Each reviewed correction names an item and a field, and that field holds its `to`
    # once the corrections are applied.
    import publish
    review = json.loads(publish.CORRECTIONS.read_text(encoding="utf-8"))
    bundles = {s: bundle(s) for s in review["approved_sources"]}
    publish.apply_corrections(bundles, review)
    assert review["corrections"]
    for c in review["corrections"]:
        item = next(i for i in bundles[c["source"]]["items"] if i["id"] == c["item"])
        if isinstance(c["to"], str):
            assert c["to"] in item[c["field"]], c["item"]
        else:
            assert item[c["field"]] == c["to"], c["item"]


@real_course
def test_committed_app_file_matches_a_fresh_publish(published):
    # The account holds the course folder's jp_grammar.json. If a draft, a correction or
    # the catalog changed without re-running publish.py, the phone gets stale content.
    _, _, out = published
    fresh = json.loads(out.read_text(encoding="utf-8"))
    committed = json.loads((COURSE_DIR / "jp_grammar.json").read_text(encoding="utf-8"))
    assert committed == fresh, "run: python pipeline/jp/publish.py, then upload the course"


# ───────────── mastery data (plan Task 4) ─────────────

KANJI = re.compile(r"[一-鿿々]")


def hiragana_strings(doc: dict):
    """Every string the app shows in hiragana mode, with a readable place. The `_ruby`
    twins are the kanji mode, the reference tables print a counter's written form, and a
    textbook pair's `kanji_*` sentences are its kanji mode, so none of those is here."""
    for g in doc["grammar"]:
        for p in g["points"]:
            yield f"{p['id']} example", p["example"]
            for i, e in enumerate(p.get("examples", [])):
                yield f"{p['id']} ex{i}", e["jp"]
            for i, q in enumerate(p.get("practice", [])):
                for s in [q.get("prompt", ""), q.get("answer", ""), *q.get("accepted", []),
                          *q.get("options", []), *q.get("why_wrong", {})]:
                    yield f"{p['id']} p{i}", s
    for pa in doc["particles"]:
        c = pa["cloze"]
        for s in [pa["expression"], pa["example"], c["prompt"], c["answer"], *c["accepted"]]:
            yield pa["id"], s
        for i, x in enumerate(pa.get("sentences", [])):
            for s in [x["prompt"], x["answer"], *x["accepted"]]:
                yield f"{pa['id']} sentence {i}", s
    for i, pr in enumerate(doc["pairs"]):
        yield f"pair {i}", pr["ex_transitive"]
        yield f"pair {i}", pr["ex_intransitive"]
    for e in doc["catalog"]:
        if e["type"] in ("grammar_point", "particle"):
            for s in e["search"]:
                yield f"catalog {e['id']}", s


def test_no_hiragana_mode_string_holds_a_kanji(doc):
    bad = [(where, s) for where, s in hiragana_strings(doc) if KANJI.search(s)]
    assert bad == [], f"kanji in hiragana mode: {bad}"
    pid, start = SIGN
    sign = next(p for g in doc["grammar"] for p in g["points"] if p["id"] == pid)
    assert sign["example"].startswith(start)


def test_every_particle_has_a_cloze_probe(doc):
    s04 = bundle("s04_mari_checklist")
    assert [pa["id"] for pa in doc["particles"]] == [pa["id"] for pa in s04["particles"]]
    sources = set()
    for pa in doc["particles"]:
        c = pa["cloze"]
        assert c["prompt"].count("＿＿") == 1, pa["id"]
        assert c["answer"] and c["answer"] not in c["prompt"], pa["id"]
        # Filled in, the cloze gives back the particle's own example.
        assert any(c["prompt"].replace("＿＿", a) == pa["example"]
                   for a in [c["answer"], *c["accepted"]]), pa["id"]
        verbatim = pa["expression"] in pa["example"]
        assert c["from"] == ("example" if verbatim else "particle_clozes.json"), pa["id"]
        sources.add(c["from"])
    assert sources == {"example", "particle_clozes.json"}, "both kinds of cloze are tested"


def _hand_clozes(tmp_path, monkeypatch, edit) -> None:
    """Point publish.CLOZES at a copy of particle_clozes.json after `edit` changed it."""
    import publish
    doc = json.loads(publish.CLOZES.read_text(encoding="utf-8"))
    edit(doc["clozes"])
    path = tmp_path / "particle_clozes.json"
    path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    monkeypatch.setattr(publish, "CLOZES", path)


def test_a_particle_with_no_cloze_fails_the_publish(tmp_path, monkeypatch):
    import publish
    s04 = copy.deepcopy(bundle("s04_mari_checklist"))
    hand = next(pa for pa in s04["particles"] if pa["expression"] not in pa["example"])
    hand["id"] = "made.particle.99"
    with pytest.raises(SystemExit, match="no such particle"):
        publish.particle_clozes(s04)
    s04 = copy.deepcopy(bundle("s04_mari_checklist"))
    hand = next(pa for pa in s04["particles"] if pa["expression"] not in pa["example"])
    hand["example"] = hand["expression"] + "です。"  # now blankable: the hand cloze is stale
    with pytest.raises(SystemExit, match="stale"):
        publish.particle_clozes(s04)
    # The guard A15 rests on: a hand-cloze particle whose cloze is missing from the file.
    pid = hand_cloze_id()
    _hand_clozes(tmp_path, monkeypatch, lambda clozes: clozes.pop(pid))
    with pytest.raises(SystemExit, match="has no cloze for it"):
        publish.particle_clozes(bundle("s04_mari_checklist"))


def test_a_hand_cloze_that_does_not_fill_back_to_its_example_fails(tmp_path, monkeypatch):
    import publish
    pid = hand_cloze_id()
    _hand_clozes(tmp_path, monkeypatch,
                 lambda clozes: clozes[pid].update(prompt="やすい＿＿、かいます。"))
    with pytest.raises(SystemExit, match="filled in is not its example"):
        publish.particle_clozes(bundle("s04_mari_checklist"))


def test_a_cloze_that_shows_its_answer_fails():
    import publish
    s04 = copy.deepcopy(bundle("s04_mari_checklist"))
    pa = blankable(s04)
    # Blanking the first leaves the second in view.
    pa["example"] = f"{pa['expression']}{pa['expression']} わかります。"
    with pytest.raises(SystemExit, match="one blank and must not show its answer"):
        publish.particle_clozes(s04)


def test_a_cloze_that_is_not_kana_fails():
    import publish
    s04 = copy.deepcopy(bundle("s04_mari_checklist"))
    pa = blankable(s04)
    pa["expression"] = "通訳" + pa["expression"]
    pa["example"] = pa["expression"] + " はたらいて います。"
    with pytest.raises(SystemExit, match="cloze not kana"):
        publish.particle_clozes(s04)


def test_an_unknown_required_form_fails_the_publish():
    import publish
    with pytest.raises(SystemExit, match="maps to no conjugation idea"):
        publish.prereqs({"id": "x", "requires_forms": ["bogus"]})


def test_catalog_search_terms_are_the_corrected_text():
    # catalog.build() without bundles applies the s04 corrections itself, so a search
    # term is the text the app shows: the printed sign reads in hiragana.
    import publish
    review = json.loads(publish.CORRECTIONS.read_text(encoding="utf-8"))
    entries = {e["id"]: e for e in build_catalog()["entries"] if e["type"] == "grammar_point"}
    s04_fixes = [c for c in review["corrections"] if c["source"] == "s04_mari_checklist"]
    assert s04_fixes
    for c in s04_fixes:
        assert c["to"] in entries[c["item"]]["search"][0], c["item"]
        assert c["from"] not in entries[c["item"]]["search"][0], c["item"]
    pid, start = SIGN
    entry = entries[pid]
    assert entry["search"][0].startswith(start)
    assert not any(KANJI.search(s) for s in entry["search"]), entry["search"]


def test_every_point_carries_its_form_prereqs(doc):
    import publish
    conj = {e["id"] for e in doc["catalog"] if e["type"] == "conjugation"}
    forms = {p["id"]: p.get("requires_forms") or []
             for p in [*bundle("s04_mari_checklist")["items"], *class_points()]}
    points = [p for g in doc["grammar"] for p in g["points"]]
    assert len(points) == len(forms)
    for p in points:
        assert set(p["prereqs"]) <= conj, p["id"]
        want = [x for f in forms[p["id"]] for x in publish.FORM_PREREQS[f]]
        assert p["prereqs"] == list(dict.fromkeys(want)), p["id"]
    by_id = {p["id"]: p["prereqs"] for p in points}
    te = next(i for i, f in forms.items() if f == ["te"])
    assert by_id[te] == ["conj.te"]
    plain = next(i for i, f in forms.items() if f == ["plain"])
    assert by_id[plain] == ["conj.nai", "conj.ta"]


def test_published_words_are_one_per_word_of_the_vocabulary(doc):
    vocab = vocabulary()
    want = [(w["id"], w["kana"], w["gloss"], l["lesson"], w.get("verbGroup"))
            for l in vocab["lessons"] for w in l["items"]]
    got = [(w["id"], w["reading"], w["gloss"], w["lesson"], w["verbGroup"]) for w in doc["words"]]
    assert got == want


# ───────────── OPM schema ─────────────

def test_opm_stage_graph_composes():
    import extraction_schemas
    extraction_schemas._check()


def test_every_particle_has_its_english(doc):
    for p in doc["particles"]:
        assert p["example_en"].strip(), p["id"]
        assert p["example_en_reviewed"] is False, "flip only after Mark reviews the English"


def test_a_particle_with_no_english_fails_the_publish(tmp_path, monkeypatch):
    import publish
    doc = json.loads(publish.PARTICLE_EN.read_text(encoding="utf-8"))
    doc["english"].pop(next(iter(doc["english"])))
    f = tmp_path / "particle_english.json"
    f.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    monkeypatch.setattr(publish, "PARTICLE_EN", f)
    with pytest.raises(SystemExit, match="no English for"):
        publish.run(tmp_path / "jp_grammar.json")


# ───────────── particle sentences (plan Task 8, PIN-4) ─────────────

def _sentences_file() -> dict:
    """The input particle_sentences.json, never a copy a test pointed publish at."""
    return json.loads((INPUT_DIR / "particle_sentences.json").read_text(encoding="utf-8"))


def _particle_sentences(tmp_path, monkeypatch, edit) -> None:
    """Point publish.PARTICLE_SENTENCES at a copy of the input particle_sentences.json
    after `edit` changed its `sentences` map. Each call starts from the input file, so
    one test's edits never stack."""
    import publish
    doc = _sentences_file()
    edit(doc["sentences"])
    path = tmp_path / "particle_sentences.json"
    path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    monkeypatch.setattr(publish, "PARTICLE_SENTENCES", path)


def test_every_particle_has_three_particle_sentences(doc):
    # End state 7: the lesson example's cloze first, then the two drafted sentences.
    src = _sentences_file()
    prompts = []
    for pa in doc["particles"]:
        ss = pa["sentences"]
        assert len(ss) == 3, pa["id"]
        first = ss[0]
        assert {k: first[k] for k in ("prompt", "answer", "accepted", "from")} == pa["cloze"]
        assert first["english"] == pa["example_en"], pa["id"]
        assert [s["from"] for s in ss[1:]] == ["particle_sentences.json"] * 2, pa["id"]
        assert [{k: s[k] for k in ("prompt", "answer", "accepted", "english")}
                for s in ss[1:]] == src["sentences"][pa["id"]], pa["id"]
        for s in ss:
            assert s["prompt"].count("＿＿") == 1 and s["answer"] == pa["cloze"]["answer"]
            assert s["english"].strip(), pa["id"]
            assert not KANJI.search(s["prompt"] + s["answer"] + "".join(s["accepted"]))
        prompts += [s["prompt"] for s in ss]
    assert len(prompts) == len(set(prompts)), "two particle sentences share a prompt"


def test_particle_sentences_are_marked_unreviewed(doc):
    # PIN-4: each sentence carries the review flag of the file its English came from,
    # and the drafted ones ship unreviewed.
    import publish
    en = json.loads(publish.PARTICLE_EN.read_text(encoding="utf-8"))
    for pa in doc["particles"]:
        first, *drafted = pa["sentences"]
        assert first["reviewed"] is bool(en.get("reviewed")), pa["id"]
        for s in drafted:
            assert s["reviewed"] is False, "flip only after Mark reviews the sentences"


def test_particle_sentences_with_no_review_flag_publish_unreviewed(tmp_path, monkeypatch):
    import publish
    doc = _sentences_file()
    doc.pop("reviewed", None)
    path = tmp_path / "particle_sentences.json"
    path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    monkeypatch.setattr(publish, "PARTICLE_SENTENCES", path)
    out = publish.particles(bundle("s04_mari_checklist"))
    assert all(s["reviewed"] is False for p in out for s in p["sentences"][1:])


def test_stale_particle_sentences_fail_the_publish(tmp_path, monkeypatch):
    import publish
    s04 = bundle("s04_mari_checklist")
    pid = blankable(s04)["id"]
    hand = hand_cloze_id()
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss.update({"made.particle.99": ss[pid]}))
    with pytest.raises(SystemExit, match="no such particle"):
        publish.particles(s04)
    _particle_sentences(tmp_path, monkeypatch, lambda ss: ss.pop(pid))
    with pytest.raises(SystemExit, match="needs 2 sentences"):
        publish.particles(s04)
    _particle_sentences(tmp_path, monkeypatch, lambda ss: ss[pid].pop())
    with pytest.raises(SystemExit, match="needs 2 sentences"):
        publish.particles(s04)
    # A sentence written for another answer than the particle's cloze is stale.
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[pid][0].update(answer="なにか"))
    with pytest.raises(SystemExit, match="stale"):
        publish.particles(s04)
    # A sentence that drops a spelling the particle's cloze accepts is stale too.
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[hand][0].update(accepted=[]))
    with pytest.raises(SystemExit, match="stale"):
        publish.particles(s04)
    # A drafted sentence that repeats the lesson example adds no variety.
    ex = next(c for p, c in zip(s04["particles"], publish.particle_clozes(s04))
              if p["id"] == pid)
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[pid][0].update(prompt=ex["prompt"]))
    with pytest.raises(SystemExit, match="repeats"):
        publish.particles(s04)
    # Two drafted sentences with one prompt add no variety either.
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[pid][0].update(prompt=ss[pid][1]["prompt"]))
    with pytest.raises(SystemExit, match="share a prompt"):
        publish.particles(s04)


def test_leaking_particle_sentences_fail_the_publish(tmp_path, monkeypatch):
    import publish
    s04 = bundle("s04_mari_checklist")
    pa = blankable(s04)
    pid, answer = pa["id"], pa["expression"]
    for edit in ({"prompt": f"ほんとうに{answer} ＿＿ はたらいて います。"},  # shows its answer
                 {"prompt": "ほんとうに はたらいて います。"},               # no blank
                 {"prompt": "ほんとうに＿＿ ＿＿ はたらいて います。"}):      # two blanks
        _particle_sentences(tmp_path, monkeypatch,
                            lambda ss, e=edit: ss[pid][0].update(e))
        with pytest.raises(SystemExit, match="one blank and must not show its answer"):
            publish.particles(s04)
    # A prompt that shows a spelling the cloze accepts leaks too.
    hand = hand_cloze_id()
    spelling = _sentences_file()["sentences"][hand][0]["accepted"][0]
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[hand][0].update(
                            prompt=f"この ほんは {spelling}＿＿ かかれました。"))
    with pytest.raises(SystemExit, match="one blank and must not show its answer"):
        publish.particles(s04)


def test_particle_sentences_that_are_not_kana_or_lack_english_fail(tmp_path, monkeypatch):
    import publish
    s04 = bundle("s04_mari_checklist")
    pid = blankable(s04)["id"]
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[pid][0].update(prompt="通訳＿＿ はたらいて います。"))
    with pytest.raises(SystemExit, match="not kana"):
        publish.particles(s04)
    _particle_sentences(tmp_path, monkeypatch,
                        lambda ss: ss[pid][0].update(english=" "))
    with pytest.raises(SystemExit, match="no English"):
        publish.particles(s04)


def test_particle_sentences_carry_their_judge_pass():
    # Plan Task 8: the drafts were checked by an independent judge pass, recorded in the
    # file. Its last round read every sentence and left no finding open.
    src = _sentences_file()
    judge = src["judge"]
    assert judge["judge"] == "independent-lm"
    total = sum(len(v) for v in src["sentences"].values())
    last = judge["rounds"][-1]
    assert last["checked"] == total and last["findings"] == []
    for r in judge["rounds"]:
        for f in r["findings"]:
            assert f["particle"] in src["sentences"] and f["applied"], f
