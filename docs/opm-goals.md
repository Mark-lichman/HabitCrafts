# OPM: Goal Pursuing

Three OPDs in `opm-goals.drawio` (page tabs at the bottom of draw.io), from plan 2026-12-09
starter tree, Task 9 (D4, End state 5):

- **SD — Goal Pursuing**: big goal, small goal (a skill) with its gate and roots, small goal
  setup, skill status, "I did it", and the two in-zoomed processes.
- **SD1 — Starter Tree Building**: the starter tree module (`lib/quiet_room/goals/starter_tree.dart`)
  with its four templates. It is template data with no review screen: the starter tree screen,
  its route and its Save are retired (plan 2026-12-26, Task 3.1), so the module only proposes
  and nothing saves from it.
- **SD2 — Live Syncing**: one account open on the phone and the web. Each app reloads the course
  when the manifest changes, shows a goal saved on the other device, and pulls an answer given
  on the other device, with no restart and no resume.

The OPL sentences below are the spec. The diagram is generated from `opm-goals.gen.js`:
run `node docs/opm-goals.gen.js`, never hand-edit the `.drawio`. `test/opm_goals_sync_test.dart`
keeps them in step with the starter tree:

- the committed `.drawio` equals a fresh run of the generator,
- each template process names its template id in its cell style as `opmTemplate=<id>`, and those
  ids equal `StarterTemplate.values` in `starter_tree.dart`, one box per template, titled with its
  label, each yielding **Proposed Skills**, each picked by **Starter Template** through an
  instrument link,
- **Big Goal**, **Course** and **Study Record** are drawn only as instrument links, on every page:
  the starter tree reads them and uses none of them up. **Course Files** is drawn only as an
  instrument link too: course reloading copies a file and leaves it in place. **Course Cache**
  draws no link out, because **Lesson Catalog** drops its files through **Course Reloading**,
- every link but an aggregation link, consume and result links included, has a process at one
  end: no procedural link joins two objects,
- every process box is named in bold in an OPL sentence below,
- the **Day Placing** sentence and its box state the covered-skill rule: which small goals count
  (active and not done, locked or not), that a later skill gates on the existing small goal and
  on the left-out skill's own gate and starts after its end day, and that the kanji waiting skill
  is left out when an existing small goal waits on kanji items.

No process here runs on a server or calls an AI model. A grey ellipse is our own code (the app, or the
course upload script), an orange ellipse is the learner.

## SD — Goal Pursuing

OPL sentences:

1. **Learner** handles **Big Goal Setting**, which yields **Big Goal**: the why, the end state
   with its due day, the check-in weekday, an if-then, and an optional pace (practice days a week and
   a size estimate). An older big goal with no pace still reads.
2. **Big Goal** can be active, paused, dropped or complete.
3. **Starter Tree Building** requires **Big Goal**, **Course**, **Study Record** and the
   **Small Goals** of the same **Big Goal** that are active and not done, locked or not (a skill
   they cover is left out, see SD1 sentence 8). It yields a proposal that no screen shows and
   nothing saves, so it yields no **Small Goal**. It zooms into SD1.
4. **Learner** handles **Small Goal Setting**, which yields one **Small Goal** at a time, by hand.
5. **Small Goal** consists of a can-do, its tools (items), a key phrase, 3 success questions,
   its days, **Gate** and **Roots**. **Gate** lists the small goals that must be done first.
   **Roots** are the core skills it builds: words, kanji, grammar, listening, conversation.
6. **Skill Status Judging** requires **Study Record** and changes **Small Goal** to locked while
   a skill in its gate is not done, growing while an item is in Learning, and ready when every
   item has left Learning. An item that a lesson merged into another word counts with that word
   (`goalItemState` in `lib/quiet_room/goals/goal_model.dart`).
7. **Learner** handles **Self-Assessing** ("I did it") on a ready **Small Goal**. It yields
   **Self-Assessment** and changes **Small Goal** to done.
8. **Live Syncing** affects the goal documents in Firestore (`users/{uid}/jp_goals`). It zooms
   into SD2, which also draws how it keeps the course and the study record in step.

## SD1 — Starter Tree Building

OPL sentences:

1. **Sheet Gathering** requires **Course** and **Study Record**. It yields
   **Open Lesson Sheets**: every word and grammar lesson sheet with an item still in Learning.
   A merged word counts as in SD sentence 6.
2. **Starter Template** is one of four, named by the caller of `starterTree`. No screen in the
   app calls it, so no learner picks one.
3. **Talk with a person** consumes **Open Lesson Sheets** and yields **Proposed Skills**: up to
   4 topic skills and a repair skill with no gate, a story skill gated on all of them, and an
   advice skill gated on the story skill.
4. **Read a book** consumes **Open Lesson Sheets** and yields **Proposed Skills**: kana reading,
   then each other sheet in lesson order, each gated on the one before, and a kanji skill gated
   on kana reading that waits, with no tools, until the course has kanji items.
5. **Pass an exam** consumes **Open Lesson Sheets** and yields **Proposed Skills**: the sheets of
   lessons 26 to 50 in lesson order, each gated on the one before, and a listening skill of
   hear-card words as a second root.
6. **Everyday talk** consumes **Open Lesson Sheets** and yields **Proposed Skills**: the word
   sheets of lessons 1 to 25, each with a spoken can-do, each gated on the one before.
7. **Starter Template** picks which one of the four template processes runs.
8. **Day Placing** consumes **Proposed Skills** and requires **Big Goal** (its due day and practice days
   a week). It yields **Starter Tree**: the skills one after another from today, each 2 to 6
   weeks at the pace. A skill past the due day ends on it if 2 weeks remain, and is left out if
   not, with every skill gated on it. A proposed skill with tools, all of them in the
   **Small Goals** of the same **Big Goal** that are active and not done, locked or not, is left
   out. A later skill gated on it gates on the existing **Small Goal** that holds any of its tools
   (on each that does) and on the left-out skill's own gate, and starts after its end day (the
   last one) and after each skill of that gate ends. The kanji waiting
   skill of a Read a book tree is left out when an existing **Small Goal** waits on kanji items.
9. **Starter Tree** is the end of the in-zoom: no screen shows it for review and nothing saves
   it. The starter tree screen, its review and its Save are retired (plan 2026-12-26, Task 3.1).
   A waiting kanji skill carries the gate id 'kanji items', which names no skill.

## SD2 — Live Syncing

OPL sentences:

1. **Course Pipeline** handles **Course Uploading**, which yields **Course Files** in Storage
   first and **Course Manifest** last.
2. **Course Reloading** listens to **Course Manifest**. When it changes, **Course Reloading**
   requires each changed file of **Course Files**, yields **Course Cache**, and makes
   **Lesson Catalog** drop its parsed files. Offline, the cached copy stays.
3. **Goal Saving** yields **Goal Documents**, from the phone or the web. A save replaces the
   whole document.
4. **Goal Listening** listens to **Goal Documents** and yields **Goal Snapshot**, so the goal
   screens redraw with a goal saved on the other device.
5. **Answer Recording** consumes an **Answer** given on this device and yields
   **Local Study Store** (`JpStore.recordAnswer`). **Answer Pushing** listens to its local
   writes and, after a short wait, yields **Study Events** in one sync.
6. **Answer Pulling** listens to **Study Events** newer than the sync cursor, leaves out this
   device's own pushes, and yields **Local Study Store**.
7. **Answer Pushing** and **Answer Pulling**, the study record listeners, stop before a sign-out,
   an account delete or an account switch wipes local data. **Course Reloading** stops its watch
   on a sign-out or an account switch. A goal listener of **Goal Listening** ends with its goal
   screen.
