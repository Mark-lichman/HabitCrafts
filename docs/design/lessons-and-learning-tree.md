# Lessons and the learning tree

Status: design for plan `docs/plans/2026-12-16-lessons-and-learning-tree.md`. Mark set these
rulings on 2026-12-16. The rules live in `docs/learning-and-mastery-pathways.md` ("Lessons" and
"Daily practice"). This doc shows how the screens carry them.

🚨 **Code owns every rule number.** This doc names constants, never their values. Tick counts are
`kFormatCreditsNeeded` in `lib/components/pages/quiet_room_mastery/attempt.dart`. Check windows are
`kCheckWindows` in `lib/components/pages/quiet_room_mastery/mastery_rule.dart`, and
`lib/components/pages/quiet_room_mastery/check_scheduler.dart` places each check inside its window.
The pathways doc lists the rest.

## Sources

The design canvas is "HabitCrafts Lessons and Daily Practice",
https://claude.ai/artifact/SMeTRiT3VZmqURRrVk43Bw, page "Round 3 and the learning tree" (version
1797460168-9de4). Its boards:

| Board | What it shows |
| --- | --- |
| Play | The playable prototype: a phone-width session with the live tree panel beside it |
| JourneyA, JourneyB | A learner's path from a new sheet through lessons and daily practice |
| R3New | The new card for an item |
| R3Hear | Hear and pick |
| R3Build | Build with tiles |
| R3Key | Fill the key |
| R3Table | Pick the marked cell |
| R3Role | Role-play, with voices labeled by role |
| R3End | The lesson end, "What grew" |
| LTSheets | The retired sheet tree: one branch per sheet, lessons as pills |
| LTItem | One item's tree, from Seed to Full tree |
| LTHome | Home: daily practice beside one lesson |
| LTStages | The item stages: Seed, Sapling, Young tree, Fruit, Full tree |
| R3Changes | What Round 3 drops and adds |
| Grow cards | The gain an answer shows |

The skill tree graphic is board BranchTree on the canvas "HabitCrafts Target Design". Each item
grows as its own small tree, from Seed to Full tree.

The OPM model is `docs/opm-sheet-extraction.md`: SD4 Lesson Building cuts the lessons, and SD6
Daily Choosing picks the day's new items and home's lesson.

## Lessons (D2, D3)

A lesson is a cut of one sheet's items, in the sheet's order. The cut aims at the lesson time
target, `kLessonTargetMinutes` in `lib/quiet_room/lessons/lesson_builder.dart` (Task 4). No lesson
runs past 15 minutes, the top of the target (`kLessonMaxMinutes`, #568):

- The cut keeps a pattern with the words its examples use while it fits one lesson.
- The cut splits only a pattern, table or example set too big for one lesson, across lessons.
- A short last lesson stands.
- A big sheet gives a few lessons.

A lesson teaches new items and feeds Learning, never Mastery:

- A first-run answer earns Learning ticks by the same rule as daily practice
  (`kFormatCreditsNeeded`, once per format per day, right with no help).
- A repeat earns nothing. It changes no tick and no check.
- No lesson answer counts as a surprise check.
- A lesson's first run ends when its last answerable try is answered. The `lesson_done` side
  event records it, so every device agrees which runs were first runs (D4).

The ADR `docs/adr/0001-lessons-feed-learning-practice-feeds-mastery.md` records why.

## Daily practice and the home pair (D10, D11)

Daily practice is the Mastery path. It adds new items only from unfinished lessons added in the
recent window, `kRecentLessonDays` in `lib/quiet_room/lessons/daily_choosing.dart` (Task 7).
Foundation items (conjugation ideas, verb pairs and table rows) sit on no lesson, so they pass
this filter (operator ruling 2026-12-17). The daily counts in `plan_builder.dart` stay. The daily
new-item count is encouragement, not a cap on lessons.

Home shows these cards (board LTHome):

- the daily practice card
- one lesson card: the oldest unfinished lesson with its items, minutes and source, and
  "Choose another"
- a separate Little tree card: the course's items by stage, each count beside its stage icon and
  name, with "See your Little tree"

Tapping the lesson card opens that lesson's session. The Little tree card shows while the course
holds a sheet.

## The tries (D7, D9)

A lesson runs these tries, by item kind (boards R3New to R3Role):

| Try | What the learner does |
| --- | --- |
| New card | Meets the item: the word, its meaning, audio and the sheet's picture |
| Pick the meaning | Picks the meaning from choices |
| Hear and pick | Hears the word and picks its picture or meaning |
| Build with tiles | Builds the example sentence from its phrase tiles |
| Fill the key | Types the key part of a pattern |
| Say it | Says the word or sentence aloud (a kanji gets Pick the reading instead) |
| Pick the reading | A kanji picks its reading among its on and kun readings, in place of Say it. It plays no voice |
| Pick the correction | Picks the right sentence over the sheet's wrong one. It plays no voice |
| Pick the marked cell | Picks the cell the sheet's table marks |
| Role-play | Answers a line, with each voice labeled by its role |
| Rule card | Reads the pattern's rule, one tap away |

Round 3 has no cartoon avatars, no match pairs and no odd one out (board R3Changes).

- **The answer sheet.** After each answer it shows right or wrong, the right answer and the gain.
- **The rule card.** Opening it during a try voids that try's tick.
- **The misses round.** Wrong answers return at the end. A misses-round answer right with no help
  earns the day's tick.
- **Look-alike pictures.** After an answer, each picture shows its word and meaning. Hear and pick
  does not skip look-alike pairs, so the labels teach the difference.
- **Voices.** This plan plays audio through the existing speech path and labels each voice by
  role. Role-cast Azure voices come in plan 2.

## The picture fallback (D8)

A try uses the sheet's own picture for the item when one exists. With no picture:

- the new card shows the word large
- hear and pick shows English choices

Generated pictures wait for plan 2.

## The learning tree (D5, D6)

Each item grows through five stages (board LTStages):

| Stage | Means | Drawn as |
| --- | --- | --- |
| Seed | Not met | A seed |
| Sapling | Learning | One leaf per format the item has. A leaf fills as its format earns ticks. |
| Young tree | Left Learning, waiting for checks | A young tree |
| Fruit | Surprise checks passed | One fruit per check passed, up to `kChecksToMaster` |
| Full tree | Mastered | A full tree |

Mark ruled on 2026-12-26 that these tree words are the design's stage names, the same names the
app shows. `stageName()` and `stageIcon()` in `lib/quiet_room/lessons/lesson_end_widget.dart` are
the one source of each name and icon. The stored `ItemStage` values keep their older names, so
saved data never changes.

Pills keep the skill tree's four states. Their fill differs by pill:

- A lesson pill fills by its items' Learning ticks, so a lesson visibly grows as it is answered.
- A skill pill still fills by its grown items. Grown means Young tree or further
  (plan 2026-12-30, PIN-8).

`lib/quiet_room/tree/learning_tree.dart` (Task 6) computes stages and fills from the fold. It reads
no store.

## Two trees, one design (#626, #493)

Mark ruled on 2026-12-26 that the app keeps two trees, and that both draw from one shared tree
layout: a trunk with branches on alternate sides. On 2026-12-27 he named them the Big tree and
the Little tree (plan 2026-12-26, PIN-20).

| Tree | Board | Trunk | Branches | Where |
| --- | --- | --- | --- | --- |
| The Big tree | BigTree | The north star | The goals that hold it up, and the fixed core skills | Goals tab |
| The Little tree | BranchTree | One shorter-term goal | Its skills, with that skill's lessons inside | Tap a goal on the Big tree |

- The Goals tab is the one tree page, at two zoom levels: the Big tree, then one goal's Little
  tree.
- Library > Lessons is where a learner sees and manages sheets. Each sheet lists its lessons, with
  a Studied switch and a menu. The page links to the Goals tab.
- Onboarding shows the new goal's Little tree empty, with a dashed goal gap and Add a sheet. It
  picks no skills, so board StarterTree retires.
- Board LTSheets retires as a page. Its pill states, legend and just-done ring carry over to the
  lesson pills inside a skill on the Little tree.
- The item stages and the item's own tree (board LTItem) stay as they are. The item page shows
  the item's own tree, from Seed to Full tree.
- Sheet extraction pulls the vocabulary, grammar and other elements from a sheet, and the two
  skill rules below put each one on a skill. The OPM diagram (Object-Process Methodology,
  `docs/opm-sheet-extraction.md` SD4 Skill Mapping) shows this mapping.

### How an item finds its skill

Each tree reads its own rule.

- **The Big tree keeps its fixed core skills** (plan 2026-12-26, PIN-18): Words, Kanji, Grammar,
  Listening and Conversation. An item joins one by its kind: a word to Words, a kanji to Kanji,
  a grammar pattern, sentence or table row to Grammar. Own-sheet items count by kind too. The
  Big tree gains no other skill.
- **The Little tree reads an AI sort at goal linking** (plan 2026-12-26, PIN-3). When the
  learner taps Link in the goal offer, an AI model names a small goal of the linked goals for
  each item, or none. An item with none goes to the sheet skill: one per sheet theme, named after
  the upload's title and shared by all its pages, with words and kanji under Vocabulary and
  patterns, sentences and table rows under Grammar. A failed or slow sort puts every item in the
  sheet skill, so a link never fails. The sheet skill shows on every linked goal's Little tree
  while a lesson sits in it, and always for a subject that is not vetted.
  A course item joins the small goal that lists its catalog id, the first in goal order if two
  list it (plan 2026-12-26, D3). A course item that matches no small goal joins no sheet skill and does not vote (plan
  2026-12-26, D3).
- **A lesson sits in one skill** (plan 2026-12-26, D2). A lesson takes the skill most of its
  items share. A tie goes to the tied skill that comes first in the lesson's item order, and the
  sheet skill votes like any skill.

### Subjects

Mark ruled on 2026-12-27 that each skill belongs to one subject (plan 2026-12-26, PIN-13).

- Only a vetted subject gets skill mapping. Japanese is the one vetted subject for now.
- A sheet in another subject still uploads. Its Little tree shows
  "Not yet available for this subject" with a Request button, and a tap saves a request under
  the account.
- A sheet with no subject reads as Japanese, and so do the course sheets.
- Every subject will ship its own Big tree. This plan builds the Japanese one only.

### Delete

Deleting a lesson, a sheet or the course moved to its own plan, with a sync design for deletes.
Issue #560 holds Mark's ruling and the confirm wording.

## The layout (D12)

The Play board pairs a phone-width session with the live tree panel.

- **Wide screens.** At the breakpoint and wider, the session sits at phone width with the tree
  panel beside it. The breakpoint is `kWideLayoutBreakpoint` in
  `lib/quiet_room/tree/session_layout.dart` (Task 9).
- **Phones.** Below the breakpoint, a tree button opens the same panel as a sheet.

The panel shows the sheet's lesson pill, the newest gains, then the session's items with their
stage track and leaves, with a "now" mark on the current try's item and leaf. The item list
scrolls on its own and keeps the "now" row in view. It updates after each answer.
Both the lesson session and daily practice use this layout. Daily practice spans many lessons, so
its panel shows no lesson pill.

## The lesson end

The lesson end, "What grew" (board R3End), shows:

- each item with its stage icon and its gains
- the lesson pill's new fill
- a note that daily practice continues from tomorrow
- Do it again, which grows nothing
- See your Little tree

### The skill and goal block (#675)

Plan 2026-12-30 extends What grew with a skill and goal block. It adds no new screen
(plan 2026-12-30, PIN-1). Its place on the screen is the build's choice. It answers how
the learner's tree grew from this lesson.

Words in the block:

- **Stage names** come only from `stageName()` in
  `lib/quiet_room/lessons/lesson_end_widget.dart`: Seed, Sapling, Young tree, Fruit, Full tree.
- **Grown** means an item at Young tree or further. A skill's count reads "N of M grown"
  (plan 2026-12-30, PIN-3).
- A skill's count reads each merged-away id through its partner, the same lookup the goal
  screens use (plan 2026-12-30, PIN-2).

Each answer below is Mark's ruling on one of the seven questions in #675. He ruled at the Phase 1
checkpoint of plan 2026-12-30, on 2026-12-31. Each Status names its row in the ledger of
WAR run 9c7f4a3c.

1. **What moved.** Ruled: one line per kind of stage move, in stage order, for example
   "9 Seeds became Saplings" and "1 Sapling became a Young tree". A line shows only for a move
   that happened. Reason: a count of moves reads faster than the item list, and the item list
   below still shows each item. Status: ruled by Mark on 2026-12-31 (RULE-1).
2. **Which skill grew.** Ruled: the skill the lesson sits in, the one most of its items
   share (plan 2026-12-26, D2). Its line shows the count before and after, for example
   "Weather talk: 18 → 20 of 32 grown". Items that sit in another skill get no line. Reason: a
   lesson sits in one skill on the Little tree, so the block names the same skill the learner
   sees there. Status: ruled by Mark on 2026-12-31 (RULE-2).
3. **Which goal.** Ruled: name the goal the skill belongs to, with its "N of M skills
   done" count. The count shows once, with no arrow, because only the learner's own "I did it"
   marks a skill done. If the lesson made the skill ready, a line says so: "Ready: I can
   name pets. Tell the app when you can do it." The Today card's ready line has the same form.
   Reason: the goal gives the lesson its purpose, and ready is the one goal change a lesson can
   cause. Status: ruled by Mark on 2026-12-31 (RULE-3). Mark ruled the ready line's wording on
   2026-12-31 (RULE-15).
4. **A small or zero change.** Ruled: when no item reached Young tree, the skill line
   shows its count once, with no arrow and no "+0". On a first run where no lesson item is at
   Young tree or further after the run, a line shows under it: "Not grown yet. Right answers on
   different days grow them, and daily practice brings them back." When any lesson item is
   grown, only the count shows, even if the item grew before this lesson. Mark ruled this
   trigger on 2026-12-31 (#675). Reason: most items need right answers on different days to grow
   (`kFormatCreditsNeeded`), so a lesson can end with none grown. The line also holds for items
   an earlier lesson planted that are still Saplings.
   Status: ruled by Mark on 2026-12-31 (RULE-4, with the #682 fix).
5. **Repeats.** Ruled: a repeat keeps its line "This was a repeat, so the tree stays as it
   was." The move lines are left out. The skill and goal lines show their counts once, with no
   arrow. A repeat does not show the "Not grown yet" line (Mark's ruling of 2026-12-31, #675).
   Reason: a repeated lesson changes nothing (`Source.lessonRepeat`), and the counts still
   tell the learner where the skill stands. Status: ruled by Mark on 2026-12-31 (RULE-5).
6. **Next step.** Ruled: keep See your Little tree as the main button and Do it again
   beside it. Add no Next lesson button and no Close button. The top bar's back arrow stays.
   Reason: the Little tree shows the skill that just grew and the next lesson pill in one place,
   one tap away.
   Status: ruled by Mark on 2026-12-31 (RULE-6).
7. **Sheet lessons.** Ruled: a lesson from the learner's own Japanese sheet shows the same
   block, with the small goal or the sheet skill its items joined at goal linking. When the
   lesson sits in no skill, the block shows the move lines only. That covers a sheet in a
   subject that is not vetted, a sheet with no linked goal, and a course lesson whose items
   match no small goal. Reason: the block never names a skill the Little tree does not show,
   and the Little tree already says "Not yet available for this subject".
   Status: ruled by Mark on 2026-12-31 (RULE-7).

## Adding a sheet: the wait (#562)

Mark ruled on 2026-12-26 that the wait while a sheet is read shows an animation, so a long wait
never reads as stuck.

- A seed grows into a sapling, on a loop.
- Under it, three step lines: Reading the pages, Finding words, Building lessons. The current step
  carries a mark, and a done step a tick.
- With Reduce Motion on, the sapling stands still and only the step lines change.
- The cap line and Try again stay as they are now.

## Adding a sheet: the flow (#562, #569, #570, #571)

Mark accepted these screens for plan `docs/plans/2027-01-01-sheet-upload-flow.md`. They are boards
26 and 28 to 33 of the private design canvas. Upload is still off in the app. It turns on only
after the final extraction test passes (plan 2027-01-01, PIN-4).

`firebase/sheet_functions/config.js` is the source of two numbers: the page cap (`PAGE_CAP`) and the
monthly limit of sheet reads (`MONTHLY_EXTRACTION_CAP`). The "up to 4 pages" in the Pages text states
the page cap, so the text changes when the cap does.

The process is in `docs/opm-sheet-extraction.md`: SD Sheet Adding, SD1 Sheet Extracting and SD7 Item
Reviewing.

### The screens

- **Step strip** on every screen: Pages, Crop, Read, Check, Save. A PDF skips Crop, and the strip
  then shows Crop as not done.
- **Pages.** Title "Your pages". Text "Take a clear photo of each page, or pick files from your
  phone. A sheet can have up to 4 pages." Each page shows its picture, its name ("Page 1") and
  Remove. Buttons: "Take a photo", "Pick a PDF or pictures", "Next: crop". Line: "We read PDF, JPG,
  PNG and WebP files. A PDF skips the crop step."
- **Format error**, on Pages. "We cannot read Lesson notes.docx." then "We read PDF, JPG, PNG and
  WebP files." then the fix. Word: "Save the Word file as a PDF, then pick the PDF." HEIC: "Save the
  picture as a JPG, then pick the JPG." Any other file shows the first two sentences only. Next
  stays off while no page exists.
- **Crop.** Title "Crop page 1 of 2". Text "Drag the corners so only the sheet is inside." Buttons:
  "Turn", "Whole page", "Next page".
- **Read (the wait).** Title "Reading your sheet". Text "Reading your sheet. This takes a minute or
  two, and you can leave this page." A seed grows into a sapling, on a loop. Three lines: Reading
  the pages, Finding words, Building lessons. The current line has a mark and a done line has a
  tick. With Reduce Motion on, the sapling stands still. The cap line and Try again stay as they
  are. Button: "Back to your tree".
- **Check.** Title "Check your sheet". One tab per page, and a page not read has the tab "Page 2:
  not read". The page picture shows a box for each part with a tag: Check on a part whose pair has
  no answer yet, Open on the chosen part, Tap on every other part. The chosen part's items sit under
  the picture, each with Fix and Remove. Text: "Tap a part of the page to see what we found there."
- **Check this pair**, only on a flagged part. "Two words sit side by side here, so their English
  may be swapped." Buttons: "Swap English", "It is right".
- **Failed page.** "We could not read page 2." then the reason text from the table below. Buttons:
  "Take a photo of page 2", "Pick another file", "Leave page 2 out". Text when another page is good:
  "Page 1 is safe. Your fixes there stay while we read the new page." A sheet with no readable page
  opens on this screen too.
- **Save.** Foot line "Your lessons: 1 lesson, 7 items. Page 2 is not in it yet." Button: "Looks
  right". It works while a failed page remains. It is off while the app reads a page again, and
  while no page is readable.

### Reason texts

The two board texts are word for word, and the other texts are defaults (plan 2027-01-01, A7). The
reason code comes from the reading, and the source comes from how the learner added the page.

| Code | Photo | Picture file | PDF page |
| --- | --- | --- | --- |
| `blurry` | The photo is too blurry, so we did not guess. Take it again in brighter light. | This picture is too blurry, so we did not guess. Pick a clearer copy. | This PDF page is too blurry, so we did not guess. Take a photo of the page. |
| `too-small` | The text in this photo is too small to read, so we did not guess. Move closer and take it again. | The text in this picture is too small to read, so we did not guess. Pick a larger copy. | The text on this PDF page is too small to read, so we did not guess. Take a photo of the page. |
| `unclear` | We could not read this photo, so we did not guess. Take it again. | We could not read this picture, so we did not guess. Pick another copy. | We could not read this PDF page, so we did not guess. Take a photo of the page. |
| `damaged` | We could not open this photo. Take it again. | We could not open this file. Pick another copy. | We could not open this PDF. Pick another copy, or take a photo. |
| `too-large` | This photo is too large. Take it again. | This file is too large. Pick a smaller copy. | This PDF is too large. Pick a smaller copy, or take a photo. |

If the learner picks a PDF with more than one page for a retake: "Pick a PDF with one page, or a
picture of the page."

## Outside the tree (#609, #559)

**Sign out lives on You only.** Mark ruled on 2026-12-26 that the profile page has no Log Out. Every
sign-out runs the last sync, the unsynced confirm and the web wipe first. A test fails if any
sign-out call in `lib` skips that path.

**Community stays out of the new design for now.** Mark ruled on 2026-12-26 that Chats, Groups and
Events get no tab and no row. The old screens stay reachable only by app link until a later plan
draws them.
