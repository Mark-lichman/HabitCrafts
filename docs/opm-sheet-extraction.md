# OPM — Sheet Extraction (draft for review)

Status: draft, 2026-12-11. It feeds plan `docs/plans/2026-12-11-onboarding.md`. Mark reviews it in
draw.io before the plan is final.

A learner adds a study sheet in the app. A server function reads it, the learner checks what it
found, and the items join the course. This model builds on
[opm-lesson-extraction.md](opm-lesson-extraction.md) (SD Content Extracting, SD3 Structured
Sources, SD5 Planning) and [opm-goals.md](opm-goals.md) (SD1 Starter Tree Building, SD2 Live
Syncing). Where a thing is the same, the name is the same.

Scope ruling (2026-12-11): Japanese only for now. The taxonomy (SD2) keeps a general layer so a
later subject adds its own kinds under it.

Regenerate the diagram after an edit to the generator:

```
node docs/opm-sheet-extraction.gen.js
```

The `.gen.js` file is the source. An edit made in draw.io must be copied back into it, or the
next run undoes it. This file is separate from `opm-lesson-extraction`, because
`pipeline/jp/tests/test_opm_sync.py` ties that file's process boxes to `STAGE_IO`.

Colour key: a blue process is an AI model call (server only). A grey process is our own code. An
orange process is the learner. An orange dashed arrow is an asynchronous hop: the next process
starts from the object alone and can retry from it.

## SD — Sheet Adding

- **Learner** handles **Sheet Capturing** and **Sample Picking**.
- **Sheet Capturing** requires **Study Sheet** (a photo, a PDF or a document).
- **Sheet Capturing** invokes **Sheet Uploading**.
- **Sheet Uploading** yields **Sheet File** (Storage `users/{uid}/sheets/{sheetId}/`) and
  **Sheet Job** (`users/{uid}/jp_sheet_jobs/{sheetId}`) at state *queued*.
- **Sheet Job** can be *queued*, *reading*, *needs review*, *added*, *failed*, *over the limit*
  or *not Japanese*.
- **Sheet Job** creation invokes **Cost Guarding** on the server.
- **Cost Guarding** affects **Usage Ledger** (`users/{uid}/jp_usage/{yyyy-mm}`). It checks the App
  Check token, pages a day, uploads a day and a monthly spend cap.
- **Cost Guarding** invokes **Sheet Extracting** when the account is under the limit. Otherwise
  **Sheet Job** changes to *over the limit*.
- **Sheet Extracting** requires **Sheet File**, yields **Found Items** and affects **Sheet Job**
  (stage, progress). SD1 zooms into it.
- **Learner** handles **Item Reviewing**, which consumes **Found Items**. The learner fixes a line,
  removes a line, or taps Looks right.
- **Item Reviewing** invokes **Item Adding** on Looks right.
- **Item Adding** yields **Learner Items** (`users/{uid}/jp_items/{itemId}`), private to the
  account, synced live to phone and web (opm-goals SD2).
- **Sample Picking** consumes **Sample Sheets** (`samples/jp/{sampleId}`, read-only) and yields
  **Learner Items** with provenance *sample*.
- **Catalog Merging** requires **Learner Items**, **Starter Course** (hiragana, katakana) and
  **Course** (optional: a new account has none). It yields **Lesson Catalog**.
- **Starter Tree Building** (opm-goals SD1) and **Planning** (lesson extraction SD5, #322) require
  **Lesson Catalog**.

Rule: no item reaches the catalog before the learner taps Looks right. A failed or over-the-limit
job keeps the Sheet File and offers Try again. The learner can leave the screen while the job runs.

## SD1 — Sheet Extracting (in-zoom)

All on the server. Each stage writes its output to the job, so a retry starts from the last good
stage (the asynchrony rule of opm-lesson-extraction).

- **Page Rendering** consumes **Sheet File** and yields **Rendered Pages** (a page image per page,
  at most 4 pages, and the PDF text layer when there is one).
- **Sheet Classifying** requires **Rendered Pages** and **LLM Engine**, and yields **Sheet
  Profile** (subject, shape, script, level guess, topic, confidence).
- **Sheet Profile** can be *Japanese*, *not Japanese* or *unclear*. *Not Japanese* stops the job
  and changes **Sheet Job** to *not Japanese*.
- **Transcribing** requires **Sheet Profile**, **LLM Engine** and **OCR Engine**, and yields
  **Canonical Page** (text blocks in reading order, tables as cells, furigana beside its word,
  page and box per block, an agreement flag).
- **Romaji Converting** runs only when the script is romaji. It affects **Canonical Page**.
- **Item Mining** requires **Canonical Page**, **Extraction Spec** and **LLM Engine**, and yields
  **Raw Items**. The sheet's shape picks the prompt.
- **Item Typing** consumes **Raw Items**, requires **Item Taxonomy**, and yields **Typed Items**.
- **Validating** (no model) requires **Typed Items**, **Course + Learner Items** and **Conjugation
  Engine**, and yields **Validation Result** (pass, fix or drop per item, with the reason).
- **Assembling** consumes **Validation Result** and yields **Found Items** at *needs review*. It
  changes **Sheet Job** to *needs review*.

Rule: OCR narrows the review, it never replaces it. Every item cites its page and box, so the
review screen shows the crop beside the line. A sheet past 4 pages is cut to 4, and the learner is
told.

## SD2 — Item Taxonomy

- **Subject** consists of **Material**. **Material** consists of **Item**. **Skill** groups
  **Item**. **Goal** consists of **Skill**.
- **Item** exhibits kind, surface, reading, meaning, examples, level, uses, topic, source,
  confidence, provenance and formats.
- General kinds: **Term**, **Pattern**, **Table**, **Paradigm**, **Symbol**.
- Japanese kinds, each under one general kind:
  - Term: **Vocabulary**, **Counter**
  - Pattern: **Grammar Point**, **Particle**
  - Table: **Verb Pair**, **Reference Table**
  - Paradigm: **Conjugation**
  - Symbol: **Kana** (new, the starter course), **Kanji** (waits until the course has kanji)
- **Format Picking** (plain code) requires **Item** and yields **Formats**.
- **Skill Proposing** requires **Item** and yields **Proposed Skills**: one skill per sheet topic,
  the first skill of the starter tree.

Rule: the app reads the general kind for layout and goals, and the Japanese kind for cards.

## SD3 — Extraction Evaluating

- **Mark** handles **Eval Set** (real sheets with gold items) and **Release Gating**.
- **Eval Running** requires **Eval Set** and yields **Eval Report** (per stage metrics, recall,
  precision, kana validity, duplicate rate, cost and seconds per page).
- **Release Gating** consumes **Eval Report** and requires **Release Bar**.
- **Optimizing** consumes **Learner Edits**, requires **Eval Report**, and affects **Extraction
  Spec**.

Rule: sheet upload ships to new accounts only after the Eval Report meets the Release Bar. Learner
edits enter the Eval Set first. They never change a prompt by themselves.

## Open questions

| # | OPD | Question |
|---|-----|----------|
| Q1 | SD | Does a sample copy into Learner Items, or does the catalog read Sample Sheets in place? |
| Q2 | SD | The limits: pages a day, uploads a day, the monthly cap. |
| Q3 | SD | Does Item Adding write a Library entry, or does Library group Learner Items by sheetId? |
| Q4 | SD1 | OCR Engine: Cloud Vision as a cross-check, Claude vision alone, or none? |
| Q5 | SD1 | The model per stage: a strong model for Transcribing and Mining, a cheaper one for the rest? |
| Q6 | SD1 | Does Romaji Converting keep the romaji as an accepted answer? |
| Q7 | SD1 | The A3 prompt was scored on Minna slides only. A table prompt needs its own eval first. |
| Q8 | SD2 | Is Symbol a general kind, or is Kana a Term with a sound? |
| Q9 | SD2 | Does a learner item that matches a course item merge into it, or stay beside it? |
| Q10 | SD2 | Level: JLPT only for Japanese? |
| Q11 | SD3 | The Release Bar numbers. |
| Q12 | SD3 | Do learner edits leave the account for the Eval Set? That needs consent text. |
