# OPM — Sheet Extraction (draft for review)

Status: draft, 2026-12-11. Expanded 2026-12-16 with SD4 to SD6 for the round 2 lesson design
(the canvas "HabitCrafts Lessons and Daily Practice"). It feeds plan
`docs/plans/2026-12-11-onboarding.md`. Mark reviews it in draw.io before the plan is final. SD4
to SD6 also carry three rulings of `docs/plans/2026-12-16-lessons-and-learning-tree.md`
(plan 2026-12-16, D5, D8 and D12). Each cites its plan date where it applies. SD7 was added on
2027-01-01 for the upload flow: the unread page, the draft and the retake
(`docs/plans/2027-01-01-sheet-upload-flow.md`).

Upload is still off in the app. It turns on only after the final extraction test passes (plan
2027-01-01, PIN-4).

`firebase/sheet_functions/config.js` is the source of the page cap (`PAGE_CAP`) and the monthly
limit of sheet reads (`MONTHLY_EXTRACTION_CAP`).

A learner adds a study sheet in the app. A server function reads it, the learner checks what it
found, and the items join the course. This model builds on
[opm-lesson-extraction.md](opm-lesson-extraction.md) (SD Content Extracting, SD3 Structured
Sources, SD5 Planning) and [opm-goals.md](opm-goals.md) (SD1 Starter Tree Building, SD2 Live
Syncing). Where a thing is the same, the name is the same.

Scope ruling (2026-12-11): Japanese only for now. The taxonomy (SD2) keeps a general layer so a
later subject adds its own kinds under it. Each skill belongs to one subject, and only Japanese
is vetted. A sheet in another subject still uploads, and waits for its subject (plan 2026-12-26,
PIN-13).

Regenerate the diagram after an edit to the generator:

```
node docs/opm-sheet-extraction.gen.js
```

The `.gen.js` file is the source. An edit made in draw.io must be copied back into it, or the
next run undoes it. This file is separate from `opm-lesson-extraction`, because
`pipeline/jp/tests/test_opm_sync.py` ties that file's process boxes to `STAGE_IO`. The same test
ties this file to its generator: each OPD page has its section here, every bold name in a section
is drawn on its page, every drawn process is named in bold in its section, and the open questions
match the drawn Open boxes.

Colour key: a blue process is an AI model call (server only). A grey process is our own code. An
orange process is the learner. An orange dashed arrow is an asynchronous hop: the next process
starts from the object alone and can retry from it.

## SD — Sheet Adding

- **Learner** handles **Sheet Capturing** and **Sample Picking**.
- **Sheet Capturing** requires **Study Sheet** (a photo, a picture file or a PDF). A file in another
  format never uploads (plan 2027-01-01, PIN-14). The learner crops each picture before the upload,
  and a PDF skips the crop.
- **Sheet Capturing** invokes **Sheet Uploading**.
- **Sheet Uploading** yields **Sheet File** (Storage `users/{uid}/sheets/{sheetId}/`) and
  **Sheet Job** (`users/{uid}/jp_sheet_jobs/{sheetId}`) at state *queued*.
- **Sheet Job** can be *queued*, *reading*, *needs review*, *added*, *failed* or *over the
  limit*.
- **Sheet Job** creation invokes **Cost Guarding** on the server.
- **Cost Guarding** affects **Usage Ledger** (`users/{uid}/jp_usage/{yyyy-mm}`). It checks the App
  Check token, pages a day, uploads a day and the monthly limit of sheet reads
  (`MONTHLY_EXTRACTION_CAP` in `firebase/sheet_functions/config.js`).
- **Cost Guarding** invokes **Sheet Extracting** when the account is under the limit. Otherwise
  **Sheet Job** changes to *over the limit*.
- **Sheet Extracting** requires **Sheet File**, yields **Found Items** and affects **Sheet Job**
  (stage, progress). SD1 zooms into it.
- **Learner** handles **Item Reviewing**, which consumes **Found Items** and requires **Sheet File**
  for the page pictures. The learner fixes a line, removes a line, retakes a page the app did not
  read, or taps Looks right. SD7 zooms into it.
- **Item Reviewing** invokes **Item Adding** on Looks right.
- **Item Adding** yields **Learner Items** (`users/{uid}/jp_items/{itemId}`), private to the
  account, synced live to phone and web (opm-goals SD2).
- **Sample Picking** consumes **Sample Sheets** (`samples/jp/{sampleId}`, read-only) and yields
  **Learner Items** with provenance *sample*.
- **Catalog Merging** requires **Learner Items**, **Starter Course** (hiragana, katakana) and
  **Course** (optional: a new account has none). It yields **Lesson Catalog**.
- **Starter Tree Building** (opm-goals SD1) and **Planning** (lesson extraction SD5, #322) require
  **Lesson Catalog**.
- **Item Reviewing** invokes **Goal Linking** on Looks right. SD5 zooms into it.
- **Lesson Building** requires **Lesson Catalog** and yields **Lessons**. SD4 zooms into it.
- **Daily Choosing** requires **Lessons**. SD6 zooms into it.

Rule: no item reaches the catalog before the learner taps Looks right. A failed or over-the-limit
job keeps the Sheet File and offers Try again. The learner can leave the screen while the job runs.

## SD1 — Sheet Extracting (in-zoom)

All on the server. Each stage writes its output to the job, so a retry starts from the last good
stage (the asynchrony rule of opm-lesson-extraction).

- **Page Rendering** consumes **Sheet File** and yields **Rendered Pages** (a page image per page,
  up to the page cap, and the PDF text layer when there is one). The page cap is `PAGE_CAP` in
  `firebase/sheet_functions/config.js`.
- **Page Rendering** yields **Unread Pages** for a file it cannot open: the real page number, the
  reason (damaged or too large) and the source. The other pages go on (plan 2027-01-01, PIN-39).
- **Sheet Classifying** requires **Rendered Pages** and **LLM Engine**, and yields **Sheet
  Profile** (subject, shape, script, level guess, topic, confidence).
- **Sheet Profile** can be *Japanese*, *not Japanese* or *unclear*.
- **Sheet Classifying** affects **Sheet Job**: a sheet in any subject goes on to **Transcribing**.
  A *not Japanese* sheet waits for its subject, and its Little tree shows
  "Not yet available for this subject" with a Request button (plan 2026-12-26, PIN-13).
- **Transcribing** requires **Sheet Profile**, **LLM Engine** and **OCR Engine**, and yields
  **Canonical Page** (text blocks in reading order, tables as cells, furigana beside its word,
  page and box per block, an agreement flag).
- **Transcribing** yields **Unread Pages** for a page the model cannot read: the page number and the
  reason (blurry, too small or unclear). It writes nothing else for that page, because the app never
  guesses (plan 2027-01-01, PIN-39).
- **Romaji Converting** runs only when the script is romaji. It affects **Canonical Page**.
- **Item Mining** requires **Canonical Page**, **Extraction Spec** and **LLM Engine**, and yields
  **Raw Items**. The sheet's shape picks the prompt. It uses the lean contract (see the extraction
  test below): it copies what the page prints and invents nothing, except a picture-only cue,
  which the model writes and marks for review (plan 2026-12-16 sheet-upload-and-extraction, D17).
- **Raw Items** are the lean records of the sheet. The module docstring of `pipeline/jp/lean.py`
  defines their fields and the values each may take, and it is the only place that lists them.
  This bullet names none, so the two never drift apart.
- **Item Typing** consumes **Raw Items**, requires **Item Taxonomy**, and yields **Typed Items**.
- **Validating** (no model) requires **Typed Items**, **Course + Learner Items** and **Conjugation
  Engine**, and yields **Validation Result** (pass, fix or drop per item, with the reason).
- **Assembling** consumes **Validation Result** and yields **Found Items** at *needs review*. It
  changes **Sheet Job** to *needs review*.
- **Assembling** requires **Unread Pages**, and lists them beside the items. A sheet with no readable
  page also changes to *needs review*, so the learner can retake a page (plan 2027-01-01, PIN-35).

Rule: OCR narrows the review, it never replaces it. Every item names its part of the page, and each
part has one box, so the review screen shows the page picture with the items under it (plan
2027-01-01, PIN-5). A sheet past the page cap is cut to the cap, and the learner is told.

## SD2 — Item Taxonomy

- **Subject** consists of **Material**. **Material** consists of **Item**. **Skill** groups
  **Item**. **Goal** consists of **Skill**.
- **Item** exhibits kind, surface, reading, meaning, examples, key, marked cells, level, uses,
  topic, source, confidence, provenance and formats.
- General kinds: **Term**, **Pattern**, **Table**, **Paradigm**, **Symbol**.
- Japanese kinds, each under one general kind:
  - Term: **Vocabulary**, **Counter**
  - Pattern: **Grammar Point**, **Particle**, **Phrase** (new: a set line, or a frame with a ○○
    slot, from travel and phrase sheets)
  - Table: **Verb Pair**, **Reference Table**
  - Paradigm: **Conjugation**
  - Symbol: **Kana** (new, the starter course), **Kanji** (waits until the course has kanji)
- **Format Picking** (plain code) requires **Item** and yields **Formats**.
- **Sheet Skill Making** requires **Item** and yields **Sheet Skill**: one skill per sheet theme,
  named after the upload's title and shared by all its pages. Inside it, words and kanji group
  under Vocabulary, and patterns, sentences and table rows group under Grammar (plan 2026-12-26,
  PIN-3).
- A **Skill** is a core skill, a small goal or a sheet skill, and holds items of one subject only
  (plan 2026-12-26, PIN-13).

Rule: the app reads the general kind for layout and goals, and the Japanese kind for cards.

## SD4 — Lesson Building (in-zoom)

All in our own code. It reads the AI sort that SD5 saved at goal linking.

- **Skill Mapping** requires **Learner Items**, **Core Skills** and **Skill Sort** (SD5), and
  yields **Skill Links**. It reads two rules:
  - The Big tree keeps its fixed core skills: Words, Kanji, Grammar, Listening and
    Conversation. An item joins one by its kind: a word to Words, a kanji to Kanji, a grammar
    pattern, sentence or table row to Grammar (plan 2026-12-26, PIN-18).
  - The Little tree reads the AI sort saved at goal linking: an item joins the small goal the
    sort named. An item the sort put under no small goal joins the sheet skill, and a failed or
    slow sort puts every item there. Only a Japanese sheet is sorted (plan 2026-12-26, PIN-3,
    PIN-13).
- **Skill Mapping** invokes **Sheet Skill Making** (SD2) for an item with no small goal. A course
  item joins the small goal that lists its catalog id, the first in goal order if two list it
  (plan 2026-12-26, D3). A course item that matches no small goal joins no sheet skill and does not vote (plan 2026-12-26, D3).
- **Lesson Splitting** requires **Skill Links** and **Time Budget**, and yields **Lessons**
  (`users/{uid}/jp_lessons/{lessonId}`): the sheet, the skill, the order, the items, the minutes
  and the type. A lesson takes 10 to 15 minutes, in the sheet's order. A lesson takes the skill
  most of its items share. A tie goes to the tied skill that comes first in the lesson's item
  order, and the sheet skill votes like any skill (plan 2026-12-26, D2).
- **Lessons** exhibit a lesson pill on the tree. The pill fills by its items' Learning ticks
  (plan 2026-12-16, D5).
- **Lesson Splitting** invokes **Audio Rendering** once the lessons are saved.
- **Audio Rendering** requires **Cast** and **Azure Speech**, and yields **Audio Files**, one per
  item and example, with a slow copy. It retries from the job.
- **Try Building** runs on the device at lesson start. It requires **Lessons**, **Audio Files** and
  **Conjugation Engine**, and yields **Tries**: a new card, pick, hear and pick, build with tiles,
  fill the key, say, pick the reading (a kanji picks its reading in place of say), pick the
  correction, pick the marked cell, role-play (a line with a speaker), and a rule card for each
  pattern. Tiles are the example split at its spaces, kana come from the braces, romaji from the
  kana, and choices from the same lesson's items and the key's particle set.
- **Try Building** uses the sheet's own picture for an item when the sheet has one. With none,
  the new card shows the word large and hear and pick shows English choices. Generated pictures
  wait for plan 2 (plan 2026-12-16, D8).
- **Learner** handles **Lesson Running**, which consumes **Tries** and yields **Lesson Run**.
- **Lesson Run** can be *first run* or *repeat*.
- **Lesson Running** invokes **Tick Judging** for each answer.
- **Tick Judging** requires **Lesson Run** and affects **Study Record**. On a first run, a right
  answer without help earns a tick, once per format per day. A repeat earns nothing.
- **Tick Judging** affects **Tree Panel** after each answer: the live tree with the lesson pill,
  the session's items and the newest gains. On a wide screen the tree panel sits beside the
  session. On a phone a tree button opens it as a sheet. The breakpoint lives in code
  (plan 2026-12-16, D12).

Rules: a lesson moves an item from Not met into Learning. Nothing in a lesson counts toward
Mastered. Opening the rule card during a try is help, so that try earns no tick. A misses-round
answer, right without help after a miss the same day, earns the tick. A lesson pill fills by its
items' Learning ticks, and a skill pill by its grown items (plan 2026-12-16, D5). Grown means
Young tree or further, in the stage names `stageName()` returns (plan 2026-12-30, PIN-8). A
skill's lessons sit inside it on the Little tree (plan 2026-12-26, PIN-20).

## SD5 — Goal Linking (in-zoom)

- **Learner** handles **Goal Connecting** after Looks right: a skill, a big goal, or Not now. It
  requires **Found Items** and **Small Goals**, and yields **Sheet Link**
  (`users/{uid}/jp_materials/{id}`, field `goalIds`).
- **Goal Connecting** invokes **Tool Matching** when a goal is picked.
- **Tool Matching** yields **Tool Links**: a goal tool to a sheet item, by kana and then by
  meaning.
- **Tool Matching** invokes **Skill Sorting** on Link, for a Japanese sheet only (plan 2026-12-26,
  PIN-13).
- **Skill Sorting** (an AI model call) requires **Found Items** and **Small Goals**, and yields
  **Skill Sort** (field `skillOf`, beside `goalIds`): a small goal for each item, or none. An
  item with none goes to the sheet skill (SD2). A failed or slow sort puts every item in the
  sheet skill, so a link never fails (plan 2026-12-26, PIN-3).
- **Gap Finding** requires **Small Goals** and **Sheet Link**, and yields **Gaps**: a small goal
  with no sheet, and a tool that matches no item.
- **Learner** handles **Gap Filling**, which consumes **Gaps**: add a sheet (Sheet Capturing), or
  make a lesson.
- **Gap Filling** invokes **Lesson Making** on Make a lesson.
- **Lesson Making** (an AI model call) yields **Made Sheet**: a short sheet for the gap's tools,
  in the lean records. It goes to **Item Reviewing** like an upload.

Rules: a goal with no sheet shows as a gap, never as an error. A goal item on no sheet becomes a
lesson and starts the Learning pathway. It never goes straight to practice.

## SD6 — Daily Choosing (in-zoom)

- **Practice Planning** requires **Study Record** and **Lessons**, and yields **Daily Practice**:
  mostly old items, new items only from unfinished lessons of the last 14 days. It aims at 12
  minutes and stops at 15. It is the only place for surprise checks.
- **Lesson Suggesting** requires **Lessons** and **Small Goals**, and yields **Daily Suggestion**:
  one unfinished lesson of the active skill nearest its due day, newest sheet first. A gap
  suggests a sheet instead.
- **Encouraging** requires **Study Record** and yields **Nudge**: new items met today against 8.
- **Learner** handles **Today Choosing**, which requires **Daily Practice** and **Daily
  Suggestion**, and yields **Home**: both cards, in any order.

Rules: daily practice sits on the Mastery pathway, a lesson on the Learning pathway. 8 new items a
day is a floor for encouragement only: never a cap, never a hard floor.

## SD7 — Item Reviewing (in-zoom)

The learner checks one page at a time. A page the app did not read costs one retake, not the whole
sheet. The screens and their texts are in
[lessons-and-learning-tree.md](design/lessons-and-learning-tree.md), section "Adding a sheet: the
flow".

- **Learner** handles **Page Checking**, which requires **Found Items** and **Sheet File**. The
  learner sees the page's picture with its items under it: Fix, Remove, and Check this pair. For a
  page read again, the picture comes from **Retake File** (plan 2027-01-01, PIN-31).
- **Page Checking** affects **Draft** (Storage `users/{uid}/sheets/{sheetId}/draft.json`): each fix
  is saved there, private to the account. The draft survives a retake and an app close (plan
  2027-01-01, PIN-25).
- **Learner** handles **Failed Page Choosing**, which requires **Unread Pages** (the page, its reason
  and its source). The three choices are a new photo, another file, or Leave page out (plan
  2027-01-01, PIN-13).
- **Failed Page Choosing** affects **Draft** when the learner leaves the page out.
- **Failed Page Choosing** yields **Retake File** (Storage, under `retakes/` in the sheet folder) for
  a new photo or another file, and invokes **Retake Guarding** on the server. A picked picture is
  cropped first, and a PDF is not (plan 2027-01-01, PIN-13).
- **Retake Guarding** requires **Retake File** and **Unread Pages**, and affects **Retake Count**
  (`users/{uid}/jp_usage/sheet-{sheetId}`), which no client writes. It checks the file and the page
  number, and reserves a try. A sheet gets 2 free retakes, outside the monthly limit (plan
  2027-01-01, PIN-6).
- **Retake Guarding** invokes **Page Rereading** when a try is left.
- **Page Rereading** (an AI model call) requires **Retake File** and **LLM Engine**, and yields
  **Page Result**: one file for the one page, with its real page number (plan 2027-01-01, PIN-26).
  It leaves the other pages as they are.
- **Page Rereading** affects **Retake Count**. A retake counts once the model answers, also when the
  page is still not readable. Then no result is saved, and the count keeps the new reason and source.
  A call with no answer gives the try back (plan 2027-01-01, PIN-36). After 5 such calls for one
  sheet in a day, **Retake Guarding** refuses more until the next day (plan 2027-01-01, A9).
- **Page Rereading** invokes **Page Merging** when the page is readable.
- **Page Merging** requires **Page Result**. It affects **Found Items**, because the new items join at
  the end, and **Unread Pages**, because the page leaves the list. It keeps every fix in the draft.
- **Learner** handles **Sheet Saving** with Looks right. It consumes **Found Items** and **Draft**, and
  requires **Retake Count**: it is off while the app reads a page again.
- **Sheet Saving** invokes **Item Adding** and **Goal Linking**.

Rules: the app never guesses at a page it did not read. Looks right works while an unread page
remains, and it is off while no page is readable (plan 2027-01-01, PIN-35). After Looks right the
sheet closes, and a page left out needs a new sheet upload (plan 2027-01-01, PIN-9).

## Extraction test, 2026-12-16

Eight pages, one call per page per contract, Claude Sonnet 5.5 through OpenRouter. The scripts
and outputs sit outside the repo (the scratchpad), like the lab's data.

Pages: the Langoal L7 word list, three 第7課 slides (a pattern, verb pairs, a fill-in exercise),
the counter table, the restaurant phrase page, a verb group page, and the verb pair chart.

| Contract | What the model writes | Cost, 8 pages | Output tokens | Failures |
| --- | --- | --- | --- | --- |
| Full | items, examples with tile objects, confusable choices, scenes, a flag per table cell | $0.28 | 22,940 | the table twice, past a 6,000 token limit |
| Simple | items, examples with braces, patterns, tables | $0.15 | 10,472 | none |
| Lean | Simple, plus spaces between phrases, a speaker, a pattern key, marked table cells | $0.15 | 10,382 | none |

Findings:

1. **Tiles.** Full tiles joined back to the sentence in 33 of 33 examples. Code tiles from a
   tokenizer (janome) matched only 14 of 33: it splits kana-only words such as たなか and
   にほんご, and beginner sheets are mostly kana. Lean tiles matched Full in 21 of 27. The 6
   differences are judgment calls, such as なんめい | さまですか. Code also splits at 、.
2. **Readings.** Every Simple and Lean example left no kanji unread (33 of 33).
3. **Table.** Lean marked cells matched the counter rule in 143 of 143 cells. Full flags matched
   142 of 143. Full needed 7,300 output tokens for one table.
4. **Choices.** Most Full confusables were particle or verb swaps, which code can make from the
   key and the sheet's own verbs. Three were prose and unusable as choices.
5. **Speakers.** Lean marked staff and you on the restaurant page. Simple did not.

Ruling proposed: use the Lean contract. Code builds tiles, kana, romaji, choices and table tries.
The model writes no tile objects, no choices and no per-cell flags.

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
| Q2 | SD | The daily limits: pages a day, uploads a day. |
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
| Q13 | SD4 | Lesson Splitting by the time budget only, or also at the sheet's own section breaks? |
| Q14 | SD4 | Audio Rendering on the server after Looks right, or on the device at first play? |
| Q15 | SD4 | The Cast voices, and the cost bar for Azure text to speech. |
| Q16 | SD5 | Does Lesson Making ship in the first release, or does a gap only ask for a sheet? |
| Q17 | SD5 | Tool Matching: by kana only, or by meaning too, with the learner confirming? |
| Q18 | SD6 | Does a finished practice raise the lesson card, or keep both cards equal? |
| Q19 | SD6 | Is the nudge daily, or a weekly count? |

Q20 (Skill Mapping in code only, or an AI model call) is answered: the AI sort runs at goal
linking (plan 2026-12-26, PIN-3).
