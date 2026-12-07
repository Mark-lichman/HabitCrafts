"""Kanji twins: the 漢字{かんじ} helpers in ruby.py and the twin checks in publish.py.

Covers the red-team's cases (PIN-5, PIN-9, PIN-11): one bracket per kanji word with
okurigana outside, `買い物{かいもの}` rejected, a `_ruby` twin beside every Japanese
draft field, why_wrong keyed by the hiragana option, and twins carried into the app
file.

The drafts and bundles come from the course input folder (common.INPUT_DIR), the made-up
set in tests/fixtures/inputs/ unless JP_COURSE_INPUT_DIR names Mark's folder. The tests
marked `real_course` check his course's own text (plan 2026-11-30, Task 28).
"""

from __future__ import annotations

import copy
import json
import shutil
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import pytest  # noqa: E402

import publish  # noqa: E402
import ruby  # noqa: E402
import s03_pairs_textbook  # noqa: E402
import stages  # noqa: E402
from common import BUNDLE_DIR, INPUT_DIR  # noqa: E402
from ruby import HAS_KANJI, kana_of, plain_of, ruby_errors  # noqa: E402

DRAFTS = INPUT_DIR / "drafts"


# ───────────── reading-of and the bracket rule ─────────────

def test_okurigana_outside_the_brackets_passes():
    assert kana_of("買{か}い物{もの}") == "かいもの"
    assert ruby_errors("買{か}い物{もの}", "かいもの") == []


def test_bracket_over_okurigana_is_rejected():
    # The red-team probe: the old kana_of read this as かいものい物.
    assert kana_of("買い物{かいもの}") != "かいもの"
    errs = ruby_errors("買い物{かいもの}", "かいもの")
    assert errs and "no reading" in errs[0]


def test_reading_of_replaces_every_bracket():
    assert kana_of("電気{でんき}を つけて、本{ほん}を 読{よ}みます。") == "でんきを つけて、ほんを よみます。"
    assert plain_of("電気{でんき}を 読{よ}みます。") == "電気を 読みます。"


def test_repeat_mark_belongs_to_the_base():
    assert ruby_errors("人々{ひとびと}が 来{き}ました。", "ひとびとが きました。") == []


@pytest.mark.parametrize("ruby_text, kana, plain", [
    # The red-team's positive inputs: a kanji after a hiragana prefix, a multi-kanji
    # word before a particle and another before する, the repeat mark inside a word,
    # and a reading that is not the sum of its kanji.
    ("お茶{ちゃ}を のみます。", "おちゃを のみます。", "お茶を のみます。"),
    ("日本語{にほんご}を 勉強{べんきょう}します。", "にほんごを べんきょうします。",
     "日本語を 勉強します。"),
    ("時々{ときどき} 行{い}きます。", "ときどき いきます。", "時々 行きます。"),
    ("三日{みっか}です。", "みっかです。", "三日です。"),
])
def test_red_team_positive_inputs_pass(ruby_text, kana, plain):
    assert ruby_errors(ruby_text, kana) == []
    assert kana_of(ruby_text) == kana
    assert plain_of(ruby_text) == plain


@pytest.mark.parametrize("ruby_text, kana, why", [
    # The mirror of each positive input: one slip in the twin, named by its error.
    ("お{お}茶{ちゃ}を のみます。", "おちゃを のみます。", "does not follow a kanji"),
    ("日本語{にほんご}を 勉強します。", "にほんごを べんきょうします。", "no reading"),
    ("時々{ときどき} 行{い}きます。", "ときどき ゆきます。", "is not the hiragana"),
    ("三日{さんにち}です。", "みっかです。", "is not the hiragana"),
])
def test_red_team_inputs_with_one_slip_are_rejected(ruby_text, kana, why):
    errs = ruby_errors(ruby_text, kana)
    assert errs and why in errs[0], errs


@pytest.mark.parametrize("bad, kana, why", [
    ("か{か}います", "かいます", "does not follow a kanji"),
    ("{か}います", "かいます", "does not follow a kanji"),
    ("買{}います", "かいます", "no reading"),
    ("買{買}います", "かいます", "holds a kanji"),
    ("買います", "かいます", "no reading"),
    ("買{う}います", "かいます", "is not the hiragana"),
    ("買{か}いました", "かいます", "is not the hiragana"),
    # A katakana or Latin base: loanwords are written without brackets (PIN-8), so the
    # kanji-only base rule (PIN-11) rejects the bracket.
    ("ピザ{ぴざ}を 食{た}べる。", "ピザを たべる。", "does not follow a kanji"),
    ("CD{しーでぃー}を 聞{き}く。", "CDを きく。", "does not follow a kanji"),
    # Katakana mixed into a kanji base: the brace follows 屋, so the base rule passes
    # and the reading-mismatch arm rejects it (ピザ is read twice).
    ("ピザ屋{ぴざや}を 食{た}べる。", "ピザやを たべる。", "is not the hiragana"),
])
def test_bad_twins_are_rejected(bad, kana, why):
    errs = ruby_errors(bad, kana)
    assert errs and why in errs[0], errs


def test_hiragana_word_repeats_its_hiragana_and_katakana_stays():
    assert ruby_errors("あした パンを 食{た}べる。", "あした パンを たべる。") == []
    assert ruby_errors("ありがとう", "ありがとう") == []
    # The mirror of the rejected ピザ{ぴざ} and CD{しーでぃー} rows: the same loanwords
    # pass when left unbracketed, as PIN-8 writes them.
    assert ruby_errors("ピザを 食{た}べる。", "ピザを たべる。") == []
    assert ruby_errors("CDを 聞{き}く。", "CDを きく。") == []
    # The mirror of the rejected ピザ屋{ぴざや} row: the bracket on the kanji alone passes.
    assert ruby_errors("ピザ屋{や}を 食{た}べる。", "ピザやを たべる。") == []


def test_s03_imports_the_helpers_from_ruby():
    assert s03_pairs_textbook.kana_of is ruby.kana_of
    assert s03_pairs_textbook.plain_of is ruby.plain_of
    assert not hasattr(s03_pairs_textbook, "RUBY")


@pytest.mark.real_course
def test_s03_transcription_reads_the_same_as_its_bundle():
    # The move must not change any textbook reading already extracted and reviewed.
    items = json.loads((BUNDLE_DIR / "s03_pairs_textbook" / "lesson_bundle.json")
                       .read_text(encoding="utf-8"))["items"]
    by_id = {i["id"]: i for i in items}
    for n, (tr, intr) in enumerate(s03_pairs_textbook.TRANSCRIPTION["pairs"], start=1):
        it = by_id[f"s03_pairs_textbook.{n}"]
        assert kana_of(tr) == it["transitive_kana"]
        assert kana_of(intr) == it["intransitive_kana"]
    for side in ("transitive", "intransitive"):
        for n, ex in enumerate(s03_pairs_textbook.TRANSCRIPTION["examples"][side], start=1):
            assert kana_of(ex) == by_id[f"s03_pairs_textbook.ex.{side}.{n}"]["kana"]


def test_publish_claims_kanji_validating_for_its_twin_checks():
    # The twin checks run in publish.check_draft (check_twin, ruby_errors), so the
    # registry names KanjiValidating on publish.py as well as on ruby.py (PIN-12).
    assert publish.ruby_errors is ruby.ruby_errors
    assert "KanjiValidating" in stages.STAGES["publish.py"]
    assert "KanjiValidating" in stages.STAGES["ruby.py"]


# ───────────── check_draft: a _ruby twin beside every Japanese field ─────────────

@pytest.fixture(scope="module")
def mari():
    # Mari's points as publish.run() sees them: with the reviewed corrections applied.
    review = json.loads(publish.CORRECTIONS.read_text(encoding="utf-8"))
    bundles = {s: publish.load(s) for s in review["approved_sources"]}
    publish.apply_corrections(bundles, review)
    return {p["id"]: p for p in bundles["s04_mari_checklist"]["items"]}


def _draft_files() -> list[Path]:
    return sorted(DRAFTS.glob("L*.json"), key=lambda f: int(f.stem[1:]))


def _draft(n: int | None = None) -> dict:
    """Lesson [n]'s draft, or the first lesson's. Its first practice item is a fill with no
    accepted spelling and its third a choose with three options, as the tests below use."""
    f = DRAFTS / f"L{n}.json" if n is not None else _draft_files()[0]
    return json.loads(f.read_text(encoding="utf-8"))


def drop_twins(d: dict) -> dict:
    """A copy of the draft with every `_ruby` key removed, whatever the committed state."""
    d = copy.deepcopy(d)
    for p in d["points"]:
        for o in [*p["examples"], *p["practice"]]:
            for k in [k for k in o if k.endswith("_ruby")]:
                del o[k]
    return d


def add_twins(d: dict) -> dict:
    """Give every Japanese field a twin that repeats its hiragana (always valid)."""
    d = copy.deepcopy(d)
    for p in d["points"]:
        for e in p["examples"]:
            e["jp_ruby"] = e["jp"]
        for q in p["practice"]:
            q["prompt_ruby"] = q["prompt"]
            q["answer_ruby"] = q["answer"]
            q["accepted_ruby"] = list(q.get("accepted", []))
            if "options" in q:
                q["options_ruby"] = list(q["options"])
    return d


def test_drafts_without_twins_pass_while_twins_are_optional(mari, monkeypatch):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", False)
    # drop_twins pins the 'twin absent, flag false' branch whatever the committed drafts hold.
    assert publish.check_draft(drop_twins(_draft()), mari) == []


def test_every_committed_draft_passes_under_the_shipped_flag(mari):
    # Holds before Task 5 (twins optional, none present) and after it (twins required,
    # all present). It fails if REQUIRE_RUBY flips before every draft carries valid twins.
    files = _draft_files()
    assert files, "the input folder holds drafts"
    for f in files:
        d = json.loads(f.read_text(encoding="utf-8"))
        assert publish.check_draft(d, mari) == [], f.name


def test_shipped_flag_requires_twins(mari):
    # No monkeypatch: this pins the shipped value. Task 5 flipped REQUIRE_RUBY to True
    # and every draft carries its twins, so a revert to False must fail here (PIN-9).
    assert publish.REQUIRE_RUBY is True
    errs = publish.check_draft(drop_twins(_draft()), mari)
    assert any("missing jp_ruby" in e for e in errs)


def test_missing_twins_fail_when_required(mari, monkeypatch):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", True)
    errs = publish.check_draft(drop_twins(_draft()), mari)
    for field in ("jp_ruby", "prompt_ruby", "answer_ruby", "accepted_ruby", "options_ruby"):
        assert any(f"missing {field}" in e for e in errs), field
    assert publish.check_draft(add_twins(_draft()), mari) == []


def _kanji_example(d: dict) -> tuple[int, int, str]:
    """The point and example index of the first example whose twin holds a kanji, and
    that twin."""
    return next((i, j, e["jp_ruby"]) for i, p in enumerate(d["points"])
                for j, e in enumerate(p["examples"]) if HAS_KANJI.search(e.get("jp_ruby", "")))


def test_kanji_twins_pass(mari, monkeypatch):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", True)
    i, j, twin = _kanji_example(_draft())
    d = add_twins(_draft())
    ex = d["points"][i]["examples"][j]
    assert ex["jp_ruby"] == ex["jp"] != twin
    ex["jp_ruby"] = twin
    assert publish.check_draft(d, mari) == []


@pytest.mark.real_course
def test_the_course_88_example_takes_its_kanji_twin(mari, monkeypatch):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", True)
    d = add_twins(_draft(26))
    ex = d["points"][0]["examples"][0]
    assert ex["jp"] == "あたまが いたいんです。"
    ex["jp_ruby"] = "頭{あたま}が 痛{いた}いんです。"
    assert publish.check_draft(d, mari) == []


@pytest.mark.real_course
def test_the_sign_example_is_hiragana_and_no_example_is_exempt(mari, monkeypatch):
    # Plan A7: mari.L33.3's first example quoted the sign 「立入禁止」 in kanji, behind a
    # hard-coded exemption. A reviewed correction now writes the sign in hiragana, the
    # draft matches it, and a kanji example fails the draft like any other.
    monkeypatch.setattr(publish, "REQUIRE_RUBY", True)
    d = add_twins(_draft(33))
    ex = next(p for p in d["points"] if p["id"] == "mari.L33.3")["examples"][0]
    assert ex["jp"] == "「たちいりきんし」は はいっては いけないという いみです。"
    assert ex["jp"] == mari["mari.L33.3"]["example"]
    assert publish.check_draft(d, mari) == []
    ex["jp_ruby"] = "「たちいりきんし」は 入{はい}っては いけないという 意味{いみ}です。"
    assert publish.check_draft(d, mari) == []
    ex["jp_ruby"] = "「立入禁止」は はいっては いけないという いみです。"  # kanji left unread
    errs = publish.check_draft(d, mari)
    assert any("jp_ruby" in e and "no reading" in e for e in errs), errs
    kanji = copy.deepcopy(mari)
    kanji["mari.L33.3"]["example"] = "「立入禁止」は はいっては いけないという いみです。"
    ex["jp"] = kanji["mari.L33.3"]["example"]
    ex["jp_ruby"] = "「立入禁止{たちいりきんし}」は はいっては いけないという いみです。"
    errs = publish.check_draft(d, kanji)
    assert any("mari.L33.3: example not kana" in e for e in errs), errs


@pytest.mark.parametrize("where, field, value", [
    ("example", "jp_ruby", "頭{あたま}が 痛いんです。"),
    ("example", "jp_ruby", "頭が{あたまが} いたいんです。"),
    ("fill", "prompt_ruby", "今日{きょう}は 仕事{しごと}が 休{やす}み。"),
    ("fill", "answer_ruby", "何{なに}んです"),
    ("choose", "options_ruby", ["静{しず}かだ", "静{しず}か"]),
    ("choose", "options_ruby", ["静{しず}かだ", "静{しず}か", "静{しず}かだ"]),
    ("fill", "accepted_ruby", ["なんです"]),
    ("choose", "options_ruby", "しずかな"),
])
def test_bad_twins_fail_the_draft(mari, monkeypatch, where, field, value):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", False)  # a present twin is always checked
    d = add_twins(_draft())
    p = d["points"][0]
    if where == "example":
        p["examples"][0][field] = value
    elif where == "fill":
        p["practice"][0][field] = value
    else:
        p["practice"][2][field] = value
    errs = publish.check_draft(d, mari)
    assert any(field in e for e in errs), errs


@pytest.mark.parametrize("where, field, value, why", [
    # A null element: without the element guard ruby_errors raises TypeError.
    ("choose", "options_ruby", [None, "静{しず}か", "静{しず}かな"], "list of strings"),
    # A string as long as the options list: iterated, its characters are strings.
    ("choose", "options_ruby", "しずか", "list of strings"),
    # A string as long as the empty accepted list: iterated, it yields nothing.
    ("fill", "accepted_ruby", "", "list of strings"),
    ("fill", "accepted_ruby", [None], "list of strings"),
    # A stray options_ruby on a fill item, which has no options.
    ("fill", "options_ruby", ["何{なに}んです"], "list of strings"),
    ("fill", "prompt_ruby", ["何{なに}んです"], "must be a string"),
])
def test_malformed_twin_shapes_name_the_shape(mari, monkeypatch, where, field, value, why):
    # Each malformed shape is reported with its shape message, so publish.run() skips
    # the draft with a printed reason instead of crashing (module docstring).
    monkeypatch.setattr(publish, "REQUIRE_RUBY", False)
    d = add_twins(_draft())
    p = d["points"][0]
    assert p["practice"][0]["accepted"] == [] and len(p["practice"][2]["options"]) == 3
    (p["practice"][0] if where == "fill" else p["practice"][2])[field] = value
    errs = publish.check_draft(d, mari)
    assert any(field in e and why in e for e in errs), errs


def test_why_wrong_stays_keyed_by_the_hiragana_option(mari, monkeypatch):
    monkeypatch.setattr(publish, "REQUIRE_RUBY", True)
    d = _draft()
    # A choose item whose twin writes an option in kanji, so its twin and hiragana differ.
    q = next(q for p in d["points"] for q in p["practice"]
             if q.get("kind") == "choose" and q["options_ruby"] != q["options"])
    assert publish.check_draft(d, mari) == []
    ruby_option = next(r for r, o in zip(q["options_ruby"], q["options"])
                       if r != o and o != q["answer"])
    plain_option = next(o for o in q["options"] if o != q["answer"])
    q["why_wrong"] = {ruby_option: "x", plain_option: "y"}
    errs = publish.check_draft(d, mari)
    assert any("why_wrong" in e for e in errs), errs


# ───────────── publishing carries the twins ─────────────

def test_publish_carries_twins_into_the_app_file(tmp_path, monkeypatch):
    drafts = tmp_path / "drafts"
    shutil.copytree(DRAFTS, drafts)
    i, j, twin = _kanji_example(_draft())
    d = add_twins(_draft())
    d["points"][i]["examples"][j]["jp_ruby"] = twin
    (drafts / _draft_files()[0].name).write_text(json.dumps(d, ensure_ascii=False),
                                                 encoding="utf-8")
    monkeypatch.setattr(publish, "DRAFTS", drafts)
    out = tmp_path / "jp_grammar.json"
    doc, skipped = publish.run(out)
    assert skipped == []
    app = json.loads(out.read_text(encoding="utf-8"))
    pid = d["points"][i]["id"]
    p = next(p for g in app["grammar"] for p in g["points"] if p["id"] == pid)
    assert p["examples"][j]["jp_ruby"] == twin
    q = next(q for q in p["practice"] if q.get("kind") == "choose")
    assert q["options_ruby"] == q["options"] and q["answer_ruby"] == q["answer"]
    assert q["prompt_ruby"] == q["prompt"] and q["accepted_ruby"] == q["accepted"]
