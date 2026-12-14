"""Publishing: approved bundles + reviewed corrections -> the course folder's jp_grammar.json,
then an upload to the learner's account.
Run after s01..s05 and refresh_fixtures.py: python publish.py --upload <uid>

The course folder is COURSE_DIR (common.py, JP_COURSE_DIR), outside the repo: the app
loads an account's own course from the signed-in account, and course material never
enters the repo (plan 2026-11-30-learning-mastery-build, Task 19, D4). With --upload, course_upload.py
sends the folder to Storage under users/<uid>/course/ and writes the manifest last
(docs/runbooks/course-material-upload.md). Without it, the folder is only rewritten.

Every input is read from the course input folder, INPUT_DIR (common.py,
JP_COURSE_INPUT_DIR), outside the repo too (Task 28): the reviewed bundles under
bundles/, the drafts under drafts/, corrections.json, the three particle files and, when it
exists, class_notes.json.

Only sources listed in corrections.json "approved_sources" are published. Each
correction is applied by item id and field, and the publish FAILS if a correction's
"from" no longer matches: a correction written against an older extraction must not
silently land on the wrong cell.

Grammar mini-lessons come from drafts/L<n>.json. Those are LM drafts (OPM Drafting and
Grammar Item Generating), so they ship with status "draft" until a person reviews them,
and the app says so. A draft that fails validation is left out, with the reason printed.

Each Japanese draft field carries a `_ruby` twin, its kanji version written
`漢字{かんじ}` (see ruby.py). A present twin is always checked, and passes through to the
app file. A missing twin fails validation while REQUIRE_RUBY is true, as it ships.

Every hiragana field is kana: no example is exempt. Mari's one kanji example (the sign
in mari.L33.3) is rewritten in hiragana by a reviewed correction (plan A7).

For the mastery queue, each particle gets one cloze probe (its `expression` blanked in
its example, or a hand-written one from particle_clozes.json where the example does not
hold the expression verbatim), and each grammar point carries `prereqs`: the conjugation
ideas (`conj.<form>`) its pattern uses, from the checklist's `requires_forms`.

Each particle also carries `sentences`: that cloze first, then two AI-drafted sentences
from particle_sentences.json, each with its English and a `reviewed` flag. The drafted
ones carry that file's flag, false until Mark reviews them (PIN-4).

Each spoken sentence also gets a speech-only kanji form (plan 2026-11-30, Task 9, #88):
an example's `jp_speech`, and a practice item's `sentence_speech` for its prompt with the
answer filled in. The `_ruby` twin keeps to kanji_n5_n4.json, so a recognizer that writes
頭が痛いんです never matched あたまが いたいんです. The speech form takes any kanji: it starts
from the twin and writes each vocabulary word that opens a phrase in its kanji spelling,
where the word has exactly one (`speech_dictionary`, `draft_speech`). Its reading must
give the hiragana sentence exactly, as a twin's does (`check_speech`), and a draft may
carry its own, which is checked the same way. No screen prints it: only the speech judge
reads it.

The word file gives いたい no spelling: its headache card reads いたいです with the context
あたまが. speech_spellings.json holds the spelling of each such word (痛い), and
`speech_dictionary` reads it beside the word file, so the #88 sentence gets its 痛.

Class notes (design update plan 2026-12-06, Task 16) are one optional input,
class_notes.json at the top of the input folder: grammar points and words from Mark's
classes, and a `reviewed` flag. A class point (`class.L<n>.<k>`) carries its own pattern,
goal, uses, example and drafted lesson, passes `check_draft` like a draft of Mari's points,
and publishes in its lesson's `points` after Mari's (D10), with the file's flag as
`reviewed`. A malformed class point fails the publish, since nothing else would show it. A
class word joins its lesson's word list as `class_L<n>_<k>` with no image (D11):
`publish_class_words` writes it into jp_lessons.json, before the speech forms. With no
file, the course publishes as it did before the file existed.

A vocabulary card is spoken on the practice screen, so each word of jp_lessons.json gets
its forms too, in a `speech` list (`word_speech`): the word after its context phrase
(頭{あたま}が 痛{いた}いです), then the word alone. `publish_word_speech` writes them into
jp_lessons.json when this file runs, before the grammar file is built.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from common import BUNDLE_DIR, COURSE_DIR, INPUT_DIR, is_kana
from catalog import CLASS_KEY, build as build_catalog, check_class_lessons, load_class_notes
from conjugate import conjugate, group
from ruby import HAS_KANJI, KANJI, plain_of, ruby_errors
from vocab_clean import add_class_words

HERE = Path(__file__).parent
ASSET = COURSE_DIR / "jp_grammar.json"
LESSONS = COURSE_DIR / "jp_lessons.json"
# The inputs sit in the course input folder, outside the repo (common.INPUT_DIR).
DRAFTS = INPUT_DIR / "drafts"
CORRECTIONS = INPUT_DIR / "corrections.json"
CLOZES = INPUT_DIR / "particle_clozes.json"
PARTICLE_EN = INPUT_DIR / "particle_english.json"
PARTICLE_SENTENCES = INPUT_DIR / "particle_sentences.json"
# The drafted sentences per particle, beside its lesson example (plan D4).
EXTRA_SENTENCES = 2
BLANK = "＿＿"
# Every draft carries its twins, so a missing one fails the draft (PIN-9). The twins
# passed a judge pass whose findings are in review/judge_ruby.json.
REQUIRE_RUBY = True
FORMS = ["masu", "te", "ta", "nai", "potential", "volitional", "conditional",
         "imperative", "prohibitive", "passive", "causative", "causative_passive"]
# The checklist's `requires_forms` names, as conjugation-idea ids. The dictionary form is
# the verb as given, so it needs no drill. The plain (short) form is built from the ない
# and た forms, so a point that uses it comes after those two.
FORM_PREREQS = {**{f: [f"conj.{f}"] for f in FORMS}, "dictionary": [],
                "plain": ["conj.nai", "conj.ta"]}
JP_PUNCT = re.compile(r"[。、！？「」／・＿\s0-9０-９ー〜～（）()]")


def load(source: str) -> dict:
    return json.loads((BUNDLE_DIR / source / "lesson_bundle.json").read_text(encoding="utf-8"))


def apply_corrections(bundles: dict, review: dict) -> list[dict]:
    applied = []
    for c in review["corrections"]:
        items = bundles[c["source"]]["items"]
        it = next((i for i in items if i["id"] == c["item"]), None)
        if it is None:
            raise SystemExit(f"correction target missing: {c['item']}")
        cur = it.get(c["field"])
        if isinstance(c["from"], str) and isinstance(cur, str) and c["from"] in cur and c["from"] != cur:
            it[c["field"]] = cur.replace(c["from"], c["to"])
        elif cur == c["from"]:
            it[c["field"]] = c["to"]
        else:
            raise SystemExit(f"correction is stale: {c['item']}.{c['field']} is {cur!r}, "
                             f"expected {c['from']!r}")
        applied.append({k: c[k] for k in ("item", "field", "from", "to", "why")})
    return applied


def kana_ok(s: str) -> bool:
    s = JP_PUNCT.sub("", s)
    return not s or is_kana(s)


def check_twin(owner: str, obj: dict, field: str) -> list[str]:
    """Check the `<field>_ruby` twin of one Japanese field (a string or a list of strings).

    A list field gets a parallel twin list of strings. A twin whose field is absent is
    checked against the empty value, so a stray twin is never passed through unchecked.
    why_wrong is not twinned: it stays keyed by the hiragana option (PIN-9).
    """
    twin = f"{field}_ruby"
    kana = obj.get(field, [] if field in ("accepted", "options") else "")
    if twin not in obj:
        return [f"{owner}: missing {twin}"] if REQUIRE_RUBY else []
    ruby = obj[twin]
    if isinstance(kana, list):
        if (not isinstance(ruby, list) or len(ruby) != len(kana)
                or not all(isinstance(r, str) for r in ruby)):
            return [f"{owner}: {twin} must be a list of strings parallel to {field}"]
        pairs_ = list(zip(ruby, kana))
    else:
        if not isinstance(ruby, str):
            return [f"{owner}: {twin} must be a string"]
        pairs_ = [(ruby, kana)]
    return [f"{owner}: {twin} {e}" for r, k in pairs_ for e in ruby_errors(r, k)]


# ───────────── speech-only kanji forms (plan 2026-11-30, Task 9) ─────────────

# A speech form's fields: an example's sentence, and a practice item's whole sentence.
EXAMPLE_SPEECH = "jp_speech"
PRACTICE_SPEECH = "sentence_speech"
# A vocabulary word's forms, in jp_lessons.json: a list, the word after its context first.
WORD_SPEECH = "speech"
# The spelling of each word the word file gives no single spelling (see the file's note).
SPELLINGS = HERE / "speech_spellings.json"
# A word's context is a phrase said before the word when it ends in one of these particles
# and holds more than the particle: あたまが before いたいです, たばこを before すいます. Any
# other context (お, な, 〜を, ございます) is no such phrase.
CONTEXT_PARTICLES = ("を", "が", "に", "へ")
# The sheet's mark for "some noun": a context that holds it names no phrase to say.
PLACEHOLDER = "〜"
# What may follow an い-adjective's stem: 痛{いた}くない, 痛{いた}かった, 痛{いた}ければ, 痛{いた}そう.
ADJ_ENDINGS = ("く", "かっ", "けれ", "さ", "そう")
# A phrase starts at the sentence start or after one of these.
PHRASE_BREAK = set(" 　、。！？「」／・（）()")
SPEECH_UNIT = re.compile(rf"[{KANJI}]+\{{[^{{}}]+\}}|.", re.S)
KANJI_RUN = re.compile(rf"[{KANJI}]+")
# One letter a vocabulary word may be written with: hiragana, katakana or the long mark.
KANA_CHAR = re.compile(r"[ぁ-ゖァ-ヺー]")
HIRAGANA_WORD = re.compile(r"[ぁ-ゖ]+")


def practice_sentence(q: dict) -> tuple[str, str]:
    """A practice item's whole sentence, the prompt with its answer filled in: its hiragana
    and its kanji twin, as the speaking drill builds them."""
    def text(key: str, default: str) -> str:
        # A malformed field is check_twin's to report; here it reads as its hiragana.
        v = q.get(key, default)
        return v if isinstance(v, str) else default

    answer, prompt = text("answer", ""), text("prompt", "")
    ruby = text("prompt_ruby", prompt).replace(BLANK, text("answer_ruby", answer))
    return prompt.replace(BLANK, answer), ruby


def spelling_ruby(spelling: str, kana: str) -> str | None:
    """A word's kanji spelling written with its readings, `痛{いた}い` for 痛い read いたい,
    or None when the spelling's kana do not line up with the reading."""
    if not HAS_KANJI.search(spelling):
        return None
    parts = re.split(rf"([{KANJI}]+)", spelling)
    pattern = "".join("(.+?)" if KANJI_RUN.fullmatch(p) else re.escape(p)
                      for p in parts if p)
    m = re.fullmatch(pattern, kana)
    if m is None:
        return None
    readings = iter(m.groups())
    out = "".join(f"{p}{{{next(readings)}}}" if KANJI_RUN.fullmatch(p) else p
                  for p in parts if p)
    return out if not ruby_errors(out, kana) else None


def speech_spellings(path: Path = SPELLINGS) -> dict[str, str]:
    """The hiragana and spelling of each word in speech_spellings.json."""
    return json.loads(path.read_text(encoding="utf-8"))["spellings"]


def speech_dictionary(words: list[dict], spellings: dict[str, str] | None = None,
                      ) -> list[tuple[str, str, tuple[str, ...]]]:
    """(kana, kanji form with readings, endings) for every vocabulary word with one kanji
    spelling, longest kana first. A word's `kanji` list holds every dictionary spelling of
    its kana, homophones included (かさ: 笠, 傘, ...), and nothing says which one the word
    is, so a word with more than one is left out. So is a kana two words spell differently.
    An い-adjective adds its stem, which only matches before an ending in ADJ_ENDINGS. Words
    under two kana are left out: one kana opens too many phrases (て, は).

    [spellings] maps a hiragana word to its one spelling (`speech_spellings`). Such a word
    is an entry whatever the vocabulary says of its kana. A spelling that does not line up
    with its hiragana, or a word under two hiragana, fails the publish."""
    found: dict[str, set[str]] = {}
    for w in words:
        kana = w.get("kana", "")
        listed = {s for s in w.get("kanji") or [] if isinstance(s, str)}
        # A katakana word's kanji (珈琲 for コーヒー) is one no recognizer writes.
        if len(kana) < 2 or len(listed) != 1 or not HIRAGANA_WORD.fullmatch(kana):
            continue
        form = spelling_ruby(next(iter(listed)), kana)
        if form is not None:
            found.setdefault(kana, set()).add(form)
    for kana, spelling in (spellings or {}).items():
        form = spelling_ruby(spelling, kana) if isinstance(spelling, str) else None
        if len(kana) < 2 or not HIRAGANA_WORD.fullmatch(kana) or form is None:
            raise SystemExit(f"{SPELLINGS.name}: {spelling!r} is no kanji spelling of a "
                             f"hiragana word of two letters or more, {kana!r}")
        found[kana] = {form}
    entries: list[tuple[str, str, tuple[str, ...]]] = []
    for kana, forms in found.items():
        if len(forms) != 1:
            continue
        form = next(iter(forms))
        entries.append((kana, form, ()))
        if kana.endswith("い") and form.endswith("}い") and len(kana) >= 3:
            entries.append((kana[:-1], form[:-1], ADJ_ENDINGS))
    # A stem that is also a whole word (a kana with its own entry) is left to that word.
    whole = {e[0] for e in entries if not e[2]}
    entries = [e for e in entries if not e[2] or e[0] not in whole]
    return sorted(entries, key=lambda e: (-len(e[0]), e[0]))


def draft_speech(kana: str, ruby: str,
                 dictionary: list[tuple[str, str, tuple[str, ...]]]) -> str | None:
    """The speech-only kanji form of one sentence: its twin [ruby], with every vocabulary
    word from [dictionary] that opens a phrase written in kanji, any kanji. None when the
    form holds no kanji (a recognizer writes such a sentence in kana, which the judge
    compares already), or when its reading is not the hiragana [kana]."""
    units = SPEECH_UNIT.findall(ruby)
    out: list[str] = []
    i, at_break = 0, True
    while i < len(units):
        unit = units[i]
        if at_break and KANA_CHAR.fullmatch(unit):
            run = ""
            for u in units[i:]:
                if not KANA_CHAR.fullmatch(u):
                    break
                run += u
            hit = next((e for e in dictionary if run.startswith(e[0])
                        and (not e[2] or run[len(e[0]):].startswith(e[2]))), None)
            if hit is not None:
                out.append(hit[1])
                i += len(hit[0])
                at_break = False
                continue
        out.append(unit)
        at_break = unit in PHRASE_BREAK
        i += 1
    form = "".join(out)
    if not HAS_KANJI.search(form) or ruby_errors(form, kana):
        return None
    return form


def check_speech(owner: str, obj: dict, field: str, kana: str) -> list[str]:
    """Check a speech-only kanji form [field] of [obj] against the hiragana sentence [kana].
    Any kanji may appear, but each needs its reading and the reading must be the sentence."""
    if field not in obj:
        return []
    form = obj[field]
    if not isinstance(form, str):
        return [f"{owner}: {field} must be a string"]
    return [f"{owner}: {field} {e}" for e in ruby_errors(form, kana)]


def add_speech(lesson: dict, dictionary: list[tuple[str, str, tuple[str, ...]]]) -> int:
    """Drafts the speech-only kanji form of every spoken sentence of a checked [lesson]
    draft that carries none: each example and each practice item's whole sentence. A form
    the draft already carries stays, since check_draft has checked it. Returns how many it
    drafted."""
    drafted = 0
    for p in lesson.get("points", []):
        for e in p.get("examples", []):
            if EXAMPLE_SPEECH not in e:
                form = draft_speech(e.get("jp", ""), e.get("jp_ruby", e.get("jp", "")),
                                    dictionary)
                if form is not None:
                    e[EXAMPLE_SPEECH] = form
                    drafted += 1
        for q in p.get("practice", []):
            if PRACTICE_SPEECH not in q:
                form = draft_speech(*practice_sentence(q), dictionary)
                if form is not None:
                    q[PRACTICE_SPEECH] = form
                    drafted += 1
    return drafted


def word_sentences(word: dict) -> list[str]:
    """The hiragana a learner may say for one vocabulary card: the word after its context
    phrase (あたまが いたいです), where the context is one (CONTEXT_PARTICLES), then the
    word alone."""
    kana, context = word.get("kana", ""), word.get("context") or ""
    phrase = (PLACEHOLDER not in context and context.endswith(CONTEXT_PARTICLES)
              and len(context) > 1)
    return [f"{context} {kana}", kana] if phrase else [kana]


def word_speech(word: dict, dictionary: list[tuple[str, str, tuple[str, ...]]]) -> list[str]:
    """The speech-only kanji forms of one vocabulary card, one per sentence of
    `word_sentences` that `draft_speech` can write with a kanji. A form that is one of the
    word's own `kanji` spellings is left out: the practice screen passes those already."""
    own = {s for s in word.get("kanji") or [] if isinstance(s, str)}
    forms: list[str] = []
    for sentence in word_sentences(word):
        form = draft_speech(sentence, sentence, dictionary)
        if form is not None and plain_of(form) not in own:
            forms.append(form)
    return forms


def add_word_speech(words: list[dict],
                    dictionary: list[tuple[str, str, tuple[str, ...]]]) -> int:
    """Sets WORD_SPEECH on every word of [words] that has a form, and drops the field from
    a word that has none, so a second run changes nothing. Returns how many words carry
    the field."""
    carried = 0
    for w in words:
        forms = word_speech(w, dictionary)
        if forms:
            w[WORD_SPEECH] = forms
            carried += 1
        else:
            w.pop(WORD_SPEECH, None)
    return carried


def lesson_words(vocab: dict) -> list[dict]:
    """Every word of the decoded word file, in file order."""
    return [w for l in vocab["lessons"] for w in l["items"]]


def publish_word_speech(path: Path = LESSONS, spellings: Path = SPELLINGS) -> int:
    """Writes each vocabulary card's speech-only kanji forms into the word file at [path],
    in place. Returns how many words carry forms."""
    vocab = json.loads(path.read_text(encoding="utf-8"))
    words = lesson_words(vocab)
    carried = add_word_speech(words, speech_dictionary(words, speech_spellings(spellings)))
    path.write_text(json.dumps(vocab, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"wrote {path.name}: speech forms on {carried} of {len(words)} words")
    return carried


def publish_class_words(path: Path = LESSONS) -> int:
    """Writes the class words of class_notes.json into the word file at [path], in place
    (vocab_clean.add_class_words). The file is rewritten only when that changes it, so with
    no class notes and no class words in it, it stays byte for byte. Returns how many
    class words it holds."""
    words = load_class_notes()["words"]
    vocab = json.loads(path.read_text(encoding="utf-8"))
    merged = add_class_words(vocab, words)
    if merged != vocab:
        path.write_text(json.dumps(merged, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{'wrote' if merged != vocab else 'kept'} {path.name}: {len(words)} class words")
    return len(words)


# The fields of a class point the published point leaves out or sets itself.
CLASS_POINT_INPUT = ("id", "lesson", "pattern", "goal", "uses", "example", "requires_forms",
                     "reviewed")


def check_draft(d: dict, mari: dict, whose: str = "Mari's") -> list[str]:
    """Why the drafted points of [d] fail the draft rules (empty: they pass). [mari] maps
    each point a draft may hold to its checklist row, whose `example` must open the
    draft's two examples. The class points (Task 16) pass the same rules, checked against
    themselves, with [whose] naming them in the messages."""
    errs = []
    for p in d.get("points", []):
        pid = p.get("id")
        if pid not in mari:
            errs.append(f"{pid}: not one of {whose} points")
            continue
        ex = p.get("examples", [])
        if len(ex) != 2 or ex[0].get("jp") != mari[pid]["example"]:
            errs.append(f"{pid}: first example must be {whose}, verbatim")
        pr = p.get("practice", [])
        if len(pr) < 2:
            errs.append(f"{pid}: needs at least 2 practice items")
        prompts = [q.get("prompt") for q in pr]
        if len(set(prompts)) != len(prompts):
            errs.append(f"{pid}: two practice items share a prompt")
        for e in ex:
            if not kana_ok(e.get("jp", "")):
                errs.append(f"{pid}: example not kana: {e.get('jp')!r}")
            errs += check_twin(pid, e, "jp")
            errs += check_speech(pid, e, EXAMPLE_SPEECH, e.get("jp", ""))
        for q in pr:
            for field in ("prompt", "answer", "accepted",
                          *(("options",) if "options" in q or "options_ruby" in q else ())):
                errs += check_twin(pid, q, field)
            errs += check_speech(pid, q, PRACTICE_SPEECH, practice_sentence(q)[0])
            ans, prompt = q.get("answer", ""), q.get("prompt", "")
            if "＿＿" not in prompt:
                errs.append(f"{pid}: prompt has no blank")
            if not ans or ans in prompt.replace("＿＿", "|"):
                errs.append(f"{pid}: answer missing or leaked into the prompt")
            for s in [prompt, ans, *q.get("accepted", []), *q.get("options", [])]:
                if not kana_ok(s):
                    errs.append(f"{pid}: practice not kana: {s!r}")
            if q.get("kind") == "choose":
                opts = q.get("options", [])
                if len(opts) != 3 or opts.count(ans) != 1 or len(set(opts)) != 3:
                    errs.append(f"{pid}: choose needs 3 distinct options, answer once")
                wrong = set(q.get("why_wrong", {}))
                if wrong and (ans in wrong or not wrong <= set(opts)):
                    errs.append(f"{pid}: why_wrong must explain only the wrong options")
            if re.search(r"\d(にち|ほん|ひき|はい|ふん|ぷん|さつ|かい|こ|にん|か)", prompt + ans):
                errs.append(f"{pid}: digit before a kana counter hides the reading")
    return errs


def particle_clozes(s04: dict) -> list[dict]:
    """One cloze per particle (A9). Where the example holds the expression verbatim, the
    cloze blanks its first occurrence. Otherwise particle_clozes.json holds a hand-written
    one, which must give back the example when its answer (or an accepted spelling) fills
    the blank. A particle with neither, a stale hand-written cloze, or a cloze whose
    answer leaks into its prompt fails the publish."""
    hand = json.loads(CLOZES.read_text(encoding="utf-8"))["clozes"]
    ids = {pa["id"] for pa in s04["particles"]}
    unknown = set(hand) - ids
    if unknown:
        raise SystemExit(f"particle_clozes.json: no such particle {sorted(unknown)}")
    out = []
    for pa in s04["particles"]:
        expr, ex = pa["expression"], pa["example"]
        if expr in ex:
            if pa["id"] in hand:
                raise SystemExit(f"particle_clozes.json: {pa['id']} can be blanked from its "
                                 "example, so its hand-written cloze is stale")
            c = {"prompt": ex.replace(expr, BLANK, 1), "answer": expr, "accepted": [],
                 "from": "example"}
        elif pa["id"] in hand:
            h = hand[pa["id"]]
            c = {"prompt": h["prompt"], "answer": h["answer"],
                 "accepted": h.get("accepted", []), "from": "particle_clozes.json"}
            if not any(c["prompt"].replace(BLANK, a, 1) == ex
                       for a in [c["answer"], *c["accepted"]]):
                raise SystemExit(f"particle_clozes.json: {pa['id']} filled in is not its "
                                 f"example {ex!r}")
        else:
            raise SystemExit(f"{pa['id']}: {expr!r} is not in its example, and "
                             "particle_clozes.json has no cloze for it")
        if c["prompt"].count(BLANK) != 1 or c["answer"] in c["prompt"]:
            raise SystemExit(f"{pa['id']}: cloze needs one blank and must not show its answer")
        if not all(kana_ok(s) for s in [c["prompt"], c["answer"], *c["accepted"]]):
            raise SystemExit(f"{pa['id']}: cloze not kana")
        out.append(c)
    return out


def particle_sentences(s04: dict, clozes: list[dict]) -> tuple[dict[str, list[dict]], bool]:
    """The drafted sentences of each particle, from particle_sentences.json, and the file's
    review flag (false when absent). Each particle needs exactly EXTRA_SENTENCES. A
    sentence is stale when it names no particle, blanks another answer than its
    particle's cloze, drops a spelling that cloze accepts, or repeats the lesson example.
    It leaks when it has other than one blank or shows its answer or an accepted
    spelling. A stale or leaking sentence, one not in kana, or one with no English fails
    the publish."""
    doc = json.loads(PARTICLE_SENTENCES.read_text(encoding="utf-8"))
    drafted = doc["sentences"]
    by_id = {pa["id"]: c for pa, c in zip(s04["particles"], clozes)}
    unknown = set(drafted) - set(by_id)
    if unknown:
        raise SystemExit(f"particle_sentences.json: no such particle {sorted(unknown)}")
    out: dict[str, list[dict]] = {}
    for pid, cloze in by_id.items():
        ss = drafted.get(pid, [])
        if len(ss) != EXTRA_SENTENCES:
            raise SystemExit(f"particle_sentences.json: {pid} needs {EXTRA_SENTENCES} "
                             f"sentences, has {len(ss)}")
        out[pid] = []
        for i, s in enumerate(ss):
            where = f"particle_sentences.json: {pid} sentence {i + 1}"
            prompt, ans, acc = s.get("prompt", ""), s.get("answer", ""), s.get("accepted", [])
            if ans != cloze["answer"]:
                raise SystemExit(f"{where} is stale: it blanks {ans!r}, the particle's "
                                 f"cloze blanks {cloze['answer']!r}")
            if not set(cloze["accepted"]) <= set(acc):
                raise SystemExit(f"{where} is stale: it does not accept "
                                 f"{sorted(set(cloze['accepted']) - set(acc))}")
            if prompt == cloze["prompt"]:
                raise SystemExit(f"{where} repeats the lesson example")
            if prompt.count(BLANK) != 1 or any(a in prompt for a in [ans, *acc]):
                raise SystemExit(f"{where}: cloze needs one blank and must not show its "
                                 "answer")
            if not all(kana_ok(x) for x in [prompt, ans, *acc]):
                raise SystemExit(f"{where}: not kana")
            if not str(s.get("english", "")).strip():
                raise SystemExit(f"{where}: no English")
            # Publish exactly the values checked above, so a sentence with no `accepted`
            # key cannot pass here and fail later.
            out[pid].append({"prompt": prompt, "answer": ans, "accepted": acc,
                             "english": s["english"]})
    prompts = [c["prompt"] for c in clozes] + [s["prompt"] for ss in out.values() for s in ss]
    if len(prompts) != len(set(prompts)):
        raise SystemExit("particle_sentences.json: two particle sentences share a prompt")
    return out, bool(doc.get("reviewed", False))


def particles(s04: dict) -> list[dict]:
    """The published particles: each with its cloze and the English of its example, from
    particle_english.json. A particle with no English, or English for no particle, fails
    the publish. `example_en_reviewed` carries the file's review flag to the app.
    `sentences` holds the cloze (with that English and flag) and then the particle's
    drafted sentences from particle_sentences.json, with that file's flag (PIN-4)."""
    doc = json.loads(PARTICLE_EN.read_text(encoding="utf-8"))
    en = doc["english"]
    ids = [pa["id"] for pa in s04["particles"]]
    unknown = set(en) - set(ids)
    if unknown:
        raise SystemExit(f"particle_english.json: no such particle {sorted(unknown)}")
    missing = [i for i in ids if not str(en.get(i, "")).strip()]
    if missing:
        raise SystemExit(f"particle_english.json: no English for {missing}")
    en_reviewed = bool(doc.get("reviewed"))
    clozes = particle_clozes(s04)
    drafted, drafted_reviewed = particle_sentences(s04, clozes)
    keep = ("prompt", "answer", "accepted")
    return [{**{k: p[k] for k in ("id", "expression", "meaning", "example", "taught_in")},
             "example_en": en[p["id"]], "example_en_reviewed": en_reviewed,
             "cloze": c,
             "sentences": [{**c, "english": en[p["id"]], "reviewed": en_reviewed},
                           *({**{k: s[k] for k in keep}, "from": "particle_sentences.json",
                              "english": s["english"], "reviewed": drafted_reviewed}
                             for s in drafted[p["id"]])]}
            for p, c in zip(s04["particles"], clozes)]


def prereqs(point: dict) -> list[str]:
    """The conjugation ideas a checklist point uses, in order, from `requires_forms`."""
    out: list[str] = []
    for f in point.get("requires_forms") or []:
        if f not in FORM_PREREQS:
            raise SystemExit(f"{point['id']}: requires_forms names {f!r}, which maps to no "
                             "conjugation idea")
        out += [p for p in FORM_PREREQS[f] if p not in out]
    return out


def reference(b: dict) -> list[dict]:
    titles = {"counters": "Counters", "months": "Months", "durations": "Lengths of time",
              "dates": "Dates"}
    out = []
    for t in ("counters", "months", "dates", "durations"):
        its = [i for i in b["items"] if i["table"] == t]
        cols = list(dict.fromkeys(i["counter"]["written"] for i in its))
        out.append({
            "id": t, "title": titles[t],
            "columns": [next({"written": c, "kana": i["counter"]["kana"], "gloss": i["counter"]["gloss"]}
                             for i in its if i["counter"]["written"] == c) for c in cols],
            "rows": list(dict.fromkeys(i["number"] for i in its)),
            "cells": [{"row": i["number"], "col": i["counter"]["written"], "reading": i["reading"],
                       "alt": i["alt"], "mark": i["mark"]} for i in its],
        })
    return out


def pairs(s02: dict, s03: dict) -> list[dict]:
    out = []
    for it in s02["items"]:
        out.append({"transitive": it["transitive"], "intransitive": it["intransitive"],
                    "transitive_group": it.get("transitive_group"),
                    "intransitive_group": it.get("intransitive_group"),
                    "gloss": it["gloss"], "ex_transitive": it["example_transitive"],
                    "ex_intransitive": it["example_intransitive"], "source": "Mari"})
    for it in s03["items"]:
        if "transitive_verb" not in it:
            continue
        out.append({"transitive": it["transitive_verb"], "intransitive": it["intransitive_verb"],
                    "transitive_group": it.get("transitive_group"),
                    "intransitive_group": it.get("intransitive_group"),
                    "gloss": "", "ex_transitive": it["transitive_kana"] + "。",
                    "ex_intransitive": it["intransitive_kana"] + "。",
                    "kanji_transitive": plain_of(it["transitive"]) + "。",
                    "kanji_intransitive": plain_of(it["intransitive"]) + "。",
                    "kind": it.get("kind", "verb"), "source": "Textbook 8課"})
    return out


def drill(s02: dict, s03: dict, review: dict) -> dict:
    verbs: dict[str, int] = {}
    for it in s02["items"] + [i for i in s03["items"] if "transitive_verb" in i]:
        for side in ("transitive", "intransitive"):
            v = it.get(f"{side}_verb", it.get(side))
            g = it.get(f"{side}_group")
            if v and " " not in v and g:
                verbs.setdefault(v, g)
    lesson30 = json.loads((ASSET.parent / "jp_lessons.json").read_text(encoding="utf-8"))
    for l in lesson30["lessons"]:
        for i in l["items"]:
            if i.get("dictionary") and len(group(i["dictionary"])) == 1:
                verbs.setdefault(i["dictionary"], i["verbGroup"])
    return {"forms": FORMS,
            "verbs": [{"dictionary": v, "group": g, **conjugate(v, g)} for v, g in sorted(verbs.items())]}


def run(out: Path = ASSET) -> tuple[dict, list[str]]:
    review = json.loads(CORRECTIONS.read_text(encoding="utf-8"))
    bundles = {s: load(s) for s in review["approved_sources"]}
    for s, b in bundles.items():
        if b["state"] != "needs_review":
            raise SystemExit(f"{s} is {b['state']}, not publishable")
    applied = apply_corrections(bundles, review)

    s04 = bundles["s04_mari_checklist"]
    mari = {p["id"]: p for p in s04["items"]}
    vocab = json.loads(LESSONS.read_text(encoding="utf-8"))
    dictionary = speech_dictionary(lesson_words(vocab), speech_spellings())
    lessons, skipped = {}, []
    for f in sorted(DRAFTS.glob("L*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        errs = check_draft(d, mari)
        if errs:
            skipped += [f"{f.name}: {e}" for e in errs]
            continue
        add_speech(d, dictionary)
        lessons[d["lesson"]] = d
    # Class points pass the same draft rules, each against its own example. Unlike a
    # draft, a failing one fails the publish: no checklist row would show it instead.
    notes = load_class_notes()
    check_class_lessons(notes, s04["lessons"])
    class_points = notes["points"]
    errs = check_draft({"points": class_points}, {p["id"]: p for p in class_points},
                       whose="its own")
    if errs:
        raise SystemExit(f"{CLASS_KEY}: " + "; ".join(errs))
    add_speech({"points": class_points}, dictionary)
    # Cataloging runs before Publishing: every item's type and uses come from it, so the
    # app's search and sort read the same catalog the pipeline checked.
    catalog = build_catalog(bundles=bundles)
    cat_uses = {e["id"]: e["uses"] for e in catalog["entries"]}
    missing = (set(mari) | {p["id"] for p in class_points}) - set(cat_uses)
    if missing:
        raise SystemExit(f"catalog: grammar points with no entry {sorted(missing)}")
    grammar = []
    for n in s04["lessons"]:
        pts = [p for p in s04["items"] if p["lesson"] == n]
        cls = [p for p in class_points if p["lesson"] == n]
        d = lessons.get(n, {})
        drafted = {p["id"]: p for p in d.get("points", [])}
        grammar.append({
            "lesson": n, "title": d.get("title", ""),
            # A class point carries its drafted lesson, so its lesson is a draft too.
            "status": "draft" if d or cls else "outline",
            "points": [{"id": p["id"], "pattern": p["pattern"], "goal": p["goal"],
                        "uses": cat_uses[p["id"]], "prereqs": prereqs(p),
                        "example": p["example"], **{k: v for k, v in drafted.get(p["id"], {}).items()
                                                     if k not in ("id",)}} for p in pts]
            # Class points follow Mari's points in their lesson (D10).
            + [{"id": p["id"], "pattern": p["pattern"], "goal": p["goal"],
                "uses": cat_uses[p["id"]], "prereqs": prereqs(p), "example": p["example"],
                **{k: v for k, v in p.items() if k not in CLASS_POINT_INPUT},
                "reviewed": notes["reviewed"]} for p in cls],
        })

    doc = {
        "note": "Grammar from Mari's N4 checklist (lessons 26 to 50), with short lessons drafted "
                "for review. Reference tables, verb pairs and conjugations are extracted and checked.",
        "reviewed": {"by": review["reviewed_by"], "at": review["reviewed_at"], "corrections": applied},
        "types": catalog["types"],
        "uses": catalog["uses"],
        "catalog": catalog["entries"],
        "grammar": grammar,
        "words": catalog["words"],
        "particles": particles(s04),
        "reference": reference(bundles["s01_number"]),
        "pairs": pairs(bundles["s02_pairs_mari"], bundles["s03_pairs_textbook"]),
        "conjugation": drill(bundles["s02_pairs_mari"], bundles["s03_pairs_textbook"], review),
    }
    out.write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")
    drafted = sum(1 for g in grammar if g["status"] == "draft")
    print(f"wrote {out.name}: {len(grammar)} lessons ({drafted} drafted), "
          f"{len(doc['pairs'])} pairs, {len(doc['conjugation']['verbs'])} drill verbs, "
          f"{len(applied)} corrections")
    for s in skipped:
        print("SKIP", s)
    return doc, skipped


def main(argv: list[str] | None = None) -> int:
    import argparse

    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--upload", metavar="UID",
                    help="upload the course folder to this account after publishing")
    ap.add_argument("--bucket", help="the Storage bucket (default: JP_COURSE_BUCKET)")
    args = ap.parse_args(argv)
    # The word file first: the grammar file's catalog reads it. The class words join it
    # before its speech forms are drafted, so they get theirs too.
    publish_class_words()
    publish_word_speech()
    run()
    if args.upload:
        from course_upload import FirebaseCourseClient, upload
        upload(COURSE_DIR, args.upload, FirebaseCourseClient(args.bucket))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
