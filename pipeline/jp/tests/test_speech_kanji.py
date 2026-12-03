"""Speech-only kanji forms (plan 2026-11-30, Task 9, issue #88).

A recognizer wrote 頭が痛いんです for あたまが いたいんです, and the `_ruby` twin keeps to the
N5/N4 kanji list, so the speech judge had no form to match it. publish.py drafts a
speech-only form for each spoken sentence with any kanji, from the vocabulary's own
spellings, and checks that its reading is the hiragana sentence. Every case runs on a
small made-up vocabulary, never on the course files.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
os.environ["JP_OUT_DIR"] = str(JP / "fixtures")
sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import publish  # noqa: E402
from publish import (  # noqa: E402
    add_speech,
    check_draft,
    check_speech,
    draft_speech,
    speech_dictionary,
    spelling_ruby,
)
from ruby import kana_of, plain_of  # noqa: E402

# A made-up vocabulary, in the words file's shape.
WORDS = [
    {"id": "w1", "kana": "あたま", "gloss": "head", "kanji": ["頭"]},
    {"id": "w2", "kana": "いたい", "gloss": "painful", "kanji": ["痛い"]},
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
DICT = speech_dictionary(WORDS)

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
    # lib/quiet_room/lesson_catalog.dart reads these two keys.
    assert publish.EXAMPLE_SPEECH == "jp_speech"
    assert publish.PRACTICE_SPEECH == "sentence_speech"
    dart = (JP.parents[1] / "lib" / "quiet_room" / "lesson_catalog.dart").read_text(
        encoding="utf-8")
    assert "'jp_speech'" in dart and "'sentence_speech'" in dart
