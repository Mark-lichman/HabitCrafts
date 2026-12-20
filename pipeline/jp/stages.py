"""Registry: which OPM stage each pipeline/jp module runs (PIN-12).

Every .py file under pipeline/jp (tests, fixtures and drafts aside) is either in STAGES,
naming the STAGE_IO keys from pipeline/extraction_schemas.py it implements, or in
HELPERS, with the reason it runs no stage. pipeline/jp/tests/test_opm_sync.py fails
when a module is in neither, or names a stage STAGE_IO does not hold.

Keys are paths relative to pipeline/jp, with forward slashes.
"""

from __future__ import annotations

STAGES: dict[str, tuple[str, ...]] = {
    "common.py": ("Ingesting", "Assembling"),
    "image_table.py": ("NormalizingPictureTable",),
    "s01_counters.py": ("Ingesting", "NormalizingPictureTable", "TableExtracting",
                        "ValidatingSources"),
    "s02_pairs_mari.py": ("Ingesting", "Normalizing", "TableExtracting", "ValidatingSources"),
    "s03_pairs_textbook.py": ("Ingesting", "Transcribing", "TableExtracting",
                              "ValidatingSources"),
    "s04_mari_checklist.py": ("Ingesting", "NormalizingSheet", "CurriculumImporting",
                              "ValidatingSources"),
    "s05_mari_verb_forms.py": ("Ingesting", "NormalizingSheet", "TableExtracting",
                               "ValidatingSources"),
    # The Conjugation Engine is an instrument of cross-source validation and of the
    # draft checks in publish.py.
    "conjugate.py": ("ValidatingSources",),
    "catalog.py": ("Cataloging",),
    # check_draft() is the deterministic Validating gate for the LM drafts. It also runs
    # the kanji twin checks (check_twin, ruby_errors) on every draft field, and checks
    # each spoken sentence's speech-only kanji form (check_speech). draft_speech() writes
    # that form with any kanji from the vocabulary's spellings, its reading checked against
    # the hiragana (plan 2026-11-30, Task 9). It calls no LM, so it is Kanji Validating's
    # deterministic half, not Kanji Drafting. speech_spellings.json adds the spelling of a
    # word the vocabulary gives none, and publish_word_speech() writes each vocabulary
    # card's forms into jp_lessons.json the same way. Before the speech forms,
    # publish_class_words() merges the class words of class_notes.json into jp_lessons.json.
    "publish.py": ("Validating", "KanjiValidating", "PublishingApp"),
    # Publishing's last step: the course folder goes to the learner's account (Storage
    # files, then the Firestore manifest), never into the repo (plan 2026-11-30, Task 19).
    "course_upload.py": ("PublishingApp",),
    # The two review/ scripts move with the judge files and drafts to the course input
    # folder, review/ under JP_COURSE_INPUT_DIR (plan 2026-11-30, Task 28, D4), so
    # test_opm_sync.py looks for them there once they leave the repo. Both scripts are
    # spent one-shot passes that resolve paths from their own folder, so they run only
    # from a repo checkout, never from the input folder.
    # Applies the reviewed findings of the judge pass to the drafts.
    "review/apply_judge_fixes.py": ("Judging",),
    # Applies Mark's kanji rulings of 2026-10-26 (the strict kanji_n5_n4.json list,
    # 私{わたし}, and 分{わ}かる) to the twins, and logs each change as a judge finding.
    "review/apply_kanji_rulings.py": ("Judging",),
    # Kanji twin helpers: reading-of, printed-text, and the bracket-form check that
    # publish.check_twin() calls.
    "ruby.py": ("KanjiValidating",),
}

HELPERS: dict[str, str] = {
    "stages.py": "this registry",
    "refresh_fixtures.py": "copies extractor output into the CI fixtures; runs no stage",
    "vocab_clean.py": "cleans the course folder's vocabulary file after a re-extraction; the "
                      "word-list extractor is not part of this pipeline, so that pass runs no "
                      "stage. It also holds add_class_words, which publish.py calls on every "
                      "publish.",
    "starter_kana.py": "writes the built-in starter course asset from a fixed chart; it reads "
                       "no source, so it runs no stage",
    "lean.py": "checks the lean records of docs/opm-sheet-extraction.md (Item Mining's Raw "
               "Items) and builds tiles, hiragana, romaji, choices and table tries from them. "
               "That model's stages are not in STAGE_IO, so it runs no stage here; "
               "course_upload.py calls its check before an upload.",
    "sheet_eval.py": "scores the sheet extraction prompt (firebase/sheet_functions/prompt.md) "
                     "against the answer keys of tests/fixtures/sheets and checks the "
                     "committed eval report; it builds no course, so it runs no stage",
}
