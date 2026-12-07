"""Speech-only kanji forms (plan 2026-11-30, Task 9, issue #88).

A recognizer wrote 頭が痛いんです for あたまが いたいんです, and the `_ruby` twin keeps to the
N5/N4 kanji list, so the speech judge had no form to match it. publish.py drafts a
speech-only form for each spoken sentence with any kanji, from the vocabulary's own
spellings, and checks that its reading is the hiragana sentence. The drafter's cases run
on a small made-up vocabulary. It holds いたい as the course's word file does: a
headache card that reads いたいです, with no spelling, so 痛 comes from the spelling table.

The last section reads Mark's published course files, jp_grammar.json and jp_lessons.json
in the course folder (common.COURSE_DIR). A drafter that passes on made-up words and
writes no 痛 into the course fails there. The course sits outside the repo (plan
2026-11-30, Task 28), so that section runs only when JP_COURSE_INPUT_DIR names his input
folder and JP_COURSE_DIR his course folder, and skips otherwise (backstop 6).
"""

from __future__ import annotations

import copy
import json
import sys
from pathlib import Path

import pytest

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import publish  # noqa: E402
from publish import (  # noqa: E402
    add_speech,
    add_word_speech,
    check_draft,
    check_speech,
    draft_speech,
    lesson_words,
    publish_word_speech,
    speech_dictionary,
    speech_spellings,
    spelling_ruby,
    word_sentences,
    word_speech,
)
from common import COURSE_DIR  # noqa: E402
from ruby import kana_of, plain_of  # noqa: E402

ASSETS = COURSE_DIR

# A made-up vocabulary, in the words file's shape.
HEADACHE = {"id": "w2", "kana": "いたいです", "context": "あたまが", "gloss": "headache"}
WORDS = [
    {"id": "w1", "kana": "あたま", "gloss": "head", "kanji": ["頭"]},
    HEADACHE,
    {"id": "w3", "kana": "ひきだし", "gloss": "drawer", "kanji": ["引き出し"]},
    {"id": "w4", "kana": "かさ", "gloss": "umbrella", "kanji": ["傘"]},
    {"id": "w5", "kana": "はし", "gloss": "bridge", "kanji": ["橋"]},
    {"id": "w6", "kana": "はし", "gloss": "chopsticks", "kanji": ["箸"]},
    {"id": "w7", "kana": "て", "gloss": "hand", "kanji": ["手"]},
    {"id": "w8", "kana": "テレビ", "gloss": "television"},
    {"id": "w9", "kana": "わたし", "gloss": "I", "kanji": ["私"]},
    # Every dictionary spelling of the kana, as the words file lists them: no telling which.
    {"id": "w10", "kana": "こうえん", "gloss": "park", "kanji": ["後援", "公園", "講演"]},
]
# The spelling table, in the shape of speech_spellings.json's `spellings`.
SPELLINGS = {"いたい": "痛い"}
DICT = speech_dictionary(WORDS, SPELLINGS)

SENTENCE = "あたまが いたいんです。"


def _allowed_kanji() -> set[str]:
    """The twin's kanji list, read as test_kanji_list.py reads it."""
    k = json.loads((JP / "kanji_n5_n4.json").read_text(encoding="utf-8"))
    return set(k["N5"]) | set(k["N4"]) | set(k.get("operator_additions", {}))


# ───────────── a word's spelling with its readings ─────────────

def test_spelling_ruby_lines_up_kanji_and_okurigana():
    assert spelling_ruby("頭", "あたま") == "頭{あたま}"
    assert spelling_ruby("痛い", "いたい") == "痛{いた}い"
    assert spelling_ruby("引き出し", "ひきだし") == "引{ひ}き出{だ}し"


def test_spelling_ruby_refuses_a_spelling_that_does_not_line_up():
    assert spelling_ruby("痛い", "あたま") is None
    assert spelling_ruby("テレビ", "テレビ") is None


def test_the_dictionary_leaves_out_homophones_and_one_kana_words():
    kana = [e[0] for e in DICT]
    assert "はし" not in kana, "橋 or 箸: the sentence cannot say which"
    assert "て" not in kana, "one kana opens too many phrases"
    assert "テレビ" not in kana, "no kanji spelling"
    assert "こうえん" not in kana, "several spellings, and nothing says which is the word"
    assert "ひきだし" in kana
    assert kana == sorted(kana, key=lambda k: -len(k)), "longest first"


# ───────────── the #88 sentence ─────────────

def test_the_88_sentence_gets_its_speech_form():
    form = draft_speech(SENTENCE, SENTENCE, DICT)
    assert form == "頭{あたま}が 痛{いた}いんです。"
    assert kana_of(form) == SENTENCE
    assert plain_of(form) == "頭が 痛いんです。"


def test_the_form_is_not_limited_to_the_n5_n4_list():
    allowed = _allowed_kanji()
    assert allowed, "the public list loads"
    form = draft_speech(SENTENCE, SENTENCE, DICT)
    outside = [k for k in plain_of(form) if "一" <= k <= "鿿" and k not in allowed]
    assert outside, "頭 and 痛 sit outside the twin's list, and the speech form keeps them"


def test_the_twin_keeps_its_own_kanji():
    kana = "わたしは あたまが いたいです。"
    twin = "私{わたし}は あたまが いたいです。"
    assert draft_speech(kana, twin, DICT) == "私{わたし}は 頭{あたま}が 痛{いた}いです。"


def test_an_adjective_stem_matches_only_before_an_ending():
    kana = "あたまが いたくないです。"
    assert draft_speech(kana, kana, DICT) == "頭{あたま}が 痛{いた}くないです。"
    # いた before だ is no adjective: いただきます stays hiragana.
    assert draft_speech("いただきます。", "いただきます。", DICT) is None


def test_a_word_matches_only_where_a_phrase_opens():
    assert draft_speech("かさが あります。", "かさが あります。", DICT) == \
        "傘{かさ}が あります。"
    assert draft_speech("たかさが あります。", "たかさが あります。", DICT) is None


def test_a_sentence_with_no_kanji_has_no_form():
    assert draft_speech("テレビを みます。", "テレビを みます。", DICT) is None


def test_a_twin_with_kanji_is_its_own_form_when_nothing_is_added():
    kana = "わたしは テレビを みます。"
    twin = "私{わたし}は テレビを みます。"
    assert draft_speech(kana, twin, DICT) == twin


def test_a_katakana_word_gets_no_kanji():
    dictionary = speech_dictionary(
        [{"id": "k", "kana": "コーヒー", "gloss": "coffee", "kanji": ["珈琲"]}])
    assert dictionary == [], "no recognizer writes 珈琲 for コーヒー"


def test_a_form_whose_reading_is_not_the_sentence_is_refused():
    # A twin that does not read as the sentence cannot give a speech form.
    assert draft_speech("あたまが いたいんです。", "あしが いたいんです。", DICT) is None


# ───────────── the publish checks ─────────────

def test_check_speech_takes_any_kanji_with_its_reading():
    e = {"jp": SENTENCE, "jp_speech": "頭{あたま}が 痛{いた}いんです。"}
    assert check_speech("p", e, "jp_speech", SENTENCE) == []


def test_check_speech_refuses_a_wrong_reading_or_a_bare_kanji():
    wrong = {"jp_speech": "頭{あし}が 痛{いた}いんです。"}
    assert check_speech("p", wrong, "jp_speech", SENTENCE)
    bare = {"jp_speech": "頭が 痛いんです。"}
    assert check_speech("p", bare, "jp_speech", SENTENCE)
    assert check_speech("p", {"jp_speech": 3}, "jp_speech", SENTENCE)
    assert check_speech("p", {}, "jp_speech", SENTENCE) == []


def _draft(**speech: str) -> tuple[dict, dict]:
    """A made-up one-point draft that passes check_draft, and Mari's map for it."""
    example = {"jp": SENTENCE, "jp_ruby": SENTENCE, "en": "My head hurts."}
    second = {"jp": "てが いたいんです。", "jp_ruby": "手{て}が いたいんです。",
              "en": "My hand hurts."}
    practice = [
        {"kind": "fill", "prompt": "あたまが ＿＿んです。", "prompt_ruby": "あたまが ＿＿んです。",
         "answer": "いたい", "answer_ruby": "いたい", "accepted": [], "accepted_ruby": []},
        {"kind": "fill", "prompt": "＿＿が いたいんです。", "prompt_ruby": "＿＿が いたいんです。",
         "answer": "あたま", "answer_ruby": "あたま", "accepted": [], "accepted_ruby": []},
    ]
    if "example" in speech:
        example["jp_speech"] = speech["example"]
    if "practice" in speech:
        practice[0]["sentence_speech"] = speech["practice"]
    d = {"lesson": 99, "points": [{"id": "x.1", "examples": [example, second],
                                   "practice": practice}]}
    return d, {"x.1": {"example": SENTENCE}}


def test_check_draft_passes_a_clean_draft_and_a_good_speech_form():
    assert check_draft(*_draft()) == []
    assert check_draft(*_draft(example="頭{あたま}が 痛{いた}いんです。",
                               practice="頭{あたま}が 痛{いた}いんです。")) == []


def test_check_draft_fails_a_speech_form_that_reads_wrong():
    errs = check_draft(*_draft(example="頭{あたま}が 痛{いた}かったです。"))
    assert len(errs) == 1 and "jp_speech" in errs[0]
    errs = check_draft(*_draft(practice="頭{あたま}が 痛{いた}い。"))
    assert len(errs) == 1 and "sentence_speech" in errs[0]


def test_add_speech_drafts_every_spoken_sentence():
    d, _ = _draft()
    assert add_speech(d, DICT) == 4
    p = d["points"][0]
    assert p["examples"][0]["jp_speech"] == "頭{あたま}が 痛{いた}いんです。"
    # The twin's 手 stays, and いたい after it gets its kanji.
    assert p["examples"][1]["jp_speech"] == "手{て}が 痛{いた}いんです。"
    # A practice item's form covers its prompt with the answer filled in.
    for q in p["practice"]:
        assert q["sentence_speech"] == "頭{あたま}が 痛{いた}いんです。"
    assert check_draft(d, {"x.1": {"example": SENTENCE}}) == []


def test_add_speech_keeps_a_form_the_draft_carries():
    own = "頭{あたま}が 痛{いた}いんです。"
    d, _ = _draft(example=own)
    add_speech(d, [])
    assert d["points"][0]["examples"][0]["jp_speech"] == own
    assert "sentence_speech" not in d["points"][0]["practice"][0], \
        "an empty dictionary drafts nothing"


def test_publish_names_the_field_the_app_reads():
    # lib/quiet_room/lesson_catalog.dart reads these keys.
    assert publish.EXAMPLE_SPEECH == "jp_speech"
    assert publish.PRACTICE_SPEECH == "sentence_speech"
    assert publish.WORD_SPEECH == "speech"
    dart = (JP.parents[1] / "lib" / "quiet_room" / "lesson_catalog.dart").read_text(
        encoding="utf-8")
    assert "'jp_speech'" in dart and "'sentence_speech'" in dart
    assert "speechKey = 'speech';" in dart


# ───────────── the spelling table ─────────────

def test_a_table_word_is_an_entry_the_vocabulary_does_not_give():
    assert "いたい" not in [e[0] for e in speech_dictionary(WORDS)], \
        "the vocabulary alone has no いたい, as the course's word file has none"
    assert ("いたい", "痛{いた}い", ()) in DICT
    # The adjective's stem comes with it.
    assert ("いた", "痛{いた}", publish.ADJ_ENDINGS) in DICT


def test_without_the_table_the_88_sentence_gets_no_itai_kanji():
    form = draft_speech(SENTENCE, SENTENCE, speech_dictionary(WORDS))
    assert form == "頭{あたま}が いたいんです。"


def test_a_table_spelling_wins_over_the_vocabulary():
    # こうえん has several spellings in WORDS, so the vocabulary gives no entry.
    d = speech_dictionary(WORDS, {"こうえん": "公園"})
    assert ("こうえん", "公園{こうえん}", ()) in d
    # A kana the vocabulary spells one way takes the table's spelling instead.
    d = speech_dictionary(WORDS, {"かさ": "笠"})
    assert [e[1] for e in d if e[0] == "かさ"] == ["笠{かさ}"]


@pytest.mark.parametrize("kana, spelling", [
    ("いたい", "痛く"),      # its okurigana is not the word's
    ("いたい", "いたい"),    # no kanji
    ("いたい", 3),           # not a string
    ("め", "目"),            # one hiragana opens too many phrases
    ("コーヒー", "珈琲"),     # not a hiragana word
])
def test_a_bad_table_row_fails_the_publish(kana, spelling):
    with pytest.raises(SystemExit, match="speech_spellings.json"):
        speech_dictionary(WORDS, {kana: spelling})


def test_the_committed_table_loads_and_every_row_is_an_entry():
    table = speech_spellings()
    assert table, "the table has rows"
    entries = {e[0]: e[1] for e in speech_dictionary([], table) if not e[2]}
    assert set(entries) == set(table)
    for kana, spelling in table.items():
        assert plain_of(entries[kana]) == spelling
        assert kana_of(entries[kana]) == kana


# ───────────── a vocabulary card's forms ─────────────

def test_a_card_is_said_after_its_context_phrase_and_alone():
    assert word_sentences(HEADACHE) == ["あたまが いたいです", "いたいです"]
    assert word_sentences({"kana": "あたま"}) == ["あたま"]


@pytest.mark.parametrize("context", [
    "お",        # a prefix: おさけ
    "な",        # a な-adjective's ending
    "に",        # a bare particle
    "〜を",      # the sheet's mark for some noun
    "〜が",
    "ございます",  # the rest of a set phrase
    "",
])
def test_a_context_that_is_no_phrase_is_not_said(context):
    assert word_sentences({"kana": "ことば", "context": context}) == ["ことば"]


@pytest.mark.parametrize("particle", ["を", "が", "に", "へ"])
def test_a_context_phrase_ends_in_a_particle(particle):
    context = f"あたま{particle}"
    assert word_sentences({"kana": "ことば", "context": context}) == \
        [f"{context} ことば", "ことば"]


def test_the_headache_card_gets_both_forms_with_the_itai_kanji():
    assert word_speech(HEADACHE, DICT) == ["頭{あたま}が 痛{いた}いです", "痛{いた}いです"]


def test_a_card_with_no_kanji_to_write_has_no_form():
    assert word_speech({"kana": "テレビ"}, DICT) == []
    assert word_speech({"kana": "みます", "context": "テレビを"}, DICT) == []


def test_a_form_the_word_already_lists_as_a_spelling_is_left_out():
    drawer = {"kana": "ひきだし", "kanji": ["引き出し"]}
    assert draft_speech("ひきだし", "ひきだし", DICT) == "引{ひ}き出{だ}し"
    assert word_speech(drawer, DICT) == []
    # Its context sentence is no spelling of the word, so that form stays.
    assert word_speech({**drawer, "context": "あたまを"}, DICT) == \
        ["頭{あたま}を 引{ひ}き出{だ}し"]


def test_add_word_speech_sets_the_field_and_drops_a_stale_one():
    words = [dict(HEADACHE), {"kana": "テレビ", "speech": ["a stale form"]}]
    assert add_word_speech(words, DICT) == 1
    assert words[0]["speech"] == ["頭{あたま}が 痛{いた}いです", "痛{いた}いです"]
    assert "speech" not in words[1]
    again = copy.deepcopy(words)
    add_word_speech(again, DICT)
    assert again == words, "a second run changes nothing"


def test_publish_word_speech_writes_the_word_file_in_place(tmp_path):
    words = tmp_path / "jp_lessons.json"
    words.write_text(json.dumps({"lessons": [{"lesson": 1, "items": [
        {"id": "a", "kana": "あたま", "kanji": ["頭"]}, dict(HEADACHE)]}]},
        ensure_ascii=False), encoding="utf-8")
    table = tmp_path / "speech_spellings.json"
    table.write_text(json.dumps({"spellings": SPELLINGS}, ensure_ascii=False),
                     encoding="utf-8")
    assert publish_word_speech(words, table) == 1
    items = json.loads(words.read_text(encoding="utf-8"))["lessons"][0]["items"]
    assert "speech" not in items[0]
    assert items[1]["speech"] == ["頭{あたま}が 痛{いた}いです", "痛{いた}いです"]


# ───────────── the published course files ─────────────

def _published(name: str) -> dict:
    return json.loads((ASSETS / name).read_text(encoding="utf-8"))


def _published_points() -> list[dict]:
    return [p for g in _published("jp_grammar.json")["grammar"] for p in g["points"]]


@pytest.mark.real_course
def test_the_published_88_sentence_carries_the_itai_kanji():
    examples = [e for p in _published_points() for e in p.get("examples", [])
                if e.get("jp") == SENTENCE]
    assert examples, "the course holds the #88 sentence"
    for e in examples:
        assert "痛{いた}" in e["jp_speech"]
        assert e["jp_speech"] == "頭{あたま}が 痛{いた}いんです。"
        assert plain_of(e["jp_speech"]) == "頭が 痛いんです。"
        assert kana_of(e["jp_speech"]) == SENTENCE


@pytest.mark.real_course
def test_no_published_sentence_that_says_itai_lacks_its_kanji():
    """Every published sentence where いたい opens a phrase after が writes it 痛: the
    headache sentences of the examples and of the practice items alike."""
    seen = 0
    for p in _published_points():
        rows = [(e.get("jp", ""), e.get("jp_speech")) for e in p.get("examples", [])]
        rows += [(publish.practice_sentence(q)[0], q.get("sentence_speech"))
                 for q in p.get("practice", [])]
        for kana, form in rows:
            if "が いたい" in kana:
                seen += 1
                assert form is not None and "が 痛{いた}い" in form, kana
    assert seen > 1, "the #88 example and at least one practice sentence"


@pytest.mark.real_course
def test_the_published_headache_cards_carry_their_forms():
    words = {w["id"]: w for w in lesson_words(_published("jp_lessons.json"))}
    head, stomach = words["L17_29"], words["L17_28"]
    assert (head["kana"], head["context"]) == ("いたいです", "あたまが")
    assert head["speech"] == ["頭{あたま}が 痛{いた}いです", "痛{いた}いです"]
    assert (stomach["kana"], stomach["context"]) == ("いたいです", "おなかが")
    assert stomach["speech"] == ["お腹{なか}が 痛{いた}いです", "痛{いた}いです"]


@pytest.mark.real_course
def test_every_published_word_form_reads_as_the_card_and_adds_a_kanji():
    carried = [w for w in lesson_words(_published("jp_lessons.json")) if "speech" in w]
    assert carried
    for w in carried:
        said = {w["kana"]}
        if "context" in w:
            said.add(f"{w['context']} {w['kana']}")
        assert w["speech"] and len(set(w["speech"])) == len(w["speech"]), w["id"]
        for form in w["speech"]:
            assert kana_of(form) in said, f"{w['id']}: {form}"
            assert publish.HAS_KANJI.search(plain_of(form)), f"{w['id']}: {form}"
            assert plain_of(form) not in w.get("kanji", []), f"{w['id']}: {form}"


@pytest.mark.real_course
def test_the_published_word_file_is_what_publish_writes(tmp_path):
    committed = (ASSETS / "jp_lessons.json").read_text(encoding="utf-8").replace("\r\n", "\n")
    copy_ = tmp_path / "jp_lessons.json"
    copy_.write_text(committed, encoding="utf-8", newline="\n")
    publish_word_speech(copy_)
    assert copy_.read_text(encoding="utf-8").replace("\r\n", "\n") == committed
