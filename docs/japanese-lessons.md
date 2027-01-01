# Japanese lessons

What the Japanese study build ships, which data files feed it, and what not to trust about them.
Source files live outside the repo: the PDFs and the scanned image under
`C:/Users/markl/Desktop/Japanese` (Minna no Nihongo course material, Langoal word lists,
`number.pdf`, Mari's Canva table and the textbook page), and Mari's sheet as an exported .xlsx whose
path you pass to `s04` and `s05`.

Companion: `docs/standards.md` says how code here is written. `docs/opm-lesson-extraction.md`
models the pipeline stage by stage. This file says how the lesson data got here.

## What is new

- **One app shell:** every Japanese study screen sits under the bar of Today, Goals, Library,
  Progress and You. The old Japanese home is gone, and Welcome back now shows on Today's card.
  Most study tasks take at most 2 taps from Today.
- **One lesson page per sheet lesson:** a lesson row in Library's Lessons, a lesson on a goal's
  Little tree and Today's All parts all open the same page. It holds Start lesson and the parts Grammar,
  Words, Speak this lesson and Review these, walked as a path with a Next after each part.
- **Search in Library, tools on Today:** the Search chip finds a word, a pattern or a topic.
  Today's tools row holds the three drills and the Discuss with Mari list.
- **Library > Lessons manages your sheets:** Add a sheet always sits at the top. Each sheet
  shows its source file and the day you added it, such as "number.pdf · today", then its
  lessons, its Studied switch and a menu. When two or more shown pages come from one upload,
  each page header ends with its place, such as "number.pdf · today · page 2". The page links
  to the Goals tab.
- **Discuss with Mari everywhere you meet an item:** the toggle shows on lesson session cards,
  on search rows and on the lesson page's item rows.
- **One place for each thing:** the Study record opens only from Progress. Devices and Sign out
  live only on You.
- **A one-screen start:** after sign-up, one question, What will you study?, leads straight
  to the first practice session. Every learner string counts ticks.
- **Tree words explained:** each tree term on Today has an "i" that opens How your tree grows.
- **One tree page:** the old tree pages are gone. Every link to them opens the main goal's
  Little tree, or the Goals tab with no goal. The one exception is the lesson card's no-sheet
  line, which opens Library > Lessons with no goal, because Add a sheet sits there. Add a sheet
  asks which goal first.
- **Sheet upload fixes:** Home shows sheet lessons for an account with no course, a failed sheet
  keeps its row so Try again stays in reach, a deleted course leaves the phone, the sheet review
  warns when something may be missing, and sheet lessons fit 10 to 15 minutes.

## Where the counts are

🚨 **This doc restates no count that a data file defines** (plan 2026-10-24, PIN-13). Word counts,
lesson lists, missing lessons, grammar point counts and item counts all drift when a file is
regenerated, and a copied number in prose goes stale without failing anything.

The live counts are in the **catalog**: the `catalog` list in the course's `jp_grammar.json`,
built by `pipeline/jp/catalog.py`. The catalog holds one `source_file` entry per data file, with
its role, its origin (for example "Mari's N4 sheet") and counts computed from the file when the
catalog is built. Read a file's counts in its entry there. The app does not search by file
name: the Topics search finds ideas, and a `source_file` entry stands for no item. Every
other entry lists the data files it came from (`from`). The cataloged files are the extraction
bundles under `bundles/`, each draft in `drafts/` (the `L<n>.json` lessons and `_points.json`),
`uses.json`, `kanji_n5_n4.json`, `corrections.json`, `particle_clozes.json`,
`particle_sentences.json`, `class_notes.json` (when it exists) and `jp_lessons.json`.
`jp_grammar.json` holds the catalog and has no entry of its own. The pictures in `img/`, the
judge files under `review/` and the archived Tanos pages under `pipeline/jp/tanos/` have no
entry.
`pipeline/jp/tests/test_catalog_sources.py` checks every entry's counts against its file, and
fails if this doc restates one.

🚨 **Course material never enters the repo** (plan 2026-11-30-learning-mastery-build, D4). The
pipeline's inputs sit in the course input folder that `JP_COURSE_INPUT_DIR` names: `bundles/`,
`drafts/`, `review/`, `corrections.json`, `particle_clozes.json`, `particle_english.json`,
`particle_sentences.json`, `uses.json` and, when there are class notes, `class_notes.json`.
An account's own course, the one the app loads for it, sits in the course folder
that `JP_COURSE_DIR` names: `jp_lessons.json`, `jp_grammar.json`, `img/` and, when it has
one, `jp_lessons_lean.json`. Only
`kanji_n5_n4.json`, `speech_spellings.json` and `pipeline/jp/tanos/` stay in the repo.
A new account with no course loads the starter course, which `pipeline/jp/starter_kana.py`
writes to `assets/jsons/starter_course/jp_lessons.json` in the repo. A
catalog entry names a file by the variable of its folder, for example
`JP_COURSE_INPUT_DIR/uses.json`. CI tests the pipeline on a made-up set under
`pipeline/jp/tests/fixtures/`. The checks of this course, its counts included, run only when
`JP_COURSE_INPUT_DIR` names its folder (`docs/runbooks/course-material-upload.md`).

## The data files

| File | Role | Origin | Produced by |
| --- | --- | --- | --- |
| `jp_lessons.json` | vocabulary, lesson by lesson; the file states its own missing lessons | Langoal word-list PDFs, plus the class words of `class_notes.json` | an extractor run from a scratchpad (see Regenerating), then `pipeline/jp/vocab_clean.py`; `publish.py` then adds the class words |
| `jp_grammar.json` | grammar lessons, particles, number tables, verb pairs, conjugation drill, and the catalog | everything below, merged | **only** `pipeline/jp/publish.py`, never by hand |
| `bundles/s01_number/` | counters, months, dates and lengths of time | `number.pdf`, a picture of a table with an OCR layer | `s01_counters.py` |
| `bundles/s02_pairs_mari/` | transitive and intransitive verb pairs with examples | Mari's Canva table | `s02_pairs_mari.py` |
| `bundles/s03_pairs_textbook/` | verb pairs and sentences, printed with kanji | textbook 8課, a scanned page | `s03_pairs_textbook.py` (LM Transcribing, then review) |
| `bundles/s04_mari_checklist/` | grammar points and particles, by lesson | Mari's N4 sheet, Checklist and particle tabs | `s04_mari_checklist.py` |
| `bundles/s05_mari_verb_forms/` | worked conjugations, the gold set for `conjugate.py` | Mari's N4 sheet, Verb Forms Summary tab | `s05_mari_verb_forms.py` |
| `drafts/L<n>.json` | a short lesson per grammar point: explanation, second example, practice | LM Drafting, checked by `publish.check_draft()` and a judge pass | an LM, then review |
| `drafts/_points.json` | the grammar points handed to LM Drafting | Mari's N4 sheet, Checklist tab | the drafting input, kept with the drafts |
| `uses.json` | the uses each grammar point serves ("Asking for advice") | LM Use Tagging, kept as reviewable data | an LM, then review |
| `pipeline/jp/kanji_n5_n4.json` | the only kanji a kanji version may use; the file records its source URLs, its archived snapshots and each level's count and its operator additions, each with its reason | the Tanos JLPT N5 and N4 kanji pages, archived byte for byte under `pipeline/jp/tanos/`, plus the operator additions it records | fetched once, then by hand: `test_kanji_list.py` checks the file against the archived pages and every twin against the file |
| `corrections.json` | approved sources and reviewed corrections | Mark's review | by hand |
| `particle_clozes.json` | a cloze for each particle whose example does not hold it verbatim | hand-written from Mari's particle examples | by hand; `publish.py` blanks the rest itself |
| `particle_sentences.json` | more cloze sentences for each particle, with English, beside its lesson example; published in each particle's `sentences` with the file's `reviewed` flag | LM Drafting, checked by `publish.particle_sentences()` and a judge pass recorded in the file | an LM, then Mark's review |
| `class_notes.json` | optional: grammar points and words from Mark's classes, with a `reviewed` flag. A class point (`class.L<n>.<k>`) passes the same draft rules as Mari's points and publishes in its lesson's `points` after Mari's. A class word joins its lesson's word list in `jp_lessons.json` as `class_L<n>_<k>`, with no picture. Append new words at the end of the list. A word's id counts its place among its lesson's class words, and its study record follows the id, so removing or moving a word gives its record to the next word. Each one's catalog entry has a `from` of `class_notes.json`. With no file, the course publishes as before | Mark's class notes, drafted by an LM | an LM, then Mark's review; `publish.py` checks it and writes the words into `jp_lessons.json` |
| `img/` | illustrations for the speaking drill | embedded images in the Langoal sheets | the vocabulary extractor |
| `jp_lessons_lean.json` | optional: the lean records of a sheet, its items, examples, patterns and tables, which the app cuts into lessons. With no file, the app builds lessons from `jp_lessons.json` and `jp_grammar.json` | the extraction model, run on a sheet | the extraction model; `pipeline/jp/lean.py` checks it, and `course_upload.py` sends it when the course folder holds it |

The `jp_lessons.json`, `jp_grammar.json`, `img/` and `jp_lessons_lean.json` rows sit in the course folder
(`JP_COURSE_DIR`). The `bundles/`, `drafts/` and other input rows sit in the course input
folder (`JP_COURSE_INPUT_DIR`). Each extractor writes `out/<source>/lesson_bundle.json`, which git
ignores, and `pipeline/jp/refresh_fixtures.py` copies a reviewed run into `bundles/`, where
`publish.py` and `catalog.py` read it.

## What ships in the app

Signed out, the app opens on the login (`_startScreen` in `nav.dart`, plan 2026-11-30, Task 29),
because the course loads from the signed-in account. Signed in, `/` and `/homePage` open the
signed-in Today screen (`quiet_room_today/quiet_room_today_widget.dart`). Self-check marks and
the study record (see "The study record and the daily review" below) are kept on the phone.

Each word in `jp_lessons.json` carries two fields the app uses beside its reading and gloss:

- **`id`**: the word's image stem (`L30_02`). The catalog derives the word's mastery item id
  from the image stem (`_imageStem` in `item_catalog.dart`), and `id` holds the same stem as the
  fallback for a word with no image. The mastery id is the join key between the item catalog,
  the attempt log and the schedule, so it never changes for the same card. Identical duplicate
  cards keep their own ids and pictures.
- **`context`**: the bracketed or parenthesised part the sheet printed with the reading (`たばこを`
  for `すいます`). The reading holds only the head word, and the vocabulary cards show the context
  after it. A word without context has no such field.

`pipeline/jp/vocab_clean.py` writes both fields.

The grammar speaking drill and the scored spoken cards (see "Say cards and spoken answers") sign
in anonymously in the background, and only when a recording is ready to score (`ensureCaller()` in
`quiet_room_practice/anon_caller.dart`). The scoring function accepts that caller. Everywhere else
an anonymous user counts as signed out: `loggedIn` is false for it, so the app opens on
the login, and the Firestore and Storage rules refuse it through their `signedIn()` helper.

The home is **Today**, the signed-in Today screen (`quiet_room_today_widget.dart`), inside the app
shell with its nav bar. The old Japanese home, with its Lessons and Topics tabs, is deleted with
its route, and so are the Topics, Welcome back and seed confirmation routes. The numbered lesson
path and lesson page are deleted with their routes (`/quietRoomLessons`, `/quietRoomLessonPage`),
with no redirect. The sheet lesson page, the topic page and the item page keep their own routes in
`nav.dart`, so a deep link or a refresh lands on the same page. Today's daily practice card is the Tonight card
(`TonightCard` in `tonight_card.dart`): the card count and its parts with Start or Resume into
the Review session, and on a finished day "Done. Close the app." with what the practice moved
and the Extra practice card. After a break of `kReturnModeDaysMissed` or more missed days, the
Welcome back card (`welcome_back_widget.dart`) stands in for the Tonight card, with its Start
and Not now (`test/today_welcome_back_test.dart`). Under the practice card Today shows one
lesson card: the oldest unfinished lesson with its
items, minutes and source, then Start lesson, All parts and Choose another for the other
unfinished lessons. Start lesson, or a tap on the card, opens that lesson's session
(`/quietRoomLessonSession`), and All parts opens its sheet lesson page
(`/quietRoomSheetLesson`, `test/lesson_rows_open_page_test.dart`). Under the lesson card, a separate Little tree
card shows the course's items by stage, each count beside its stage icon and name, with See
your Little tree, which opens the main goal's Little tree (the Goals tab with no goal). The
Little tree card shows while the course holds a sheet. While Welcome back shows,
the lesson card and the Little tree card wait behind it, and Not now or Start brings them back.
`test/quiet_room_today_tonight_test.dart` and `test/home_board_test.dart` hold that,
`test/lesson_launch_test.dart` holds the tap, and `test/home_cards_doc_test.dart` holds this
paragraph to the card labels. The Library's chips are Lessons, Search and Resources,
and it opens on Lessons. The Lessons chip lists the sheet lessons (`courseLessonSheets`), and a
row opens that lesson's sheet lesson page. It is where the learner sees and manages sheets
(`lib/quiet_room/sheets/sheet_list_widget.dart`, `test/library_lessons_test.dart`): each sheet's
lessons sit under a header that names the sheet's source file and the day it was added, such as
"number.pdf · today", and ends with the sheet's menu. When two or more shown pages come from
one upload, each page header ends with its place, such as "number.pdf · today · page 2". A
course sheet has no file, so its header
names its title. The menu's See on Goals opens the Goals tab, and so does the page's See your
goals link. It has no Week rows and no vocabulary card
(`test/library_hub_test.dart`, `test/library_week_rows_test.dart`). The Search
chip embeds the topic search with no back button. Over the rows, at every count, Add a sheet
asks which goal the
sheet is for, then opens the upload, and a goal gap on a goal's Little tree skips that question
(`test/sheet_goal_picker_test.dart`). Each course sheet's lessons end with its Studied switch,
which asks for a confirm after a line of what moves (`test/library_lessons_open_test.dart`,
`test/library_tree_test.dart`). Each goal's Little tree on the Goals tab draws the lessons. Today
has no quiet links: the drills and the Discuss with Mari list open from Today's tools row under
the practice card (`test/today_practice_tools_test.dart`), and the Library holds no tools
(`test/library_practice_tools_test.dart`). The Study record opens from Progress only. With no
sheet, a tap on the lesson card's line opens the main goal's Little tree, and with no active goal
Library > Lessons, where Add a sheet sits. While the Discuss list holds N marks, Today's
practice card shows "Discuss with Mari (N)", and at 0 nothing. `nav.dart` serves Today at `/` and
`/homePage` signed in, and the login signed out. `test/quiet_room_today_links_test.dart` holds
that. When the Discuss list returns, the Today card reads the record again.

The constants named below live in the files the table names. Every count (items per state,
items due, the coming days' load, answer times, session lengths) is on the Study record page.

| Screen | File | What it does |
| --- | --- | --- |
| Today | `quiet_room_today/quiet_room_today_widget.dart` | the MAIN QUEST card, then the daily practice card, which is the Tonight card in `quiet_room_mastery/tonight_card.dart`, drawn by `TonightPanel`: one card count, then its parts that add up to it (`todaySectionsLine`), and Start or Resume, no minutes. On a finished day, "Done. Close the app." with what the practice moved on the goal, and the Extra practice card. After a break, the Welcome back card in its place. Over it the goals' milestone reminders. Under it the lesson card and the Little tree card. While Welcome back shows, the lesson card and the Little tree card wait behind it, and Not now or Start brings them back. No session dots. No quiet links: while the Discuss with Mari list holds N marks, the practice card shows "Discuss with Mari (N)", which opens it, and at 0 nothing. On a Welcome back day the same link sits under the Welcome back card. Under the practice card the tools row opens the drills and the Discuss with Mari list, each one tap from Today, and the Study record opens from Progress. No number strip and no search: search and By use live in the Library's Search chip. The core skills show on All goals |
| Lessons | `quiet_room_library/quiet_room_library_widget.dart` | the Library's Lessons chip and its first view, with no route of its own: Add a sheet and the sheets that wait for a check or failed (`SheetJobsPanel`, `lib/quiet_room/sheets/sheet_job_widget.dart`), then the sheet lessons (`courseLessonSheets`), grouped by sheet under a header that names its source file and day, and its place when pages share an upload, with the sheet's menu (`SheetList`, `lib/quiet_room/sheets/sheet_list_widget.dart`), and a link to the Goals tab, one row per lesson naming its sheet and its number, and each course sheet's Studied switch. A row opens that lesson's sheet lesson page. The numbered lesson path is deleted with its route |
| Sheet lesson page | `lib/quiet_room/lessons/sheet_lesson_page.dart` | one sheet lesson, such as `L02.1`, at `/quietRoomSheetLesson?lesson=<lesson id>`: its title, its item count and minutes, then its parts as a guided path, Start lesson, Grammar, Words, Speak this lesson and Review these, with a Next after each part and a row per part. On a first visit, and on each new visit until a part is done, the loud button is the one Start lesson and the part rows leave only Start lesson out. Once a part is done in the visit, the loud button is Next while a part follows, and the Start lesson row shows with the other part rows. Grammar opens the Grammar screen, Words the Vocabulary screen and Speak this lesson the Grammar speaking drill, each on the sheet's number and only where the course holds that material, so an uploaded sheet shows only Start lesson and Review these. Review these runs the lesson's due items and is off when nothing is due. Under the parts, its items, each by its list label and meaning. A row of an item the catalog holds opens its item page and carries the Discuss with Mari toggle. A particle's Review the lesson opens the sheet lesson page of its Mari lesson, where the course has that lesson. The numbered lesson page is deleted with its route |
| Topics | `quiet_room_mastery/topics_widget.dart` | the Library's Search chip, with no route of its own: one search box over the topic index (`topic_index.dart`): a use, a pattern, a word, an English meaning, a conjugation form or a counter. Without a query, the browse sets: By use, Verb forms, Verb groups, Counters and tables, Words by lesson, Due today and Not yet known |
| Topic page | `quiet_room_mastery/topic_page_widget.dart` | one topic: its counts by state and its roll-up pill, Practice this topic, its items each with its state and no date (only an item not yet queued says so), and Related topics. A particle's Review the lesson opens this page at the particle when no Mari lesson teaches it, or when the course has no sheet lesson for the lesson that does, under the Back to practice bar |
| Item page | `quiet_room_mastery/item_detail_widget.dart` | one item, as board LTItem draws it: a play button beside the heading; the stage chip and the status band ("Learning, 7 of 10 ticks", `statusBandLine` in `tree/item_tree_widget.dart`); the rule line (in Learning the tick rule with the ticks to go, while it waits for a surprise check "The next comes on a day you do not know.", once Mastered "You know (the word) for good."); then the item's tree: Mastered, Check 1 to 3 with their windows, Left Learning, the format pills with their dots and the "i" that explains them, and the seed with its lesson and day. It shows no date and no countdown, and no "Seen clear". "Part of: (the skill)" links each open skill that uses the item, or a word a lesson merged into it, to its skill detail. Then the Discuss with Mari toggle and Practice now, then Still to do, the Say-it counts on a grammar point, and History, its attempt history newest first, where a right answer in a format already full reads "not counted". On a word, the vocabulary speaking screen's listens sit under their own heading, "Practice listens, not counted", so they never read as the counting Say the word card (plan 2026-11-06, ASK-4) |
| Review session | `quiet_room_mastery/review_page.dart`, `session_widget.dart` | the day's review queue, one item per screen, then the end card (see "The study record and the daily review"). Every unanswered card shows Review the lesson, and every card shows the Discuss with Mari toggle |
| Discuss with Mari | `quiet_room_mastery/discuss_list_widget.dart` | opened from Today's tools row, and from "Discuss with Mari (N)" on Today's practice card while it holds marks: the items marked to raise with Mari, each row opening its item page, each cleared with Discussed |
| Welcome back | `quiet_room_mastery/welcome_back_widget.dart` | a card on Today in place of the Tonight card, after a break: the days away, the items in today's practice, New paused, Start, and Not now for the rest of the day. No route of its own |
| Seed confirmation | `quiet_room_mastery/seed_confirm_widget.dart` | on a first launch, shown in place by the Review session (`review_page.dart`) when Today's Start opens it: one tick per lesson already studied, then Confirm. No route of its own |
| Study record | `quiet_room_mastery/mastery_debug_widget.dart` | every item under its state with its next due day, shown only while it is not waiting for a surprise check (never a check date), the coming days' load, answer times and session lengths; rebuild, export and import |
| Grammar | `quiet_room_grammar/quiet_room_grammar_widget.dart` | opened from a sheet lesson page's Grammar part and from a card's Review the lesson, at the idea: Mari's pattern, goal and example, then the drafted lesson: tap-to-choose practice, typed answers on each fill-in item, show-answer, and two self-check marks from Mari's tracking columns (Can use it, Review), kept on the phone. A 漢字 toggle swaps every sentence, option and answer to its kanji version, with the tap-a-word reading hint. The grammar speaking drill opens from the sheet lesson page's "Speak this lesson", not from this screen |
| Grammar speaking drill | `quiet_room_grammar/quiet_room_speak_widget.dart` | one grammar lesson's sentences, point by point, each point's examples then its practice items with the answer filled in: play the sentence, speak it once, and get a score by sound from Azure Pronunciation Assessment. Needs the internet. Signs in anonymously in the background to score. Anything it cannot score falls back to self-check (below) |
| Drills | `quiet_room_grammar/quiet_room_drills_widget.dart` | opened from Today's tools row and from a card's Review the lesson, at the idea: number tables (sound-change cells in amber, special readings in blue), verb pairs, conjugation |
| Vocabulary | `quiet_room_lesson/quiet_room_lesson_widget.dart` | opened from a sheet lesson page's Words part and from a card's Review the lesson, at the idea: recall-first word cards, each word with its context; English hidden until tapped, then Knew it or Not yet; tap to hear |
| Vocabulary speaking | `quiet_room_practice/quiet_room_practice_widget.dart` | reached from the Vocabulary screen: show the illustration, say the word, and see what was heard |

Grammar drafts ship marked as drafts until a person reviews them, and the screen says so.

### Typed answers

Each fill-in item has a text box whose `hintLocales` asks for the Japanese keyboard (ja-JP).
No test can tell whether Gboard opens in Japanese. Only a phone shows that.
`checkTypedAnswer()` in `quiet_room_grammar/jp_study_kit.dart` judges the answer after it drops
spacing and punctuation and folds katakana to hiragana:

- **Correct** when it equals the answer, any accepted form, or the kanji version of either.
- **Not quite** only when it is plain hiragana or katakana, which can be compared letter for
  letter.
- **Self-check** for anything else (another kanji spelling, romaji from a keyboard left in
  English): the screen shows the answer and asks "Got it" or "Missed it". The phone has no
  reading dictionary, so it cannot call that spelling wrong.

A multiple-choice card offers "Show English" before the pick. In a pick or a hear card it is
help, so a right answer after it earns no credit (`creditOf` in `attempt.dart`).
In a Review session, a fill-in card offers two taps under Check. "Show English" shows the whole
sentence in English and is free in write and say: a right answer after it still earns its
credit. "Show grammar hint" shows the rule without the answer: a right answer after it is
hinted, earns nothing and is never a miss. A grammar point's fill-in card also shows the
point's plain heading and goal under "Fill in the missing part", free and never the answer; a
particle card shows none (plan 2026-12-06, Task 13). A heading or a goal that holds an accepted
answer is left out (`fillCueOf` in `probe_widgets.dart`). A particle card's
grammar hint is the particle's meaning, and its English comes from
`pipeline/jp/particle_english.json`, which is AI-drafted and not yet reviewed.

In a Review session each course word of a card's sentence is tappable and shows its English in
a small popup (`lib/quiet_room/word_gloss.dart`, plan 2026-12-06, Task 15, #325). The host
wraps the card in a `WordGlossScope`. The blank and the card's own answers stay plain, so a tap
never shows the answer. 🚨 **A word tap is a hint and costs the tick**: the host passes the
answer through `afterWordGloss`, which writes a right answer as hinted at hint level 1, in
every format. Practice now cards have no `WordGlossScope`, so their sentences stay plain.

### The 漢字 toggle and the reading hint

Hiragana is the default. The 漢字 toggle on the grammar screen swaps every sentence, option and
answer to the surface of its kanji version (the `_ruby` twin with its readings dropped). In kanji
view each kanji word of an example or a prompt shows in the hint color (`rubyHintInk()`, the
Quiet Room `brand600` token, readable in Daylight and Nightfall) with a dotted underline, so color
is not the only sign that it can be tapped. A tap shows that word's hiragana reading above it, and
a second tap hides it. A word with no kanji keeps the normal text color and ignores taps. The
widget is `RubyTapText` in `jp_study_kit.dart`. Hiragana view has no hint color and no taps.

### The grammar speaking drill

The drill checks each sentence **by sound, not by spelling**. Whatever kanji a recogniser would
have written does not matter. `PronunciationService.check()` in
`quiet_room_practice/pronunciation_service.dart` records the learner and sends the recording, with
the sentence's hiragana as the reference text, to Azure Pronunciation Assessment through the
`scorePronunciation` Cloud Function in `firebase/speech_functions/`. The hiragana is the kanji
version's reading, so an example the lesson prints in kanji still has a hiragana reference. An
example that joins forms with ／ becomes one sentence per form.

- **Needs the internet.** With no connection, or a failed sign-in or call, the attempt cannot be
  scored and goes to self-check.
- **Signs in anonymously in the background** when a recording is ready to score, because the
  function rejects a caller with no Firebase sign-in (see above). The Azure key lives only in the
  function's secret, never in the app.
- **Stops listening by itself.** The live level animation follows the microphone, and the listen
  ends after a silence that follows speech, or at a cap. The timings are
  `PronunciationService.silenceAfterSpeech` and `PronunciationService.listenCap`. Speech and
  silence are judged against the room (#423): each listen measures the room level from its first
  `PronunciationService.roomWindow` on, and its first chunk that carries a signal never sets
  the room (#433). Steady background noise at or above `PronunciationService.speechCeilingDbfs`
  counts as speech. Steady noise from `PronunciationService.speechLevelFor(room)` minus
  `PronunciationService.speechSilenceGapDb` up to the speech level is neither speech nor
  silence, so a listen that heard speech runs to `PronunciationService.listenCap` there, and
  Stop ends it. Quieter steady noise is silence after speech. The room level is a low level of
  the listen so far (`PronunciationService.roomPercentile`) and only falls, so a learner who
  speaks at once is heard after their first quiet stretch. A steady stretch at the room level
  that lasts `PronunciationService.roomWindow` confirms the room, so a later fall (a suppressor
  that fades the noise) never turns the earlier noise into speech. The recorder also turns on
  the platform's noise suppression and echo cancellation, and Android records from its
  voice-recognition source.
- **Stop scores, Cancel drops.** Stop beside the listening bars ends the listen at once and
  scores what was heard, on the speak drill and on a session's say cards (#423). Cancel on the
  speak drill throws a false start away, and its attempt is dropped instead of shown.
- **One check at a time.** Speak and Next wait until a check returns, so two checks never share
  the microphone.

Azure's `PronScore` decides the outcome. The cutoffs are `PronunciationService.correctCutoff` and
`PronunciationService.closeCutoff`. They are first guesses, to be tuned from real scores:

| Outcome | When | What the drill shows |
| --- | --- | --- |
| That's it | `PronScore` at or above `correctCutoff` | a right mark and the score, plus the kanji version when it differs |
| Close | `PronScore` at or above `closeCutoff` and below `correctCutoff` | the score in amber, then a self-check ("Got it" or "Missed it") |
| Not quite | `PronScore` below `closeCutoff` | the score, and a prompt to play the sentence and try again |
| Can't check this one | nothing could be scored: no microphone, no speech, no network, a failed sign-in or call | in amber: a note that scoring needs the internet and a microphone, then the same self-check |

Only a real Azure score can say Not quite. **Being unable to score is not the same as being
wrong.**

Every scored attempt shows the sentence with each hiragana letter colored by its syllable score.
When Azure's words do not line up with the sentence letter for letter, the drill colors the scored
words instead, so no scored letter is left uncolored. Words Azure heard that the sentence lacks
show struck through.

Each attempt's sentence, scores and verdict go to the study store as a `speak_score` event, so
they sync with the account (`SpeakScoreLog`, speak_lesson_events.dart). The newest show under
**Recent scores** at the foot of the drill, so the cutoffs can be tuned against real attempts. An
older build kept the log on the device, under the `shared_preferences` key `jp.speak.scores`. The
store reads that key only as the source of its one-time import (`importSpeakAndLessonPrefs`), and
nothing writes it any more.

Play speaks the sentence. `SpeechService.speak` waits for the voice to finish, or at most
`SpeechService.speakWait`, before it returns. Play and Speak stay disabled until then, so the
microphone does not hear the app's own voice during a sentence that ends inside the cap. A longer
sentence keeps playing after the cap. On the web `speak` returns at once.

## The study record and the daily review

The app tracks the idea, not the lesson. Every grammar point, particle, word, conjugation idea,
verb pair and table row is a **mastery item** with its own record, and a lesson's numbers are
counts over its items. An item's state comes from its own answers only, never from its lesson
number.

🚨 **This section restates no number that the code or the lesson files define.** Each rule below
names the constant that holds its number, and each constant lives in exactly one Dart file under
`lib/components/pages/quiet_room_mastery/`. Change the constant, not this doc. The counts (items
per state, items due, the coming days' load, answer times, session lengths) are on the **Study
record** page, `mastery_debug_widget.dart`, reached from Progress. That page computes them from the store each time it opens.

### Items and the record

`item_catalog.dart` builds the catalog of items from the two lesson files once per loaded course.
A failed course load keeps no catalog, and a new account gets a new one.
The items of the learner's own ready sheets join the catalog that Today, Tonight, Review and
Welcome back build their plans from, and the lookup of the Little tree and the lesson session
(`ownSheetItems`, `withOwnSheetItems` and `lookupWithOwnSheets` in `lesson_builder.dart`), each marked with `ItemDef.sheetId`. All goals loads the core skills
over that merged catalog, and an own-sheet item counts by its kind: a word toward Words, a kanji
(`ItemDef.kanji`) toward Kanji, and a pattern, sentence or table row toward Grammar. Listening
counts a Mastered one with a hear card, as it counts a course item. Skill detail adds
the own-sheet items after the lesson sheets load, so an uploaded word shows its label there and
"Practice them now" can ask it. The sheet lesson page also adds them to its catalog. Every
replay of the log reads `replayLookup`, which holds them, because a replay keeps no mastery for
an id its lookup does not know.
Each item has a stable id, the join key between the catalog, the attempt log and the schedule: a
word's id is its image stem or, for a word with no image, its own id (`id` holds the same stem), and the header of `item_catalog.dart` lists the id
shape of every kind. Each item has one or more **probes**, the question templates that can ask
it, and the same header lists the probes of every kind. A grammar point's example sentences are
the Say-it track: they can be practised, but they never count toward mastery. The **say card**
is a different card, and it counts (see "Say cards and spoken answers" below).

The record is an append-only log of attempts and seed events, and it is the source of truth.
The schedule and the mastery state are caches that `JpStore.rebuild` replays from the log
(`jp_store.dart`). On the phone the store is SQLite (`jp_store_sqlite.dart`). On the web it is
`JpStoreWeb` (`jp_store_web.dart`), a memory store that saves its snapshot to the browser's
IndexedDB after each write, so the record survives a reload. The Study record page
exports the log as JSON Lines and imports it back (`study_export.dart`). An export is a backup
and the input for fitting the scheduler offline.

A study day runs from `kDayStartHour` to `kDayStartHour` local time (`local_day.dart`), so a late
session after midnight still belongs to the evening it started in. The store, the daily practice,
the per-format credit and the check days all use the one `localDay` function.

### The grades

Every answer gets one grade, and the grades are the same on every screen (`Grade` in
`attempt.dart`, whose header holds the full table):

| Grade | When | Under the Learning and Mastery rule |
| --- | --- | --- |
| clear | right with no hint and nothing revealed, or Got it (Knew it) after the reveal on a probe with no machine check | one credit in its format, or a right surprise check |
| hinted | right after a hint short of the answer, a tap on a word for its English, a second try, a right answer after Review the lesson, or a spoken close | **never** a credit, and never a miss |
| wrong | wrong, Missed it (Not yet), a hint that reveals the answer, a reveal on a machine-checked probe, or a spoken check Azure could not score given after the reveal | a miss, unless help came first: a reveal or a hint is help, never a miss |
| unscored | nothing heard, an error, a cancel, or a spoken check Azure could not score given before the reveal | nothing. It is wrong only after the reveal (plan 2026-11-06, ASK-3) |
| self | the learner overrides a check that could not score (Got it on unverified) | nothing |

`creditOf` in `attempt.dart` reads a grade as a credit, nothing or a miss. The grades still feed
FSRS as the header of `attempt.dart` lists.

🚨 **Help earns nothing and is never a miss**, on every screen (plan 2026-11-30-learning-mastery-build,
Task 2). A hint, "Look at lesson N" and a reveal are help. Hints stay available.

A **spoken close** is hinted and earns no credit (PIN-10, plan 2026-11-06, ASK-2).
`Attempt.spokenClose` in `attempt.dart` marks it.

A conjugation, a verb pair, a table cell and a word card have no machine check. The learner
thinks of the answer, reveals it and grades it: Got it is clear and Missed it is wrong.
Before the reveal the word card also offers Skip, which is unscored, so the session says "Not
counted" and asks the card again later in the part (#388). If the last hint step shows the answer,
the card counts as revealed: it shows no Show me and no Knew it, only Not yet, which logs the answer
as shown (#389). A word with no hint steps has no such step, so its Knew it stays clear.

**Early practice** is an answer on an item that is not due, from any screen that asks an item
outside the day's session (a word card, a drill, the grammar screen, the vocabulary speaking
screen, a topic page or the item page). It is recorded. Its wrong counts as a real Again, so the
item is due tomorrow, and a New item moves to Learning. It earns no credit and is never a
surprise check.

**A right answer** on the daily practice's verdict card or the Practice now card (#319) reads
"正解! Nice." under a check that pops in, with a light haptic tap and a soft chime
(`right_answer.dart`, `assets/sounds/right_answer_chime.wav`); no confetti and no streak. The
cards never say "Clear"; the stored grade is still `clear`. When the answer moved the item, a
+1 line says how: `+1 toward Learning` with that format's tick dots, or `+1 toward Mastered` with
the check count. The card reads it from the fold's state before and after the answer
(`countedProgressOf` in `item_detail_widget.dart`, over the fold's `answerProgressOf` step). A
right answer in a format already full adds no tick and shows no +1 line. A right early answer
keeps the cheer and says it counts later, with no day (`Right again. It counts when it comes up in your daily practice.`).
No result card names a next review (#324): a learning item shows no dates. A right answer after
a hint or a look at the sheet says plainly that it earns no tick.

### The Learning and Mastery rule

The spec is `docs/learning-and-mastery-pathways.md`. Each item shows its state: **New**,
**Learning** with its ticks per format, **waiting** for a surprise check with its checks, or
**Mastered**. `masteryAfter` in `mastery_rule.dart` computes the state as a pure fold over the
item's own attempts, and the file's header states the rule in full. In outline:

1. **Learning** (spec, "Learning pathway"). Every template names one of four **formats**: pick,
   hear, say and write (`AttemptFormat` in `attempt.dart`). A right answer without help earns one
   credit in its format, at most once per format per local day (`formatCredits`). The item
   leaves Learning when every format it has holds its needed credits, `kFormatCreditsNeeded`. A
   format the item has no card for is skipped (`ItemDefLike.formats`). A miss or a help in
   Learning changes nothing.
2. **Waiting** (spec, "Mastery pathway"). The item waits for `kChecksToMaster` surprise checks,
   each inside its window, `kCheckWindows`, counted from the step before it. A check is a due
   answer, never early practice. A right check without help counts. A miss sends the item back
   to Learning from zero in every format. A help or an unscored answer is never a miss.
3. **Mastered**. The last right check makes the item Mastered on that day. A miss after
   Mastered keeps the label and resets its checks to 0. The same number of right checks fills
   them again. Points never go down.

`check_scheduler.dart` says when each check is asked and in which format (spec, "The three
checks"). A check day is derived from the item id and the day the item left Learning, never
stored, so two devices that replay the same log get the same days
(plan 2026-11-30-learning-mastery-build, D8). At least `kProductionChecks` checks use a format in
`kProductionFormats`, where the item has one. No day holds more than `kChecksPerDay` checks: an
extra check moves to the next day with room. 🚨 **No screen shows a check date.**

The fold keeps no Mastered state from the old clears rule. No item reached it
(plan 2026-11-30-learning-mastery-build, A1), so a rebuild re-derives every item under this rule.
`kMasteryRuleVersion` names the rule the cached states were built under, and a store whose
cache names another rebuilds from the log on first open. A cached status this build does not
know reads as Learning (`MasteryStatus.fromName`). Old stored values, such as the `Source.keepSharp` source, stay
readable and fold as ordinary credit (plan 2026-11-30-learning-mastery-build, D18).

The session still reads two old ideas when it picks the next card (see "Which card comes
next"): the **mode** of each scored template, **type it** (a typed answer), **see it** (a
recognition answer) or **say it** (an answer scored by Azure), listed in `kTemplateModes`, and
the transfer count per kind (`kTransferProbes`): different sentences, verbs, directions or
cells, capped at the probes the item has. A say card or a choose card that asks the same
sentence, verb, direction or cell counts as that one (`transferKeyOf`). Neither decides
Learning or Mastery.

### Say cards and spoken answers

Every item kind has a scored **say card** (`kSayCardTemplate` in `item_catalog.dart`). It shows
the prompt only, never the answer (plan 2026-11-06, PIN-12): a grammar point or a particle says
the whole sentence from its prompt and English, a word from its picture and meaning, a
conjugation from the verb and the form name, a pair from the other side, and a table row from the
number and the counter. A particle also has a multiple-choice card, which offers its answer among
other particles that cannot complete the sentence.

🚨 **Only Azure scoring counts a spoken answer** (plan 2026-11-06, PIN-2). A say card and a word's
spoken card send the recording to Azure Pronunciation Assessment, against the answer's hiragana,
the same path as the grammar speaking drill (`PronunciationService`, see above). Azure's verdict
sets the grade:

| Azure says | Grade |
| --- | --- |
| correct | clear, or hinted after a hint, a word tap or a lesson review |
| close | hinted, no credit (see the spoken close above) |
| wrong | wrong |
| could not score (no connection, no microphone, a failed sign-in or call) | unscored at once, with no Got it or Missed it, so it never earns a say credit and is never a miss. The session asks the item again the same day in another format (`formatsAfterUnscoredSay` in `plan_builder.dart`). After the reveal it is graded wrong (plan 2026-11-06, ASK-3), and the reveal is help, so it is still no miss |

`gradeSpokenAnswer` in `probe_widgets.dart` holds the rule. The on-device transcript stays on
the vocabulary speaking screen, where its verdict is written on the Say-it track and never
counts. A say card's attempt carries the session's source, never Say-it.

### Review the lesson

Every unanswered card in the Review session and in Practice now shows a quiet **Review the
lesson** link (`ReviewLessonLink` in `probe_widgets.dart`). It names the lesson, and the idea
where naming it would not show a card's answer. A grammar card's link names the lesson alone
(plan 2026-11-06, ASK-1). A tap opens the screen for the item's kind at the idea, under a "Back
to practice" bar where the screen has one (`lessonTargetOf` in `session_widget.dart`, which holds
the table of targets):

- a grammar point opens the Grammar screen at that point;
- a word opens the Vocabulary screen at that word;
- a conjugation, a verb pair or a table row opens the Drills at its form, pair or row;
- a particle opens the sheet lesson page of its Mari lesson (`L` and the lesson number in two
  digits, its first lesson, such as `L26.1`), with no Back to practice bar, where the course has
  a sheet lesson for that number. When no Mari lesson teaches it, or the course has no sheet
  lesson for the one that does, it opens its topic page with a block for it (meaning and form)
  at the top. The block never shows the particle's example sentence, because that sentence is a
  card's answer.

Back returns to the same card, unanswered, marked **Lesson reviewed**. 🚨 **A right answer after
a lesson review is hinted** (plan 2026-11-06, PIN-5): the host passes the answer through
`afterLessonReview`, which marks it as a look at the lesson. The look is help: the answer earns
nothing and is never a miss, a wrong included (plan 2026-11-30-learning-mastery-build, Task 8).
A review after the answer changes nothing.
Opening a lesson writes no attempt.

### Discuss with Mari

Mark keeps his own list of items to raise with his tutor, Mari. Every session card, every search item row, every item row on a sheet lesson page and the
item page carry a **Discuss with Mari** toggle, and the list (`discuss_list_widget.dart`) opens
from Today's tools row, and from "Discuss with Mari (N)" on Today's practice card while
it holds N marks. At 0 Today shows no Discuss link. Each row opens its item, and **Discussed** clears the mark once
the item was raised. A mark has an optional note, which the list shows. A note is set through
`JpStore.setDiscuss`, which trims it and stores a blank as none.

🚨 **A Discuss mark is not an answer** (plan 2026-11-06, PIN-6). It writes no attempt and changes
no grade and no schedule. The store keeps the marks beside the log (`DiscussMark` in
`jp_store.dart`), and the Study record's export and import carry them. Mari never needs the app.

### Which card comes next

`nextProbe` in `session_widget.dart` picks the card a Review session asks of an item. A practice
entry names the formats it may ask: a New entry's pick, a surprise check's format, or extra
practice's formats not earned today. Within those formats:

1. **Mode first** (plan 2026-11-06, D19): the first scored card, in the item's own card order,
   whose mode has no credit yet, so a needed mode shows up early.
2. **Sentence rotation** (plan 2026-11-06, D11): within the cards of that mode, or across all the
   scored cards once every mode has a credit, a sentence with no credit yet comes first, and the
   session moves off a sentence once its credits fall on `kMoveOnClearDays` different days.
3. Then the scored cards in turn.

Practice now on an item that is not due, and a same-day re-ask after a wrong, take the scored
cards in turn instead, so two answers show two different cards. A due review keeps the
mode-first pick (plan 2026-11-06, ASK-5).

A particle's sentences are its lesson example plus the drafted ones in
`pipeline/jp/particle_sentences.json`. The drafted ones ship marked `reviewed: false`, and stay
so until Mark reviews them (plan 2026-11-06, PIN-4).

### The scheduler

The schedule is FSRS-6, vendored into `fsrs.dart` with its MIT notice and with learning steps
removed. Its parameters, its desired retention (`fsrsDesiredRetention`) and its interval cap
(`fsrsMaximumInterval`) are constants in that file. Clear is Good, hinted and self are Hard,
wrong is Again, and unscored logs nothing. `Scheduler.nextDue` (`scheduler.dart`) spreads each
due day over the load of every other item, within `loadSpreadFraction` of the interval. The
time-aware Leitner in `leitner.dart` shares the same `Scheduler` interface as a fallback.

### The daily practice

`buildPlan` in `plan_builder.dart` builds one local day's **daily practice**, and the file's
header describes every part (spec, "Daily practice"). The practice holds `kLessonSize` items, fewer
only when the pools run short. The session shows its three parts in this order
(`PlanSection`):

- **New**: at most `kNewPerLesson` items the learner has not practiced. With a goal, they come
  from the goal's open small goals, nearest due date first. With no goal, they come from the
  studied lessons in lesson order (`metItems` in `studied.dart`). Every app caller passes the
  course cut into lessons (`launchLessons` in `relaunch.dart`), so every source of New takes
  only the items of unfinished lessons added in the recent window (`kRecentLessonDays` in
  `daily_choosing.dart`). A lesson is added when its sheet is ticked studied or when the
  learner answers it in a lesson session. A learner with no studied lesson and no lesson answer
  gets no New until a first lesson: the lesson card on home opens it (operator ruling
  2026-12-17). Foundation items sit on no lesson, so the filter lets them through. With lessons
  passed, the first-course fallback (`firstLessonsIntake`, #322) offers only the items of a
  lesson the learner added, so it offers none until a first lesson. A caller that passes no
  lessons gets the course's first lessons. An item not on a studied lesson opens with a **teach
  card**, then a pick of the same item. The teach card shows the item, its picture, meaning,
  audio, a Speak button that never grades, and for a pattern its grammar point. It writes
  nothing, so it earns nothing and is never a miss.
- **Practice**: items in Learning. Goal items from studied lessons first, then goal items a
  lesson taught, with `kStudiedWordPlaces` places kept for studied words no goal uses, latest
  lesson first. In New and Practice, a goal word that a lesson merged into another word gives
  its place to that word (`mergedWordsOf` in `lesson_builder.dart`).
- **Keep**: today's surprise checks, at most `kChecksPerDay` (`check_scheduler.dart`), and about
  1 day in `kResurfaceEvery` one Mastered item that FSRS says is due. Keep fills first, so when
  space is short Practice shrinks before Keep does. The part's name never says "check".

New pauses when `kReturnModeDaysMissed` or more days were missed (see Relaunch), when Keep and
Practice already pass the target, `kTargetSeconds`, or when the day's cap of new items is
spent. The cap is `kNewPerDay`, or `kNewPerDayFinished` when the previous day's practice was
answered to its end, and at most `kTeachPerDay` of them may be new to the learner. Every item
first answered today counts toward the cap, extra practice included. The per-kind answer
estimates in `kCostSeconds` price the practice, and the Study record page shows the measured
median answer time per kind, which is how the estimates get retuned by hand.

The **Review session** (`session_widget.dart`) walks the practice one item per screen under a line
such as "Practice · n of m". It writes each answer at once and shows its verdict: Clear, Right
with a hint and no credit, or Mastered. Clear shows no review date (#324).
A first wrong whose answer was not on screen gets one more try on a fresh card, under "Not quite.
One more try." On a choice card the second try marks the first wrong pick and disables it (#391).
The pick lives in memory only, so a second try reopened after a relaunch rules nothing out.
A right second try earns nothing. After the second try, or when the answer was
already on screen (Not yet, Missed it), the item returns at the end of its part, at most
`kMaxReturns` times a session. At the target the **soft stop** offers Stop and Keep going. The
session never runs past the ceiling, `kCeilingSeconds`: what is left stays due and the next
practice picks it up. A relaunch resumes where the session stopped, with its budget carried on.

The end card leads with the goal line, then Words +N today, the count waiting for a surprise
check, the items mastered today and one level-up line when a core skill crossed a level, then the
day's counts, with no session dots. **One more** (`kOneMoreBlock` more, in `session_widget.dart`)
runs only on a tap, and only while the
next item fits inside the ceiling. On a finished day the home shows "Done. Close the app." with
what the practice moved on the goal, and the **Extra practice** card: `buildPlan(extra: true)`
builds New and Practice only, never a surprise check, and each card asks only the formats the
item has not earned a credit in today. Its new items count toward the same daily cap. A tap
that opens nothing says why (`extraPracticeEmptyLine` in `tonight_card.dart`). A day whose plan
held nothing is never shown done: the card says the course is empty, or that nothing is due.

**The goal pace field.** A big goal stores its pace as `practiceDaysPerWeek` in
`users/{uid}/jp_goals` (`BigGoal` in `goal_model.dart`). The field was `lessonsPerWeek` until
the daily practice rename (plan 2026-12-16-lessons-and-learning-tree, Task 14), and the app reads
no fallback from the old key, so a goal still holding only `lessonsPerWeek` shows no pace. The
one-off `tool/migrate_practice_days.mjs <uid> --project <id>` moves one account's goals. It has
no default project, so it exits nonzero without `--project`. It prints each change
as a dry run, and writes only with `--apply`. A goal save replaces the whole document, so a
goal saved by a build older than this rename drops `practiceDaysPerWeek`. The phone must take
the new build before the script runs, or its next goal save undoes the move. After the phone
takes the new build, run the script before saving any goal: a save on the new build rewrites
the goal without `lessonsPerWeek`, so the script finds no pace to move.

### The first-launch seed

On a first launch the **seed confirmation** (`seed_confirm_widget.dart`) asks which lessons are
already studied: one tick per lesson, word lessons and grammar lessons apart. The default ticks
run from `kSeedFirstWordLesson` to `kSeedLastWordLesson` for words and from
`kSeedFirstGrammarLesson` to `kSeedLastGrammarLesson` for grammar (`seed.dart`). The grammar
ticks extend to the last grammar lesson opened when it is past `kSeedLastGrammarLesson`
(`defaultSeedLessons` in `seed_confirm_widget.dart`); it never unticks one. Any lesson can
be unticked: while another lesson is ticked, its items stay New and out of the daily practice
until the lesson is ticked or a goal uses them. With no goal, the daily practice draws New from
the studied lessons (`metItems` in `studied.dart`). When no lesson is studied, New waits for a
first lesson, which the lesson card on home opens (operator ruling 2026-12-17).

`seedFromLessons` gives every word and grammar point of the ticked lessons, every particle a
ticked grammar lesson teaches (its first `taught_in` lesson), and every foundation item
(`ItemDef.isFoundation`: conjugation ideas, verb pairs, table rows and the particles no Mari
lesson names), a due day spread over `kSeedSpreadDays` days in lesson order. An unticked
lesson's particle stays out with that lesson.

**Clear all seeds nothing.** When no lesson is ticked, the seed writes nothing, not even the
foundation items, and it stores no studied lesson. New items then start with the lesson card on
home: once the learner answers a lesson, daily practice takes that lesson's other items as
New, each opened with a teach card, under the day's teach cap (`kTeachPerDay`). A foundation
item counts as met once any lesson is ticked, so the foundation items arrive only after that, or
through a goal that uses them.

The ticked lessons are stored as `studied` events, one per lesson change, and the studied set is
the latest event per lesson, so the last write wins on every device (`studied.dart`). A Studied
toggle on the sheets changes the set later, and the next practice reads it.

🚨 **A seed is not an answer.** Each seeded item gets one seed event: an item id and a due day.
The seed event writes no attempt, no schedule and no credit, so a seeded item starts with no
credit and earns its credits only from real answers.

The seed also imports the earlier study keys once (`migrateV2Keys` in `study_export.dart`): a
grammar point marked Review is due today, and a grammar speaking score becomes a Say-it attempt.
Those Say-it attempts never count toward mastery and never move the schedule. An account whose
only material is its own sheets has no course grammar, so its seed skips this import. Its
daily session, and practice outside the session, build their cards with no course grammar
(`JpGrammarData.loadOrNoCourse`).

### Relaunch

`onLaunch` in `relaunch.dart` decides what the app opens on before the first screen draws. The
break threshold, `kReturnModeDaysMissed`, lives in `plan_builder.dart`.

| Decision | When | Opens on |
| --- | --- | --- |
| firstLaunch | the seed has never run | the seed confirmation, then today's plan |
| resume | today has a plan, its session is not finished, and it is not a return plan with no answer yet | the session card on Today, with Resume once an answer is saved, else Start |
| done | today's session is finished | the session card on Today, with the end state |
| today | the last session was yesterday, or fewer than `kReturnModeDaysMissed` days were missed | today's plan on the session card on Today |
| welcomeBack | `kReturnModeDaysMissed` or more days were missed, or today's return plan has no answer yet | the Welcome back card on Today with the return plan |

A day counts as a session day only when an answer was saved on it, so a Welcome back left
unanswered keeps return mode on the next launch (`relaunch.dart`).

The **return plan** is the daily practice with New paused, for that day only. It keeps the practice's
size, its Practice and its Keep.

🚨 **Nothing at relaunch resets an item.** `onLaunch` writes only today's day record. A break
changes what the plan shows first, never an item's schedule or mastery.

## Script rule: hiragana first

- Japanese words show in **hiragana** by default. **Katakana** is used for foreign loanwords.
- No romaji is kept as a reading (see below). The printed romaji the extractor failed to discard
  from some vocabulary glosses is dropped by `pipeline/jp/vocab_clean.py`.
- Kanji sits behind a tap. On the grammar screen the 漢字 toggle shows every sentence's kanji
  version, with a reading hint on each kanji word (see above). In the drills, a 漢字 tap shows the
  textbook verb pairs as printed.
- A kanji version uses only kanji from `pipeline/jp/kanji_n5_n4.json`. Its readings equal its
  hiragana sentence exactly, with one bracket per kanji word and okurigana outside it.
- No hiragana sentence holds a kanji. Mari's one kanji example, the sign in `mari.L33.3`, is
  written in hiragana by a reviewed correction in `pipeline/jp/corrections.json`.

## How the grammar file is built

```sh
cd pipeline/jp
../.venv/Scripts/python s01_counters.py
../.venv/Scripts/python s02_pairs_mari.py
../.venv/Scripts/python s03_pairs_textbook.py
../.venv/Scripts/python s04_mari_checklist.py <exported N4 Grammar .xlsx>
../.venv/Scripts/python s05_mari_verb_forms.py <same .xlsx>
# copy each fresh bundle into fixtures/; it refuses, copying nothing, if a bundle is missing
# or blocked. CI publishes from fixtures/ and fails on drift
../.venv/Scripts/python refresh_fixtures.py
../.venv/Scripts/python publish.py
```

Run sources 1 and 2 before 3 and 4, because the later sources cross-check against them.
`publish.py` runs Cataloging first, so the app's search and sort read the catalog the pipeline
checked. It publishes only the sources `corrections.json` approves. A correction whose `from` no
longer matches fails the publish, so a correction never lands on the wrong cell.

CI runs `pipeline/jp/tests`: the conjugation engine against Mari's worked forms, the draft
validator, the catalog, publishing with the reviewed corrections, and a drift check. CI fails when
the committed `jp_grammar.json` differs from a fresh publish.

Separately, an independent LM judge reviewed every drafted item once. Its findings are in
`pipeline/jp/review/judge_L*.json`, and `apply_judge_fixes.py` applied them. No CI test covers that
draft judge pass. A later judge pass checked the kanji twins. Its findings are in
`pipeline/jp/review/judge_ruby.json`, and `test_judge_applied.py` fails if any finding is not
marked `applied` or its fix is not in the draft, and if a `dismissed` entry has no `why` or the
draft no longer holds the text the judge saw. Mark's rulings of 2026-10-26 made the kanji list
strict, wrote the pronoun わたし as 私{わたし}, and wrote わかる as 分{わ}かる with 分 recorded as an
operator addition: `review/apply_kanji_rulings.py` applied them and
logged each change in `judge_ruby.json`, and `test_kanji_list.py` fails if a twin uses a kanji
outside `pipeline/jp/kanji_n5_n4.json`.

## The vocabulary corpus is two families and they need different parsers

Characters per page separates them, which is the cheapest reliable signal.

| Family | Shape | Reading order |
| --- | --- | --- |
| `L<n>-roma.pdf` (Langoal) | dense grid | **sound** |
| `_みん日_第N課.pdf` (Minna) | slide deck, one card per page | **unreliable** |
| outliers | a phrasebook with no kanji, `Verb_Group.pdf`, `TRIAL.pdf` | per file |

Only the Langoal family is extracted. Page count lies about size in the Minna decks: a long deck
can hold several thousand characters.

### 🚨 The failure mode is silent, fluent and wrong

One Minna page holds two verbs sharing a `(を)する` suffix. The text stream reads:

```text
(を) する · suru · でんわ · しゅうり · denwa · shūri · (o) · repair · call
```

Zip that in order and you get **でんわ = repair**. It is backwards, it reads perfectly, and nothing
downstream can detect it. The glyph **y-positions** say `でんわ → call` and `しゅうり → repair`.
Recovering it needs geometry, not a stream.

Two rules follow:

- **Use PyMuPDF (`fitz`), never `pdftotext`.** `pdftotext` drops every hiragana and katakana
  character in this corpus and strips macrons, turning `sōdanshimasu` into `sdanshimasu`. Vowel
  length is phonemic, so that is data loss rather than cosmetics.
- **Hand-rolled geometry is not automatically safer.** A first attempt with too loose an
  x-tolerance gave かけます the romaji `harimasu`, an off-by-one that also looked fine.

**Exclude a lesson rather than emit a scrambled one.** That is why `jp_lessons.json` lists missing
lessons and the vocabulary screen states the gap. Recovering them needs the slide-deck table
extractor, the same piece of work that would unlock grammar for the early lessons.

### Why there is no romaji

The sheets print the hiragana or katakana word, its romaji and a gloss **with no labels**, so
position does not tell you which Latin string is which. The extractor romanises the word itself
and uses that *only* to identify and discard the printed romaji. Whatever is left is the gloss.
The discard was not complete, so `pipeline/jp/vocab_clean.py` drops a gloss's leading token when
it is the item's own reading in Hepburn romaji. The match is strict, so an English first meaning
(`watch, clock`) stays.

That also disposes of the sheets' own defects, since their spelling is never kept:

| Sheet prints | Should be | |
| --- | --- | --- |
| `mīthingu` (ミーティング) | `mītingu` | ティ is *ti*, not *thi* |
| `yotē` (よてい) | `yotei` | the same file uses macrons for おう but not えい |

### Derived fields

The sheet never states these, and they make the list usable:

- **Verb group I / II / III.** Everything downstream depends on it. A verb whose ます form alone
  cannot decide its group (`しまいます`, `ふくしゅうします`) is flagged `groupUncertain`, and the UI
  badges it `I?` / `III?` rather than guessing.
- **Transitive / intransitive pairs.** Confusing the pair is the classic error at this level.

These were worked out by hand and do not yet cover every lesson. Deriving the rest is open work.

## Speaking practice

### 🚨 ASR tells you WHAT was said, not HOW WELL

This section is about the vocabulary speaking screen, which still listens with `speech_to_text`.
The grammar speaking drill scores by sound through Azure instead (see above).

`speech_to_text` returns a transcript. A correct transcript means the learner produced something
recognisable. The recogniser will happily normalise a bad pronunciation into the right word. Free
ASR therefore buys **spoken recall practice, not pronunciation assessment.** Do not label it as the
latter in the UI.

This bites harder in Japanese than most languages: **vowel length is phonemic.** `おばさん` /
`おばあさん` and `ここ` / `こうこう` are different words, and the recogniser's language model will pick
the likely one and *hide* the learner's error, which is the feedback they most need.

Scoring how well something was said needs a pronunciation service. The grammar speaking drill uses
Azure Pronunciation Assessment, which supports `ja-JP` and returns overall, per-word and
per-syllable scores. Speechace and ELSA are the alternatives. ⚠️ Verify current pricing at the time
rather than trusting a remembered figure.

### Kanji transcripts

Android ASR often returns kanji (`貼ります`, or a whole sentence in kanji) while the expected text
is hiragana (`はります`). The phone has no reading dictionary, so the vocabulary speaking screen
hands `judge()` in `speech_service.dart` a word's kanji spellings from EDICT2 to compare with. The
grammar speaking drill no longer goes through `judge()`: Azure scores the sound against the
hiragana, so a kanji transcript never arises there.

A card can also carry speech-only kanji forms, in the `speech` list of its word in
`jp_lessons.json`. Each form is written with its readings, and it may use any kanji. The headache
card reads `いたいです` with the context `あたまが` and has no kanji spelling, so its forms are
`頭{あたま}が 痛{いた}いです` and `痛{いた}いです`. `pipeline/jp/publish.py` drafts the forms
(`publish_word_speech`) from the word file's single spellings and from
`pipeline/jp/speech_spellings.json`, which holds the spelling of a word the word file gives none.
The screen passes the forms to `judge()` with the kanji spellings. `judge()` takes each kanji word
of such a form in its kanji or in its reading, so `頭がいたいです` matches too. No screen prints a
speech-only form.

`judge()` runs both sides through `normalise()` first, so spacing and 。 in a kanji version do not
turn an exact match into a partial one.

An exact match with the hiragana or a kanji form is `correct`, a partial match is `close`, and a
transcript it cannot compare is `unverified`. The UI shows what was heard and lets the learner
decide. **Being unable to check is not the same as being wrong**, so no correct answer is ever
marked wrong. The screen writes an attempt graded from the transcript's verdict on the Say-it
track, so it never counts toward mastery (plan 2026-11-06, PIN-2). The learner's own Got it,
Missed it or skip counts as before. Only Azure scoring counts a spoken answer (see "Say cards and
spoken answers").

### 🚨 flutter_tts: bind a VOICE, not a language

`flutter_tts`'s web `_setLanguage` is:

```dart
void _setLanguage(String language) {
  var targetList = synth.getVoices().toDart.where((e) => e.lang.startsWith(language));
  if (targetList.isNotEmpty) {        // silently does nothing when empty
    utterance.voice = targetList.first;
  }
}
```

Browsers fill `getVoices()` **asynchronously**, so calling `setLanguage` during init finds an empty
list, binds no voice, and the utterance keeps the default English one. Chrome is then handed
Japanese text to read with Microsoft David and produces **silence with no error anywhere**.

Fix: wait for the voice list (retry), find a `ja` locale, and call **`setVoice({name, locale})`**.

Second, latent: do **not** `stop()` immediately before `speak()`. `_stop()` calls `synth.cancel()`
whose state change arrives on a later event, and `_speak` refuses to run unless the state is
*already* stopped, so the speak is silently eaten. The first tap works, because the initial state
is stopped. Every tap after it breaks.

**Method that found it, not the guesses that didn't.** Three code changes against hypotheses all
failed. A ten-line static HTML page calling `window.speechSynthesis` directly settled it in one
click: the browser spoke Japanese perfectly, which proved the platform was fine and the fault was
ours. Isolate the layer before editing the code.

On Windows there are two speech registries, `Speech` (SAPI5, what Chrome reads) and
`Speech_OneCore`. A language-pack install often lands voices only in OneCore, where Chrome cannot
see them, so a voice can look installed in Settings and be unusable. Chrome caches the voice list
at startup, so a newly installed voice needs a full browser restart, not a refresh.

### 🚨 speech_to_text reports amplitude on mobile only, so the web needs its own tap

`onSoundLevelChange` comes from the Android and iOS implementations and **never from the web
one**. The Web Speech API has no such callback, so there is nothing to fix in `speech_to_text`.
Chrome is the platform this app is developed on, so a listening animation driven by that callback
is **flat on the only screen it gets iterated against**.

The fix is `lib/components/pages/quiet_room_practice/mic_level_web.dart`: open a second
`getUserMedia` stream, run it through an `AnalyserNode`, and take RMS off the time-domain buffer.
Chrome permits several consumers of one microphone, so it coexists with recognition.

Two decisions worth keeping:

- **RMS, not an FFT,** even though the FFT is free once the analyser exists. Mobile can only ever
  supply one scalar, so a real spectrum on web would make the same widget look different on the
  two platforms. One amplitude number feeds one renderer everywhere.
- **No new dependency.** `package:web` is only a transitive dependency of the Firebase plugins,
  and depending on it directly would be a promise not made (S11), so the four interfaces needed
  are declared with `dart:js_interop` instead. That needs a **Dart 3.3 floor** for extension
  types.

Failure stays honest: if the permission is refused or there is no input device, `start()` returns
false, the level stays 0, and the indicator holds its still state. `cancel()` must tear the tap
down as well as the recogniser, or the browser's recording indicator stays lit after Stop.

### Type-it where the browser cannot record

The say-it cards (the speak drill, the Say-it sentence, the say card and the word card) record
the learner, and Azure scores the audio. So they gate on the recording path, not on Web Speech
(plan 2026-11-19, Task 9, PIN-6; operator ruling 2026-11-21). `SpeechService.checkRecordingSupport`
asks the page once per run, through `speech_support_web.dart` (`dart:js_interop`, no new
dependency): `navigator.mediaDevices.getUserMedia` and a `MediaRecorder` global mean `works`, and
either one missing means `noRecorder`. Firefox records and has no recogniser, so it keeps spoken
say-it cards.

Where the answer is not `works`, the say-it cards show the type-it form in place of Say it, and no
answer goes out on a spoken probe. A say card's typed answer goes on the probe it twins, graded
only where that twin is a type-it card, so typing never earns a say credit. There only a match of
the say card's own answer (the whole sentence for a grammar card, after spacing, punctuation and
katakana are folded) is a scored clear, which earns a credit in the twin's format. Any other
answer asks Got it or Missed it, because the say card does not carry the twin's accepted forms:
a typo or an accepted form never writes wrong by itself, and only the learner's Missed it is a
miss (operator ruling 2026-11-21). The phone always answers `works`.

The Web Speech probe is kept, and no screen reads it yet. The Practice screen's `listenOnce` runs
on the recogniser without consulting it, and a recogniser error there still downgrades it. A browser
may have no `SpeechRecognition` at all (Firefox), or one that cannot take `ja-JP`.
`speech_to_text` cannot tell: its web `locales()` returns only the recogniser's own `lang`, which
is empty until set. So `SpeechService.checkSpeechSupport` asks the page once per run:

- no `SpeechRecognition` or `webkitSpeechRecognition` global: `noRecognizer`;
- the recogniser's static `available({langs: ['ja-JP']})`, where the browser has it, answering
  `unavailable`: `noJapanese`;
- anything else, a browser without `available()` included: `works`. A recogniser that then
  reports `language-not-supported`, or will not start, downgrades the answer. That never changes
  the recording answer.

### The listening indicator is a visualiser, and the genre lies by default

`listening_bars.dart` is a symmetric bar row, the shape of podcast and voice-recording
visualisers. Those references are **loops**: they animate on a timer over a finished recording,
whether or not anyone is speaking. This one must not, so silence collapses every bar to a flat row
of small dots.

The **amount** of movement is measured amplitude. The **spread across the bars is invented**, from
a fixed per-bar envelope and phase offset, because one scalar is not a spectrum. That is why the
bars may never move while the scalar is zero: the shape is decoration, the presence of motion is a
claim.

🚨 `live` must be **discovered, not declared**. A constructor flag is read once at mount, before
the first level arrives, so it stays false and the indicator never wakes, even on Android. This has
been the bug twice.

## Open work

- **Grammar and vocabulary for the early lessons:** needs the slide-deck table extractor. The
  Minna decks carry grammar tables (`ていねいけい` / `ふつうけい` against affirmative, negative,
  present and past) that defeat linear extraction.
- **Tune the pronunciation cutoffs:** `correctCutoff` and `closeCutoff` are first guesses. Read the
  drill's Recent scores after real attempts and adjust them. The first live Azure call, on the
  phone and on the web, also waits on the operator setup in
  `docs/plans/2026-10-27-azure-pronunciation-check.md` (Deferred validations).
- **Review the drafted particle sentences:** the sentences in
  `pipeline/jp/particle_sentences.json` are AI-drafted and judge-checked, and they stay marked
  `reviewed: false` until Mark reviews them (plan 2026-11-06, PIN-4).
- **Privacy statements for the Azure check:** before the release build, update the privacy policy,
  the store data declarations and the `NSMicrophoneUsageDescription` and
  `NSSpeechRecognitionUsageDescription` strings in `ios/Runner/Info.plist` to say a recording goes
  to Microsoft Azure Speech through the scoring function. The speech-recognition string still says
  the app does not score how well you said it. `docs/plans/2026-10-27-azure-pronunciation-check.md`
  carries the item under Notes / conscious deviations.
- **Checks that need the phone:** run them after the release install.
  `docs/plans/2026-10-24-japanese-typing-kanji-speaking.md` and
  `docs/plans/2026-11-06-jp-tutor-loop.md` list them under Deferred validations.
- **Tune the daily practice against real use:** the screens above are the shipped shape, and what
  waits is measurement. The per-kind answer estimates in `kCostSeconds` (`plan_builder.dart`)
  are guesses until the Study record page holds enough measured answer times to retune them by
  hand. Whether a week of real daily practice feels about the target length, brings new words each
  day and never piles up surprise checks is read on the phone.
  `docs/plans/2026-11-30-learning-mastery-build.md` lists this check under Deferred validations.

## Regenerating the vocabulary file

The vocabulary extractor is not committed. It was run from a session scratchpad. If it is worth
keeping, `scripts/` is its home. Behaviour to preserve:

1. Group each page into its Japanese word plus trailing Latin strings.
2. Romanise the word, drop any Latin string that matches it, and keep the remainder as the gloss.
3. Prefer the Langoal sheet when both families cover a lesson.
4. **Exclude a lesson rather than emit a scrambled one.** A stated gap is honest. Wrong
   vocabulary teaches the wrong thing, and nothing later can catch it.

🚨 **After any re-extraction, run the clean-up pass**: `python pipeline/jp/vocab_clean.py`. It is
committed and it is the step after the extractor, because the extractor's own defects are fixed
there, not in the extractor. It turns a hyphen in a reading into ー, moves a bracketed or
parenthesised part of a reading into `context`, drops a leading gloss token that is the
reading's own romaji, and gives every word its `id`. The file's header lists every fix. The pass
is idempotent, so running it twice changes nothing, and its tests under `pipeline/jp/tests/`
check both that and the cleaned asset. Then run `pipeline/jp/publish.py` so the catalog counts
follow the new word list.
