"""Cataloging: every extracted item gets a lesson TYPE and its USES, at extraction time.
Run after s01..s05: python catalog.py   (publish.py runs it too)

Why a stage of its own: search and sort in the app must not guess what a piece of
content is. The type comes from which extractor produced it (deterministic). The
uses come from uses.json (Use Tagging, an LM judgment kept as reviewable data).

Output: out/catalog/catalog.json, one entry per findable thing:
  {id, type, source, lesson?, title, summary, uses[], search, from[], open: {screen, params}}
and, beside the entries, one row per word of jp_lessons.json (`words`), for the mastery
queue: {id (the image stem, or the word's own id when it has no image), reading, gloss,
lesson, verbGroup}, and `from` for a class word. The words are not entries: the
per-lesson `vocabulary` entry stands for a lesson's words, and the app finds a word by
its reading or gloss.

The Topics search (lib/components/pages/quiet_room_mastery/topic_index.dart) reads the
rows that stand for items (grammar_point, particle, verb_pair, conjugation,
reference_table, vocabulary) plus the words. A `source_file` entry stands for no item
and is not searched.

`from` records which data files an entry came from. test_catalog_sources.py checks it.
No app screen searches by `from` or opens a `source_file` entry. Each data file has a
`source_file` entry of its own: its role, its origin and counts computed from the file
at build time, so the counts live here and nowhere in prose (PIN-13).

The inputs come from the course input folder (common.INPUT_DIR, JP_COURSE_INPUT_DIR) and
the word file from the course folder (common.COURSE_DIR, JP_COURSE_DIR), both outside
the repo (plan 2026-11-30-learning-mastery-build, Task 28, D4). Only the kanji list is
read from the repo. A `source_file` entry's `file` names its folder by that variable, as
in `JP_COURSE_INPUT_DIR/uses.json`, and a repo file by its repo path.

Class notes (design update plan 2026-12-06, Task 16): the optional `class_notes.json` at
the top of the input folder holds grammar points and words from Mark's classes and a
`reviewed` flag. Each class point (`class.L<n>.<k>`) gets a grammar_point entry, and each
class word, once publish.py has put it into the word file as `class_L<n>_<k>`, gets a word
row. Both carry a `from` of `class_notes.json`, and so does the vocabulary entry of a
lesson that holds class words. `load_class_notes` reads and checks the file. With no file,
the catalog is what it was before the file existed.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from common import BUNDLE_DIR, COURSE_DIR, INPUT_DIR, is_kana, write
from vocab_clean import is_class_word

HERE = Path(__file__).parent
# The course folder the word file is read from (common.COURSE_DIR, outside the repo).
ASSETS = COURSE_DIR
DRAFTS = INPUT_DIR / "drafts"
USES = INPUT_DIR / "uses.json"
CORRECTIONS = INPUT_DIR / "corrections.json"
CLOZES = INPUT_DIR / "particle_clozes.json"
PARTICLE_SENTENCES = INPUT_DIR / "particle_sentences.json"
# Optional: grammar points and words from Mark's classes (Task 16).
CLASS_NOTES = INPUT_DIR / "class_notes.json"
CLASS_KEY = "class_notes.json"
CLASS_SOURCE = "Class notes"
CLASS_POINT_ID = re.compile(r"class\.L(\d+)\.\d+")
# How a source_file entry names the folder a file sits in.
INPUT_LABEL = "JP_COURSE_INPUT_DIR"
COURSE_LABEL = "JP_COURSE_DIR"

TYPES = {
    "grammar_point": "Grammar",
    "particle": "Particle",
    "reference_table": "Numbers and counters",
    "verb_pair": "Verb pair",
    "conjugation": "Conjugation",
    "vocabulary": "Vocabulary",
    "source_file": "Data file",
}

# The five extraction bundles, in stage order. Their reviewed copies sit in BUNDLE_DIR.
SOURCE_BUNDLES = {
    "s01_number": ("counters, months, dates and lengths of time",
                   "number.pdf, a picture of a table with an OCR layer"),
    "s02_pairs_mari": ("transitive and intransitive verb pairs with examples",
                       "Mari's Canva table"),
    "s03_pairs_textbook": ("verb pairs and sentences, printed with kanji",
                           "textbook 8課, a scanned page"),
    "s04_mari_checklist": ("grammar points and particles, by lesson",
                           "Mari's N4 sheet, Checklist and particle tabs"),
    "s05_mari_verb_forms": ("worked conjugations, the gold set for conjugate.py",
                            "Mari's N4 sheet, Verb Forms Summary tab"),
}

FORM_LABELS = {
    "masu": "ます form", "te": "て form", "ta": "た form", "nai": "ない form",
    "potential": "potential form", "volitional": "volitional form",
    "conditional": "conditional (ば) form", "imperative": "imperative form",
    "prohibitive": "negative imperative (な)", "passive": "passive form",
    "causative": "causative form", "causative_passive": "causative passive form",
}


def _bundle(source: str) -> dict:
    return json.loads((BUNDLE_DIR / source / "lesson_bundle.json").read_text(encoding="utf-8"))


def _number(v) -> bool:
    """True for a whole number that is not a bool."""
    return isinstance(v, int) and not isinstance(v, bool)


def _text(v) -> bool:
    return isinstance(v, str) and bool(v.strip())


def load_class_notes(path: Path | None = None) -> dict:
    """class_notes.json (CLASS_NOTES unless [path]): {reviewed, points, words}, or no
    points and no words when the file is absent. A malformed point or word fails the
    publish: a point's id must be `class.L<lesson>.<k>`, unique, and it needs a pattern, a
    goal, uses and an example in kana; a word needs kana, a kanji spelling, a gloss and a
    lesson number, and its context, when it has one, is a string. The draft rules
    (publish.check_draft) and the lesson's place in Mari's checklist are checked where the
    checklist is read."""
    path = path or CLASS_NOTES
    if not path.exists():
        return {"reviewed": False, "points": [], "words": []}
    doc = json.loads(path.read_text(encoding="utf-8"))
    points, words = doc.get("points", []), doc.get("words", [])
    errs: list[str] = []
    for i, p in enumerate(points):
        pid, n = p.get("id"), p.get("lesson")
        where = f"point {pid or i + 1}"
        m = CLASS_POINT_ID.fullmatch(pid) if isinstance(pid, str) else None
        if not _number(n):
            errs.append(f"{where}: no lesson number")
        elif m is None or int(m.group(1)) != n:
            errs.append(f"{where}: id is not class.L{n}.<k>")
        for field in ("pattern", "goal"):
            if not _text(p.get(field)):
                errs.append(f"{where}: no {field}")
        uses = p.get("uses")
        if not isinstance(uses, list) or not uses or not all(_text(u) for u in uses):
            errs.append(f"{where}: no uses")
        if not _text(p.get("example")) or not is_kana_text(p["example"]):
            errs.append(f"{where}: example missing or not kana")
    ids = [p.get("id") for p in points]
    if len(ids) != len(set(ids)):
        errs.append("two class points share an id")
    for i, w in enumerate(words):
        where = f"word {i + 1}"
        if not _text(w.get("kana")) or not is_kana_text(w["kana"]):
            errs.append(f"{where}: kana missing or not kana")
        for field in ("kana", "context"):
            if isinstance(w.get(field), str) and HYPHEN_OR_BRACKET.search(w[field]):
                errs.append(f"{where}: {field} holds a hyphen or bracket")
        for field in ("kanji", "gloss"):
            if not _text(w.get(field)):
                errs.append(f"{where}: no {field}")
        if not _number(w.get("lesson")) or w["lesson"] < 1:
            errs.append(f"{where}: no lesson number")
        if "context" in w and not isinstance(w["context"], str):
            errs.append(f"{where}: context must be a string")
    if errs:
        raise SystemExit(f"{CLASS_KEY}: " + "; ".join(errs))
    return {"reviewed": bool(doc.get("reviewed", False)), "points": points, "words": words}


# What a hiragana sentence may hold beside kana (publish.JP_PUNCT, kept here so this
# module does not import publish).
_PUNCT = re.compile(r"[。、！？「」／・＿\s0-9０-９ー〜～（）()]")
# What a word's kana or context may not hold. A sheet word gets its bracket split into
# context by vocab_clean.clean_item, but add_class_words copies a class word as given, and
# test_vocab_clean.py refuses a reading or context that holds one of these.
HYPHEN_OR_BRACKET = re.compile(r"[-－‐\[\]［］()（）]")


def is_kana_text(s: str) -> bool:
    """True when [s] is kana once its punctuation is removed."""
    s = _PUNCT.sub("", s)
    return not s or is_kana(s)


def check_class_lessons(notes: dict, lessons: list[int]) -> None:
    """Each class point must sit in a lesson of Mari's checklist, the lessons the grammar
    file holds, or the publish fails."""
    bad = [f"point {p['id']}: no lesson {p['lesson']} in the checklist"
           for p in notes["points"] if p["lesson"] not in lessons]
    if bad:
        raise SystemExit(f"{CLASS_KEY}: " + "; ".join(bad))


def _from(e: dict, corrections: dict, drafted_points: set[str],
          class_lessons: frozenset[int] = frozenset()) -> list[str]:
    """The keys of the data files an item entry came from. [class_lessons] are the word
    lessons that hold class words."""
    t = e["type"]
    if e["source"] == CLASS_SOURCE:
        return [CLASS_KEY]
    if t == "grammar_point":
        keys = ["s04_mari_checklist", "uses.json"]
        if e["id"] in drafted_points:
            keys.append("_points.json")
        if (DRAFTS / f"L{e['lesson']}.json").exists():
            keys.append(f"L{e['lesson']}.json")
    elif t == "particle":
        keys = ["s04_mari_checklist", "uses.json"]
    elif t == "reference_table":
        keys = ["s01_number"]
    elif t == "verb_pair":
        keys = [e["id"].split(".")[0]]
    elif t == "conjugation":
        # publish.drill() builds the verb list from the two pair bundles and the
        # vocabulary file. s05 is the gold set for conjugate.py's tests, not an input.
        keys = ["s02_pairs_mari", "s03_pairs_textbook", "jp_lessons.json"]
    else:  # vocabulary
        keys = ["jp_lessons.json"]
        if e["lesson"] in class_lessons:
            keys.append(CLASS_KEY)
    # A reviewed correction names its item id; a reference table holds many items.
    prefix = f"s01_number.{e['id'].split('.', 1)[1]}." if t == "reference_table" else None
    if any(c["item"] == e["id"] or (prefix and c["item"].startswith(prefix))
           for c in corrections["corrections"]):
        keys.append("corrections.json")
    return keys


def _with_from(e: dict, corrections: dict, drafted_points: set[str],
               class_lessons: frozenset[int] = frozenset()) -> dict:
    out = {k: v for k, v in e.items() if k != "open"}
    return {**out, "from": _from(e, corrections, drafted_points, class_lessons),
            "open": e["open"]}


def count_label(key: str, n: int) -> str:
    """The count key as the summary says it: plural as written, singular for a count of
    one. Every key is a plural noun phrase whose plural words end in a plain `s` (`operator
    additions`, `points tagged`), so the singular drops that `s` from each word that has
    it. A word with no `s` (`N5 kanji`) is the same in both numbers."""
    if n == 1:
        return " ".join(w[:-1] if w.endswith("s") else w for w in key.split(" "))
    return key


def _source_entry(key: str, file: str, title: str, role: str, origin: str,
                  counts: dict[str, int], lesson: int | None = None) -> dict:
    """One data file. Counts are computed by the caller from the file, never typed."""
    said = ", ".join(f"{n} {count_label(k, n)}" for k, n in counts.items())
    e = {"id": f"file.{key}", "type": "source_file", "source": origin}
    if lesson is not None:
        e["lesson"] = lesson
    # The counts lead the summary so the data file's live counts read first: they are
    # the point of the entry. The key often equals the base name, so the search terms
    # are de-duplicated in order.
    return {**e, "title": title, "summary": f"{said}. {role[0].upper()}{role[1:]}.",
            "uses": [], "search": list(dict.fromkeys([file, file.rsplit("/", 1)[-1], key, origin])),
            "file": file, "role": role, "origin": origin, "counts": counts,
            "from": [key], "open": {"screen": "search", "query": key}}


def source_files(uses: dict, corrections: dict, points_file: list, vocab: dict,
                 class_notes: dict | None = None) -> list[dict]:
    """One entry per data file. class_notes.json has one only when [class_notes] is the
    file's content, so an absent file has none."""
    out = []
    for src, (role, origin) in SOURCE_BUNDLES.items():
        b = _bundle(src)
        counts = {"items": len(b["items"])}
        if src == "s04_mari_checklist":
            counts |= {"particles": len(b["particles"]), "lessons": len(b["lessons"])}
        out.append(_source_entry(src, f"{INPUT_LABEL}/bundles/{src}/lesson_bundle.json",
                                 f"{src}/lesson_bundle.json", role, origin, counts))
    out.append(_source_entry(
        "_points.json", f"{INPUT_LABEL}/drafts/_points.json", "_points.json",
        "the grammar points handed to LM Drafting", "Mari's N4 sheet, Checklist tab",
        {"points": len(points_file)}))
    for f in sorted(DRAFTS.glob("L*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        pts = d["points"]
        out.append(_source_entry(
            f.name, f"{INPUT_LABEL}/drafts/{f.name}", f.name,
            "a short lesson per grammar point: explanation, second example, practice",
            "LM Drafting, checked by publish.check_draft() and a judge pass",
            {"points": len(pts),
             "examples": sum(len(p.get("examples", [])) for p in pts),
             "practice items": sum(len(p.get("practice", [])) for p in pts)},
            lesson=d["lesson"]))
    out.append(_source_entry(
        "uses.json", f"{INPUT_LABEL}/uses.json", "uses.json",
        "the uses each grammar point serves", "LM Use Tagging, kept as reviewable data",
        {"uses": len(uses["uses"]), "points tagged": len(uses["points"]),
         "particles tagged": len(uses.get("particles", {}))}))
    kanji = json.loads((HERE / "kanji_n5_n4.json").read_text(encoding="utf-8"))
    out.append(_source_entry(
        "kanji_n5_n4.json", "pipeline/jp/kanji_n5_n4.json", "kanji_n5_n4.json",
        "the only kanji a kanji version may use", kanji["source"],
        {"N5 kanji": len(kanji["N5"]), "N4 kanji": len(kanji["N4"]),
         "operator additions": len(kanji.get("operator_additions", {}))}))
    out.append(_source_entry(
        "corrections.json", f"{INPUT_LABEL}/corrections.json", "corrections.json",
        "approved sources and reviewed corrections", "Mark's review",
        {"approved sources": len(corrections["approved_sources"]),
         "corrections": len(corrections["corrections"])}))
    clozes = json.loads(CLOZES.read_text(encoding="utf-8"))
    out.append(_source_entry(
        "particle_clozes.json", f"{INPUT_LABEL}/particle_clozes.json", "particle_clozes.json",
        "a cloze for each particle whose example does not hold it verbatim",
        "hand-written from Mari's particle examples", {"clozes": len(clozes["clozes"])}))
    sentences = json.loads(PARTICLE_SENTENCES.read_text(encoding="utf-8"))
    out.append(_source_entry(
        "particle_sentences.json", f"{INPUT_LABEL}/particle_sentences.json",
        "particle_sentences.json",
        "more cloze sentences for each particle, with English, beside its lesson example",
        "LM Drafting, checked by publish.particle_sentences() and a judge pass",
        {"particles": len(sentences["sentences"]),
         "sentences": sum(len(v) for v in sentences["sentences"].values())}))
    if class_notes is not None:
        out.append(_source_entry(
            CLASS_KEY, f"{INPUT_LABEL}/{CLASS_KEY}", CLASS_KEY,
            "grammar points and words from Mark's classes, published beside Mari's points "
            "and the Langoal words",
            "Mark's class notes, drafted by an LM and checked by publish.check_draft()",
            {"points": len(class_notes["points"]), "words": len(class_notes["words"])}))
    out.append(_source_entry(
        "jp_lessons.json", f"{COURSE_LABEL}/jp_lessons.json", "jp_lessons.json",
        "vocabulary, lesson by lesson", "Langoal word-list PDFs",
        {"lessons": len(vocab["lessons"]),
         "words": sum(len(l["items"]) for l in vocab["lessons"]),
         "missing lessons": len(vocab.get("missingLessons", []))}))
    return out


def words(vocab: dict) -> list[dict]:
    """One row per word: its id (the image stem, or its own id for a word with no image),
    reading, gloss, lesson and verb group (null for a word that is not a verb). A class word's row adds a `from` of class_notes.json."""
    return [{"id": w["id"], "reading": w["kana"], "gloss": w["gloss"], "lesson": l["lesson"],
             "verbGroup": w.get("verbGroup"),
             **({"from": [CLASS_KEY]} if is_class_word(w) else {})}
            for l in vocab["lessons"] for w in l["items"]]


def build(save: bool = False, bundles: dict | None = None) -> dict:
    """`bundles` are the bundles publish.py already corrected; without them the checklist
    is read and corrected here, so a search term is the text the app shows."""
    uses = json.loads(USES.read_text(encoding="utf-8"))
    tags = uses["points"]
    entries: list[dict] = []

    if bundles is not None:
        s04 = bundles["s04_mari_checklist"]
    else:
        from publish import apply_corrections  # publish imports this module
        s04 = _bundle("s04_mari_checklist")
        review = json.loads(CORRECTIONS.read_text(encoding="utf-8"))
        apply_corrections({"s04_mari_checklist": s04},
                          {"corrections": [c for c in review["corrections"]
                                           if c["source"] == "s04_mari_checklist"]})
    for p in s04["items"]:
        entries.append({
            "id": p["id"], "type": "grammar_point", "source": "Mari", "lesson": p["lesson"],
            "title": p["pattern"], "summary": p["goal"], "uses": tags[p["id"]],
            "search": [p["example"]],
            "open": {"screen": "grammar", "lesson": p["lesson"], "point": p["id"]},
        })
    # Class points follow Mari's, with the uses the class notes give them (Task 16).
    class_path = CLASS_NOTES
    class_notes = load_class_notes(class_path)
    check_class_lessons(class_notes, s04["lessons"])
    for p in class_notes["points"]:
        entries.append({
            "id": p["id"], "type": "grammar_point", "source": CLASS_SOURCE,
            "lesson": p["lesson"], "title": p["pattern"], "summary": p["goal"],
            "uses": p["uses"], "search": [p["example"]],
            "open": {"screen": "grammar", "lesson": p["lesson"], "point": p["id"]},
        })
    # A particle inherits the uses of the checklist points that teach it.
    for pa in s04["particles"]:
        key = pa["expression"].split("（")[0].split("〜")[0]
        inherited = sorted({u for p in s04["items"] if p["lesson"] in pa["taught_in"]
                            and key in p["pattern"] for u in tags[p["id"]]})
        entries.append({
            "id": pa["id"], "type": "particle", "source": "Mari",
            "lesson": pa["taught_in"][0] if pa["taught_in"] else None,
            "title": pa["expression"], "summary": pa["meaning"],
            # Particles no lesson teaches are tagged directly in uses.json.
            "uses": inherited or uses.get("particles", {}).get(pa["expression"], []),
            "search": [pa["example"]],
            "open": {"screen": "grammar", "lesson": pa["taught_in"][0]} if pa["taught_in"]
            else {"screen": "grammar", "query": key},
        })

    s01 = _bundle("s01_number")
    for table, title, summary in (
            ("counters", "Counters", "Counting things: つ, 個, 人, 本, 枚, 匹, 冊, 台..."),
            ("months", "Months", "Month names and numbers of months"),
            ("dates", "Dates", "Days of the month, 1日 to 31日"),
            ("durations", "Lengths of time", "Minutes, hours, days, weeks, months, years")):
        cols = sorted({i["counter"]["written"] + " " + i["counter"]["gloss"]
                       for i in s01["items"] if i["table"] == table})
        entries.append({
            "id": f"s01.{table}", "type": "reference_table", "source": "number.pdf",
            "title": title, "summary": summary, "uses": ["counting"], "search": cols,
            "open": {"screen": "reference", "table": table},
        })

    for src, who in (("s02_pairs_mari", "Mari"), ("s03_pairs_textbook", "Textbook 8課")):
        for it in _bundle(src)["items"]:
            tv = it.get("transitive_verb", it.get("transitive"))
            iv = it.get("intransitive_verb", it.get("intransitive"))
            if not tv or "ex." in it["id"]:
                continue
            entries.append({
                "id": it["id"], "type": "verb_pair", "source": who,
                "title": f"{iv} / {tv}", "summary": it.get("gloss", ""),
                "uses": ["transitivity"], "search": [iv, tv],
                "open": {"screen": "pairs"},
            })

    for form, label in FORM_LABELS.items():
        entries.append({
            "id": f"conj.{form}", "type": "conjugation", "source": "Mari (verb forms)",
            "title": label, "summary": "Conjugation drill", "uses": ["forms"],
            "search": [form], "open": {"screen": "conjugation", "form": form},
        })

    vocab = json.loads((ASSETS / "jp_lessons.json").read_text(encoding="utf-8"))
    for l in vocab["lessons"]:
        entries.append({
            "id": f"vocab.L{l['lesson']}", "type": "vocabulary", "source": l["source"],
            "lesson": l["lesson"], "title": f"第{l['lesson']}課 words",
            "summary": f"{len(l['items'])} words", "uses": [],
            "search": [w["gloss"] for w in l["items"]] + [w["kana"] for w in l["items"]],
            "open": {"screen": "vocabulary", "lesson": l["lesson"]},
        })

    corrections = json.loads(CORRECTIONS.read_text(encoding="utf-8"))
    points_file = json.loads((DRAFTS / "_points.json").read_text(encoding="utf-8"))
    class_lessons = frozenset(l["lesson"] for l in vocab["lessons"]
                              if any(is_class_word(w) for w in l["items"]))
    entries = [_with_from(e, corrections, {p["id"] for p in points_file}, class_lessons)
               for e in entries]
    entries += source_files(uses, corrections, points_file, vocab,
                            class_notes if class_path.exists() else None)

    known = {u["id"] for u in uses["uses"]}
    bad = [(e["id"], u) for e in entries for u in e["uses"] if u not in known]
    if bad:
        raise SystemExit(f"catalog: unknown uses {bad}")
    ids = [e["id"] for e in entries]
    dups = {i for i in ids if ids.count(i) > 1}
    if dups:
        raise SystemExit(f"catalog: duplicate ids {sorted(dups)}")

    catalog = {"types": [{"id": k, "label": v} for k, v in TYPES.items()],
               "uses": uses["uses"], "entries": entries, "words": words(vocab)}
    if save:  # only the stage run saves; publish and tests just read it
        write("catalog", "catalog", catalog)
    return catalog


if __name__ == "__main__":
    c = build(save=True)
    from collections import Counter
    print(len(c["entries"]), "entries", dict(Counter(e["type"] for e in c["entries"])))
    untagged = [e["id"] for e in c["entries"] if not e["uses"] and e["type"] not in ("vocabulary", "source_file")]
    print("no uses:", untagged)
