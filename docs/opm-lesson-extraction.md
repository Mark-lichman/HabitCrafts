# OPM: Content Extracting → Language Lesson Extracting

Seven OPDs in `opm-lesson-extraction.drawio` (page tabs at the bottom of draw.io):

- **SD — Content Extracting**: the general framework. Any document in, classified, routed to a kind-specific extractor.
- **SD1 — Language Lesson Extracting**: the in-zoom, entered once SD has classified the document as a *language lesson*. Carries the types from `pipeline/extraction_schemas.py`.
- **SD2 — Evaluating & Optimizing**: one metric set per optimizable module, and the DSPy compile loop.
- **SD3 — Structured Sources**: Normalizing split by source shape (table, sheet, image), and the
  tutor path where grammar points are given, not mined. Added 2026-10-23 after five real sources.
- **SD4 — Kanji Versions and Answer Checking**: a kanji twin for every Japanese field, the
  independent judge pass, and the checks the app runs on typed and spoken answers. Added 2026-10-25.
- **SD5 — Studying**: the app side. Lessons enter a daily review queue, the learner answers one
  card at a time, and every answer is graded, scheduled and judged for mastery. A card links to
  its lesson, a spoken answer is scored by Azure, and a Discuss mark keeps an item for the tutor.
  A lesson ends on What Grew, which shows how the lesson's skill and goal grew.
- **SD6 — Mastery Judging**: the in-zoom of the Learning and Mastery rule: four states (new,
  learning, waiting, mastered), what counts toward Mastered, what counts for nothing, the modes
  (type it, see it, say it) and the sentence rotation. Updated 2026-11-07 (plan 2026-11-06,
  PIN-8), redrawn 2026-12-06 to the Learning and Mastery rule (plan 2026-11-30, Task 33).

The OPL sentences below are the spec — edit these. The diagram is generated from
`opm-lesson-extraction.gen.js`; regenerate rather than hand-editing coordinates if the model changes.
`pipeline/jp/tests/test_opm_sync.py` keeps the three in step (plan 2026-10-24, PIN-12): every
`STAGE_IO` stage has a process box and an OPL sentence below, and every process box names a
`STAGE_IO` stage.

## The asynchrony rule

Every stage boundary is a queue hop, drawn as an **orange dashed invocation link**. Two stages
share nothing but the output object between them:

- A stage reads exactly one input object and writes exactly one output object. No stage reaches
  back into a previous stage's internals.
- The output object is the whole contract. If it round-trips through JSON and still means the
  same thing, the boundary is real.
- Any stage can therefore run on its own worker, be retried from its input, or sit in a queue for
  hours (Reviewing does exactly that).
- Fan-out stages run concurrently and the next stage joins on all of them.

## SD — Content Extracting

Stages, each as input → output:

1. **Ingesting** — Source Document → Raw Asset. Fetch once, store immutably, hash it.
2. **Normalizing** — Raw Asset → Canonical Text. Decode, strip layout, keep a structure map of
   headings, spans and page/time offsets.
3. **Classifying** — Canonical Text → Content Classification. DSPy module; instruments are
   Classifier Spec and LLM Engine.
4. **Routing** — Content Classification → Extraction Route. Confidence gate, then enqueue.
5. **Habit Lesson Extracting / Language Lesson Extracting / Article Extracting** — Extraction Route
   + Canonical Text → Lesson Bundle. Exactly one runs per document. The language one is in-zoomed in SD1.
6. **Publishing** — approved Lesson Bundle → Firestore. Idempotent write keyed on runId.
7. **Triaging** — low-confidence Content Classification → corrected Content Classification. Coach is
   the agent; this is a human branch, not an error path.

OPL sentences:

1. **Content Extracting** zooms into **Ingesting**, **Normalizing**, **Classifying**, **Routing**, a
   kind-specific **Extracting**, and **Publishing**.
2. **Content Extracting** requires **Work Queue**; every subprocess pair is joined by an
   asynchronous invocation over it.
3. **Ingesting** consumes **Source Document** and yields **Raw Asset**. **Ingesting** invokes **Normalizing**.
4. **Normalizing** consumes **Raw Asset** and yields **Canonical Text**. **Normalizing** invokes **Classifying**.
5. **Classifying** requires **Classifier Spec** and **LLM Engine**, consumes **Canonical Text**, and
   yields **Content Classification**. **Classifying** invokes **Routing**.
6. **Content Classification** exhibits *docKind*, *confidence*, *targetLanguage*, and *cefrGuess*.
7. **Routing** consumes **Content Classification** and yields **Extraction Route**. **Routing** invokes
   exactly one of **Habit Lesson Extracting**, **Language Lesson Extracting**, or **Article Extracting**.
8. **Triaging** requires **Coach** as its agent, consumes a low-confidence **Content Classification**,
   and affects it.
9. **Language Lesson Extracting** consumes **Extraction Route** and **Canonical Text** and yields
   **Lesson Bundle**. It invokes **Publishing**.
10. **Lesson Bundle** can be **needs review**, **approved**, or **rejected**.
11. **Publishing** consumes an **approved Lesson Bundle** and yields records in **Firestore**.
12. **Extraction Job** can be **queued**, **running**, **needs review**, **published**, or **failed**.
    Every subprocess affects **Extraction Job**.
13. A **failed Extraction Job** whose retries are exhausted is consumed into the **Dead-letter Queue**.

## SD1 — Language Lesson Extracting

Entered with the document already classified as a language lesson. Stages as input → output:

1. **Segmenting** — Canonical Text → Sentence Unit[]. Sentence split, tokenise, lemma + POS, L1 gloss,
   keep char spans (and audio spans when the source was a transcript).
2. **Mining** — Sentence Unit[] → Vocab Item[] + Grammar Point[]. DSPy module. Each item cites the
   sentence it came from.
3. **Scoping** — Vocab Item[] + Grammar Point[] → Lesson Scope. Picks *one* teachable unit against
   Curriculum Spec and Learner Profile, and sets the item budget.
4. **Drafting** — Lesson Scope + Sentence Unit[] → Lesson Draft. Explanation prose, L1 contrast note,
   worked examples.
5. **Sentence Item Generating** — Lesson Scope + Sentence Unit[] → Sentence Practice Item[].
   Kinds: cloze, translate, reorder, dictation.
6. **Grammar Item Generating** — Lesson Scope + Grammar Point → Grammar Practice Item[].
   Kinds: transform, contrast pair, error correction.
7. **Validating** — Practice Item[] → Validation Result. Deterministic, no LLM: single correct answer,
   no answer leakage in the prompt, no distractor that is also correct, lemmas within the known set,
   length bounds.
8. **Evaluating** — Lesson Draft + Practice Item[] → Eval Report. Gold set plus LLM judge.
9. **Assembling** — Lesson Draft + Practice Item[] + Validation Result + Eval Report → Lesson Bundle.
   Gate: everything passes or the bundle is not built.
10. **Reviewing** — Lesson Bundle → approved or rejected Lesson Bundle + Review Note. Coach is the agent.
11. **Publishing** — approved Lesson Bundle → Firestore.
12. **Optimizing** — Eval Report + Attempt Record[] → updated Extraction Spec. Offline DSPy compile,
    on its own clock.

OPL sentences:

1. **Language Lesson Extracting** zooms into **Segmenting**, **Mining**, **Scoping**, **Drafting**,
   **Sentence Item Generating**, **Grammar Item Generating**, **Validating**, **Evaluating**,
   **Assembling**, **Reviewing**, and **Publishing**.
2. **Language Lesson Extracting** requires **LLM Engine**.
3. **Segmenting** consumes **Canonical Text** and yields **Sentence Unit**. **Segmenting** invokes **Mining**.
4. **Sentence Unit** exhibits *id*, *text*, *charSpan*, *audioSpan*, *tokens*, *lemma+POS*, and *L1 gloss*.
5. **Mining** requires **Extraction Spec**, consumes **Sentence Unit**, and yields **Vocab Item** and
   **Grammar Point**. **Mining** invokes **Scoping**.
6. **Vocab Item** exhibits *lemma*, *pos*, *gloss*, *frequencyRank*, and *exampleSentenceId*.
7. **Grammar Point** exhibits *patternId*, *construction*, *cefr*, *L1 contrast note*, and *exampleSentenceId*.
8. **Scoping** requires **Curriculum Spec** and **Learner Profile**, consumes **Vocab Item** and
   **Grammar Point**, and yields **Lesson Scope**.
9. **Lesson Scope** exhibits *targetGrammarPointId*, *targetLexis*, *cefr*, *prerequisiteIds*, and *itemBudget*.
10. **Scoping** invokes **Drafting**, **Sentence Item Generating**, and **Grammar Item Generating**
    concurrently.
11. **Drafting** consumes **Lesson Scope** and yields **Lesson Draft**.
12. **Sentence Item Generating** requires **Extraction Spec** and **Sentence Unit**, consumes
    **Lesson Scope**, and yields **Sentence Practice Item**.
13. **Sentence Practice Item** exhibits *kind*, *prompt*, *answer*, *acceptedVariants*, *distractors*,
    *hint*, and *sourceSentenceId*. *kind* can be **cloze**, **translate**, **reorder**, or **dictation**.
14. **Grammar Item Generating** consumes **Lesson Scope** and yields **Grammar Practice Item**.
15. **Grammar Practice Item** exhibits *kind*, *prompt*, *answer*, *ruleRef*, *distractors*, and *hint*.
    *kind* can be **transform**, **contrast pair**, or **error correction**.
16. **Validating** consumes **Sentence Practice Item** and **Grammar Practice Item** and yields
    **Validation Result**. **Validating** requires no LLM.
17. **Evaluating** requires **Eval Set**, consumes **Lesson Draft**, **Sentence Practice Item**, and
    **Grammar Practice Item**, and yields **Eval Report**.
18. **Validating** and **Evaluating** run concurrently and both invoke **Assembling**.
19. **Assembling** consumes **Lesson Draft**, the practice items, **Validation Result**, and
    **Eval Report**, and yields **Lesson Bundle** in state **needs review**.
20. **Reviewing** requires **Coach** as its agent, consumes the **needs review Lesson Bundle**, changes
    it to **approved** or **rejected**, and yields **Review Note**.
21. **Publishing** consumes the **approved Lesson Bundle** and yields records in **Firestore**.
22. **Attempt Record** exhibits *itemId*, *correct*, *latency*, *learnerId*, and *attemptedAt*, and is
    produced by learners working through published items.
23. **Optimizing** consumes **Eval Report** and **Attempt Record** and affects **Extraction Spec**.

## SD3 — Structured Sources

Five real sources ran through SD on 2026-10-23 (`pipeline/jp/s01..s05`). Only one of the five was
prose. The rest were a picture of a table, a vector table, a scanned page, and a tutor's
spreadsheet. SD's single Normalizing step to Canonical Text loses what matters in each.

OPL sentences:

1. **Source Document** exhibits *shape*, which can be **text**, **picture table**, **image**, or **sheet**.
2. **Normalizing (picture table)** consumes **Raw Asset** and yields **Canonical Table**. It samples
   each cell's fill from the rendered page, because the fill is data (sound change, special reading).
3. **Normalizing (sheet)** consumes **Raw Asset** and yields **Canonical Table**, with merged cells
   filled, hyperlink targets kept, and each formula kept beside its cached value.
4. **Transcribing** requires **LLM Engine** and **OCR Engine**, consumes an **image** **Raw Asset**,
   and yields **Canonical Table**. Its output is always **needs review**: OCR narrows the review,
   it never replaces it.
5. **Table Extracting** consumes **Canonical Table** and yields **Reference Item**, **Verb Pair**,
   and **Paradigm Cell**.
6. **Curriculum Importing** requires **Tutor** as its agent, consumes **Canonical Table**, and yields
   **Curriculum Spec**, **Grammar Point**, and **External Resource**. **Mining** does not run on a
   tutor's source: the tutor already did that work.
7. **Grammar Point** exhibits *provenance*, which can be **mined** or **tutor**, and *requires forms*,
   the verb forms the pattern needs.
8. **Conjugation Engine** is plain code. **Paradigm Cell** is its gold set: the engine must
   reproduce every tutor cell before it generates a drill item.
9. **Validating (cross-source)** consumes the items of several bundles. Two sources that cover the
   same fact must agree (verb pairs, counter readings in example sentences).
10. **Lesson Bundle** can also be **blocked**: written, so a reviewer sees why, but not approvable.
11. **Cataloging** consumes every **Lesson Bundle**, the drafts, **Corrections**, and the vocabulary
    file (`jp_lessons.json`), requires **Use Taxonomy**, and yields **Catalog Entry**. It runs at
    extraction time, before **Publishing**, so content is typed once.
12. **Catalog Entry** exhibits *type*, which can be **grammar point**, **particle**, **reference table**,
    **verb pair**, **conjugation**, **vocabulary**, or **data file**. The type of an item comes from the
    extractor that made it, so it is deterministic. A **data file** entry's type comes from the catalog
    build, and it exhibits *role*, *origin*, and *counts*, computed from the file at build time.
13. **Catalog Entry** also exhibits *uses* (what the item is for: asking advice, stating a plan,
    showing regret...), *lesson*, *from* (the data files it came from), *search text*, and
    *open target*. Uses are an LM judgment kept as reviewable data (`pipeline/jp/uses.json`), not
    computed at run time.
14. **Publishing (app)** consumes the approved **Lesson Bundle**, **Catalog Entry**, and **Corrections**,
    and yields the **App Lesson File**. A correction whose *from* no longer matches fails the publish.
15. **Finding** requires **Learner** as its agent, consumes **App Lesson File** and **Query**, and
    yields **Result List**. Text search wins, then the selected use, then type order. It runs in
    the app and needs no LM.

## SD4 — Kanji Versions and Answer Checking

Every grammar sentence gets a kanji version, shown only behind the 漢字 toggle: hiragana stays the
default display. The app checks typed and spoken answers itself, and never marks a correct answer
wrong.

OPL sentences:

1. **Kanji Drafting** requires **LLM Engine**, consumes **Grammar Draft**, and yields **Kanji Version**:
   a `_ruby` twin beside every Japanese field (example, prompt, answer, each accepted answer, each
   option). **Kanji Drafting** invokes **Kanji Validating** and **Judging**.
2. **Kanji Version** exhibits *ruby text*, written `漢字{かんじ}` with one bracket per kanji word and
   okurigana outside (`買{か}い物{もの}`).
3. **Kanji Validating** consumes **Kanji Version** and yields **Validation Result**. It requires no LLM:
   replacing every bracket with its reading must give the hiragana text exactly, and a missing twin fails.
4. **Judging** requires **LLM Engine**, consumes **Grammar Draft** and **Kanji Version**, and yields
   **Judge Finding**. The judge is independent of the drafting pass.
5. **Judge Finding** exhibits *verdict*, *fix*, and *applied*. **Publishing (app)** runs only when every
   **Judge Finding** is **applied**.
6. **Answer Checking** requires **Learner** as its agent, consumes **App Lesson File** and **Typed
   Answer**, and yields **Answer Verdict**. The answer is accepted in hiragana, in any accepted form,
   or as its kanji surface. It runs in the app and needs no LM.
7. **Speech Checking** consumes **App Lesson File** and **Transcript**, and yields **Speech Verdict**.
   It runs in the app and needs no LM. Its verdict is practice only and never counts toward
   mastery: a counting spoken answer goes to **Pronunciation Scoring** (SD5; plan 2026-11-06,
   PIN-2).
8. **Speech Verdict** can be **correct**, **close**, or **self-check**. **Close** shows in amber with the
   matching part of the heard text highlighted, then asks for a self-check. A transcript that cannot
   be compared goes to **self-check**, never to wrong.

## SD5 — Studying

The app side, in `lib/components/pages/quiet_room_mastery/`. The published items enter a review
queue once, through the seed. After that, every day has a plan, every answer is graded, and the
schedule and the mastery state follow from the append-only attempt log.

OPL sentences:

1. **Seeding** requires **Learner** as its agent, consumes **Study Item** and **Seed Ticks**, and
   yields **Seed Event**. It runs once per store. A ticked lesson's items and every foundation item
   get a due day spread over 20 days. A particle a Mari lesson teaches follows that lesson.
2. **Seed Event** is not an answer: it writes no attempt and no clear, so no seeded item is
   **mastered** until it earns the rule from real answers.
3. **Planning** requires **Study Record**, consumes **Seed Event**, **Study Attempt**, **SRS State**,
   and **Mastery State**, and yields **Day Plan**. The plan aims at 15 minutes and stops at 20.
   It is daily practice: 10 items, at most 2 new.
4. **Day Plan** can be **new**, **practice**, or **keep**, one part per entry.
5. **Answering** requires **Learner** as its agent, consumes **Day Plan**, and yields **Typed Answer**,
   **Spoken Answer**, and **Hint Use**. Answer Checking (SD4) judges a typed answer, and
   **Pronunciation Scoring** a spoken one. For a due review, the card shown first is the first one
   whose mode has no credit yet (plan 2026-11-06, D19, `nextProbe` in
   `session_widget.dart`). Practice now and a same-day re-ask rotate through the scored cards
   (plan 2026-11-06, ASK-5).
6. **Hint Use** exhibits *English shown* and *hint level*. The English is free in write and
   say. In pick and hear it is help: it earns no tick (SD6). A grammar hint makes a right answer
   hinted.
7. **Pronunciation Scoring** consumes **Spoken Answer** and **Study Item**, and yields
   **Pronunciation Verdict**. Azure Pronunciation Assessment scores the recording by sound against
   the answer's hiragana, through the `scorePronunciation` Cloud Function. It needs the internet.
   The on-device transcript (Speech Checking, SD4) stays on practice that never counts (plan
   2026-11-06, PIN-2).
8. **Pronunciation Verdict** can be **correct**, **close**, **wrong**, or **unverified**. No
   connection, no microphone, or a failed sign-in or call is **unverified**.
9. **Lesson Reviewing** requires **Learner** as its agent, consumes **Day Plan** and **Study Item**,
   and yields **Lesson Review**. "Review the lesson" sits under every unanswered card in the Review
   session and in Practice now (plan 2026-11-06, D21). It opens the target screen for the item's
   kind at the idea (plan 2026-11-06, D20), and Back returns to the same card, unanswered, marked
   "Lesson reviewed". A grammar card's link names the lesson alone (plan 2026-11-06, ASK-1). A
   particle's lesson view never shows its example sentence. Opening a lesson writes no attempt.
10. **Grading** consumes **Answer Verdict**, **Speech Verdict**, **Pronunciation Verdict**, **Hint
    Use**, and **Lesson Review**, and yields **Study Attempt**. A grammar hint, a word tap or a
    lesson review before the answer makes a right answer **hinted**; a review after the answer
    changes nothing.
    Show answer makes it **wrong**. A spoken **correct** is **clear** and a spoken **close** is
    **hinted**. A spoken **unverified** is **unscored**, with no self-mark (plan 2026-11-06, D10),
    and **wrong** after the reveal (plan 2026-11-06, ASK-3). A **Speech Verdict** from the practice
    screen is graded as Say-it.
11. **Study Attempt** can be **clear**, **hinted**, **wrong**, or **unscored**, and exhibits
    *spoken close*: set on a spoken close with no hint and no lesson review first (PIN-10; plan
    2026-11-06, ASK-2). Every attempt is appended to **Study Record**, the source of truth.
12. **Scheduling** consumes **Study Attempt** and the last **SRS State**, and yields **SRS State**. It
    runs FSRS-6 at retention 0.90 with a 90-day cap: clear is Good, hinted is Hard, wrong is Again.
13. **Mastery Judging** requires **Study Item**, consumes **Study Attempt** and the last **Mastery
    State**, and yields **Mastery State**. It is in-zoomed in SD6.
14. **Discuss Marking** requires **Learner** as its agent, consumes **Study Item**, and yields
    **Discuss Mark**. The "Discuss with Mari" toggle sits on every session card and on the item
    page. The list opens from Today, and each row opens its item.
15. **Discuss Mark** exhibits *item* and *note*. It is kept beside the attempt log and carried by
    export and import. No **Grading**, **Scheduling**, **Planning**, or **Mastery Judging** reads
    it, so a mark changes no grade and no schedule. The tutor never needs the app (plan
    2026-11-06, PIN-6).
16. **What Grew** is the lesson end, after a lesson's last answer
    (`lib/quiet_room/lessons/lesson_end_widget.dart`). It reads each lesson item's **Mastery
    State** before the run and after it, and the skill and goal links of the goal tree
    (`lib/quiet_room/goals/`). It shows each item's stage and gains, the lesson pill, and a skill
    and goal block (plan 2026-12-30, PIN-1). The block follows Mark's rulings of 2026-12-31.
    It shows one line per kind of stage move that happened, the lesson's skill as "N of M grown"
    before and after, and the goal's "N of M skills done" count once. A ready line shows when the
    lesson made the skill ready. When no item reached Young tree, the skill's count shows once.
    A "Not grown yet" line shows under it only on a first run where no lesson item is at Young
    tree or further after the run (Mark's ruling of 2026-12-31, #675). When any lesson item is
    grown, only the count shows. A repeat shows no move lines, no "Not grown yet" line and each
    count once. A lesson in no skill shows only the move lines. See your Little tree is the main
    button, with Do it again beside it. The stage names are the ones `stageName()` returns:
    Seed, Sapling, Young tree, Fruit, Full tree. Grown means Young tree or further (plan
    2026-12-30, PIN-3). It writes no attempt, so it moves no grade, schedule or state. The
    design doc `docs/design/lessons-and-learning-tree.md` ("The lesson end") holds the block's
    words and its answers to the seven questions in #675.

## SD6 — Mastery Judging

Mastery is a pure function of the attempt log, rebuilt on demand (`mastery_rule.dart`, the
Learning and Mastery rule of plan 2026-11-30, Task 3). A tick means recall with no help.

OPL sentences:

1. **Mastery Judging** requires **Study Item**, consumes **Study Attempt**, and affects **Mastery
   State**.
2. **Mastery State** can be **new**, **learning**, **waiting**, or **mastered**. A cached status
   this build does not know reads as **learning** (`MasteryStatus.fromName`).
3. **Study Item** exhibits *formats*: pick, hear, say, and write, the formats it has a scored card
   for. Every template names one format (`AttemptTemplate.format` in `attempt.dart`).
4. **Mastery State** changes from **new** to **learning** on the first scored answer. In
   **learning**, a right answer with no help earns one tick in its format, at most one per format
   per local day. **Mastery State** changes from **learning** to **waiting** when every format the
   item has holds its ticks: pick 1, hear 3, say 3, write 3 (`kFormatCreditsNeeded`). A format the
   item does not have is skipped. A miss or a help in **learning** changes nothing.
5. In **waiting**, the item waits for 3 surprise checks (`kChecksToMaster`). A check is a due
   answer inside its window (`kCheckWindows`): 2 to 5 days after Learning ends, then 5 to 12 days
   after check 1, then 12 to 21 days after check 2. A due answer before its window opens is no
   check. **Mastery State** changes from **waiting** to **mastered** on the third right check, so
   no item is **mastered** sooner than 19 days after it left Learning. A missed check changes
   **waiting** to **learning** with no ticks in any format.
6. A missed check on a **mastered** item keeps the label and resets its checks to 0, counted again
   from the miss. 3 new right checks fill them again. No check date is ever shown.
7. A hint, "Look at lesson N", and a reveal earn nothing and are never a miss. Showing the English
   is help in pick and hear and free in write and say. A Say-it attempt, an unscored attempt, a
   seed, and a grade, source or template a later build writes (plan 2026-11-30, D3) count for
   nothing. Early practice earns no tick and is never a check.
8. A spoken close is hinted, so it earns no tick and is no miss. The old two-hinted reset is gone
   with the old rule (PIN-10; plan 2026-11-06, ASK-2).
9. **Study Item** exhibits *modes*: type it, see it, and say it, the modes it has a scored card
   for (#145; plan 2026-11-06, PIN-7). The modes choose the card order only: the fold reads
   formats. Each scored template has one mode (plan 2026-11-06, D18,
   `kTemplateModes` in `mastery_rule.dart`): typed is `fill`, `cloze`, `typed`, and `conjugate`;
   recognition is `choose`, `card`, `transitive`, `intransitive`, and `cell`; spoken is `spoken`
   and the say card, `sayCard`. Only Azure scoring ticks a spoken card (plan 2026-11-06, PIN-2).
   The Say-it template, `say`, has no mode.
10. A sentence rotates (#146; plan 2026-11-06, D11): the next review takes a sentence with no tick
    yet, and moves off a sentence once its right answers fall on `kMoveOnClearDays` different
    days. Practice now and a same-day re-ask rotate through the scored cards; a due review takes
    the mode-first pick (plan 2026-11-06, ASK-5). A particle's drafted sentences ship marked
    unreviewed (plan 2026-11-06, PIN-4).

## Open questions

- ~~**Scoping picks one teachable unit**~~ — answered by the tutor's sheet: a lesson carries 2 to 6
  grammar points (Mari, lessons 26 to 50). One lesson is a set of points, not one point.
- **Level framework** — `GrammarPoint.cefr` is now `level` with a framework prefix. Japanese is
  graded by JLPT (N5 to N1), and CEFR alignment for it is contested.
- **Validating vs Evaluating** — Validating is a hard gate (sentence 19 refuses to assemble). Should a
  low Eval Report score also block, or only flag for the reviewer?
- **Do Vocab Item and Grammar Point deserve their own Firestore collections?** Right now they are
  intermediates that live only inside a run. Promoting them gives cross-lesson reuse and a
  "which lessons teach this pattern?" query, at the cost of a dedupe/merge process.
- **Learner Profile in Scoping** makes every lesson learner-specific, which breaks shared authoring.
  Split into a generic pass (Curriculum Spec only) and a personalisation pass?
- **Reviewing is the only human gate.** At what Eval Report score does it become auto-approve?

## Regenerating the diagram

`node opm-lesson-extraction.gen.js` (in this folder) writes `opm-lesson-extraction.drawio` (all seven pages). Open the file at
https://app.diagrams.net via File > Open From > Device, or drag it onto the canvas. The earlier
single-OPD mermaid version is gone — one picture, one source.

## Schemas

`../pipeline/extraction_schemas.py` is the first-pass typed schema derived from these objects —
one pydantic model per OPM object, plus a `STAGE_IO` map of every stage's inputs and outputs and an
`OPM_NAMES` map from each stage to its name here. `pipeline/jp/stages.py` registers which
`pipeline/jp` module runs which stage; a module that runs no stage is listed as a helper.
Grep it for three markers: `# GUESS:` (I invented a type the OPM does not state), `# DECISION:`
(the OPM was ambiguous and I picked one — these belong back in the diagram), and `# MISSING:`
(no answer exists yet). Running it executes a self-check that the stage graph still composes.

## What SD2 changed

The assessment found one structural problem the first diagram could not show: there was a single
`Evaluating` stage at the end, which can tell you the pipeline is bad but not which module to fix.
DSPy compiles per module, so SD2 gives each optimizable module its own metric set, each tagged
`DET` (plain Python, costs nothing) or `JUDGE` (needs an LM and a rubric).

Write the DET metrics first. They are free and they catch more than the judge will. Every JUDGE
metric is blocked on the `rubric` gap, drawn in red on SD2.

Three things moved out of SD1 and into SD2: `Optimizing`, `Attempt Record`, and the former
`Extraction Spec` — now drawn honestly as **Compiled Program**, which is not a data object but the
DSPy module itself. That was the category error flagged in the assessment.

Process fill now encodes the stage kind from `STAGE_IO`: blue = LM call (gets a signature),
grey = deterministic, orange = human. Red dashed boxes are gaps the schema could not close; each
one corresponds to a `# MISSING` in `extraction_schemas.py`.
