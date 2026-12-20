# One app shell, and short paths to every Japanese learning task (DRAFT)

Plan 3 of 3. The roadmap is `docs/roadmaps/2026-12-16-lessons-tree-and-sheet-upload.md`. Plan 2,
`docs/plans/2026-12-16-sheet-upload-and-extraction.md`, lands first. This draft is not war-shaped
yet. Run `/war-strategy` on it after the prototype gate below.

**Status:** draft, 2026-12-19. Mark ruled the same day: plan 2 continues, and this work joins
the roadmap as the next plan.

**Evidence consumed**
- Code survey of `origin/integration/sheet-upload-and-extraction/phase-1` at `85407d0` (plan 2,
  Phase 1 in progress, no navigation change from `main` at `58fc7c1`) · read
- `lib/quiet_room/quiet_room_nav_bar.dart`, `lib/flutter_flow/nav/nav.dart`,
  `quiet_room_today_widget.dart`, `tonight_card.dart`, `quiet_room_japanese_widget.dart`,
  `quiet_room_library_widget.dart`, `lessons_path_widget.dart`, `lesson_page_widget.dart`,
  `lesson_session_page.dart`, `your_tree_widget.dart`, `item_detail_widget.dart`,
  `mastery_debug_widget.dart`, `session_widget.dart`, `you_widget.dart`, `all_goals_widget.dart` · read
- Design canvas "HabitCrafts Lessons and Daily Practice", version 1797467994-58ff, boards NavBar,
  LTHome, LTSheets, LTItem · read
- Plan 2 Phases 2 and 5 (Tasks 3, 4, 10, 11, 13, 14) · read, for shared files

## Context — the gap / problem

Paths are counted in taps from signed-in Today. Signed out, the app opens on the login.

- The signed-in app has one bar: Today, Goals, Library, Progress, You
  (verified: `quiet_room_nav_bar.dart:35-40`). It matches the canvas board NavBar.
- The Japanese home (`QuietRoomJapaneseWidget`, tabs Today, Lessons, Topics) has no link from any
  signed-in screen. Only a typed `/quietRoomJapanese` opens it (verified: its route name appears
  only in `nav.dart:232` and its own Sign in link, `quiet_room_japanese_widget.dart:694`).
- Topics search therefore has no link. Practice a topic opens only from a session card's
  "Look at the sheet" on a particle with no lesson (verified: `lesson_page_widget.dart:170-173`).
- Two lesson systems sit side by side and never link to each other (verified):
  - numbered lessons (第N課): `LessonsPathWidget` → `LessonPageWidget`, which holds Review these,
    Read the whole lesson, Word cards and, through the grammar screen, Speak this lesson;
  - sheet lessons (`L02.1`): the Today LESSON card and Your tree → `LessonSessionPage`.
- The item page opens from Today only through the Study record, a debug page
  (verified: `mastery_debug_widget.dart:548`).
- Lesson sessions have no Discuss with Mari toggle. Daily and extra practice cards do
  (verified: `session_widget.dart:1621`, nothing in `lib/quiet_room/lessons/`).
- Five tasks sit in faint text links under Today: three drills, Discuss with Mari and Study
  record (verified: `quiet_room_today_widget.dart:467-473`).
- Duplicates (verified):
  - Study record has three entries: Today, Progress, You.
  - Devices and Sign out sit on both You and the old profile page.
  - Library's "Japanese vocabulary" card opens the daily practice route. On a done day it
    shows "Done for today" with no extra practice (`review_page.dart:169-183`).
  - Library Lessons-tab Firestore rows have `onTap: null` (`quiet_room_library_widget.dart:315`).
- "See your tree" at a lesson's end uses `goNamed`, so Today drops off the stack
  (verified: `lesson_session_page.dart:246`).

### Current paths, ranked by use and value to learning

Frequency is an estimate from the app's design. The app records no usage data.

| Rank | Task | Taps now | Target |
|---|---|---|---|
| 1 | Daily practice, Start or Resume | 1 | 1 |
| 2 | Do the suggested lesson (LESSON card) | 1 | 1 |
| 3 | Choose another lesson | 2 | 2 |
| 4 | Speak a lesson | 5 | 2 |
| 5 | Read a lesson's grammar | 4 | 2 |
| 6 | Word cards | 4 | 2 |
| 7 | Look up a word or pattern | no link | 1 + typing |
| 8 | Mark for Discuss with Mari, outside a session | 3, via the debug page | 2 |
| 9 | Mark for Discuss with Mari, in a lesson session | no toggle | 1 |
| 10 | Open the Discuss list | 1, faint link | 1, on the practice card when the count is above 0 |
| 11 | Review a lesson's due items | 4 | 2 |
| 12 | Open an item and Practice now | 3, via the debug page | 2 from search or a lesson |
| 13 | Practice a topic | no link | 3 |
| 14 | Open Your tree and a lesson | 3 | 2 |
| 15 | Run a drill | 1, faint link | 2, in Library |
| 16 | Goal tree, I did it | 1 to 2 | no change |

## Prototype gate (before `/war`)

Mark asked to revise the prototype flows first. This gate runs on the design canvas, not in the
repo. `/war-strategy` reads its rulings.

1. Add a canvas page "Navigation and journeys" with these boards:
   - a flow map of ranks 1 to 15, now and target, with tap counts;
   - Today, with the Discuss count on the practice card and the quiet links gone;
   - Library as the study hub: Your tree, Lessons, Search and Practice tools;
   - one lesson page: Start lesson, then Grammar, Words, Speak and Review these;
   - Search results, with a Discuss toggle on each item row;
   - the item page reached from search and from a lesson.
2. Make the boards clickable, as the Play board is, so Mark can walk each journey.
3. Mark rules on the open decisions below. Each ruling becomes a D row.

**Gate status, 2026-12-19.** Steps 1 and 2 are done.
- Canvas "HabitCrafts Lessons and Daily Practice", page "Navigation and journeys" (version
  1797739195-b46c): boards NJMap, NJToday, NJTodayInfo, NJLibrary, NJSearch, NJLesson, NJItem,
  NJDiscuss, NJGuide, NJStart and NJOnboard, all clickable.
- The local prototype runs the same journeys on real lesson data: repo habitcrafts-prototype,
  branch `study/lessons-tree-sim` at `3dfeff4` (PR #21). Run `node scripts/serve.js` and open
  `app.html?x=student#/study`.
- The canvas and the prototype also draw the tree, not the flower (D21 in plan 2). Plan 2's
  Phase 5 builds that redraw, so this plan does not.
- Step 3 done: Mark ruled OD1 to OD11 on 2026-12-19.

## Open decisions (for the gate)

- **OD1 · One lesson system.** Does the sheet lesson page absorb the numbered lesson's Grammar,
  Words, Speak and Review these? Or does each sheet lesson link to its 第N課 page? Ruled 2026-12-19, as proposed: one
  page per sheet lesson, with the four as sections.
- **OD2 · Where search lives.** A Search chip in Library, or a search icon on Today's header?
  Ruled 2026-12-19, as proposed: Library chip, plus the icon on Today if the prototype walk shows a need.
- **OD3 · The orphan home.** Retire `QuietRoomJapaneseWidget` and delete `/quietRoomJapanese`?
  Ruled 2026-12-19, as proposed: yes, after its Topics and Lessons tabs move to Library.
- **OD4 · Drills.** Move the three drills to Library's Practice tools? Ruled 2026-12-19, as proposed: yes.
- **OD5 · Study record.** Ruled 2026-12-19: one entry, on Progress. Plan 2 Task 14 already
  builds it there, so plan 3 only removes the Today and You entries.
- **OD6 · Library's Japanese vocabulary card.** Remove it, since Today owns daily practice?
  Ruled 2026-12-19, as proposed: yes.
- **OD7 · Two views of one list.** Lessons and Your tree list the same lessons. Keep both?
  Ruled 2026-12-19, as proposed: yes. Lessons is the list, Your tree is the picture.
- **OD8 · Tree words.** Keep water and plant with plain words beside them, or plain words only?
  Ruled 2026-12-19, as proposed: keep both, as the prototype shows.
- **OD9 · One-screen start.** Onboarding becomes one question (What will you study?), then the
  first practice session (ruled 2026-12-19). Goals, the study habit, the tree and studied lessons are asked later, in place.
  Ruled 2026-12-19, as proposed: yes. This cuts the 9 screens plan 2026-12-11 shipped.
- **OD10 · Dots or ticks.** Onboarding says dots, the rest of the app says ticks. Ruled 2026-12-19, as proposed: ticks.
- **OD11 · Shaky.** Topics shows Shaky, but the current rule never sets it. Ruled 2026-12-19, as proposed: drop it.

## Pivotal constraints

- Everything in plan 1's and plan 2's Pivotal constraints holds.
- The bar stays Today, Goals, Library, Progress, You. Tabs switch with `goToQuietRoomTab`.
- No change to the replay fold, the mastery rule or the event log. This plan moves entry points.
- The app is not live and Mark is its only user (ruling, 2026-12-20). Retired routes, screens
  and fields are deleted, with no redirects, step migrations or old-data readers. Mark's own
  account must still load after each phase.

## Draft phases

The task split below is a sketch. `/war-strategy` writes Files, Done when and deps per task.

### Phase 1 — One shell
- Move Topics (search and browse sets) into Library as a Search chip (OD2).
- Move the numbered lessons list into Library's Lessons chip, and drop the dead Firestore rows.
- Delete the Japanese home and its route (OD3).
- Remove Library's Japanese vocabulary card (OD6).
- Make "See your tree" at a lesson's end push, so Back returns to Today.

### Phase 2 — One lesson page
- The sheet lesson page offers Start lesson, then Grammar, Words, Speak and Review these, as
  one guided path with a Next at the end of each part (OD1).
- Speak this lesson leaves the grammar screen and sits on the lesson page.
- Each lesson row in Your tree and in Lessons opens this page.

### Phase 3 — Items and Discuss with Mari
- Add the Discuss toggle to lesson session cards, search item rows and lesson item rows.
- Item rows in search and on the lesson page open the item page.
- Today's practice card shows "Discuss with Mari (N)" when N is above 0.

### Phase 4 — Tidy the quiet links and duplicates
- Drills move to Library's Practice tools (OD4).
- Study record keeps one entry (OD5).
- Devices and Sign out leave the old profile page.

### Phase 5 — One-screen start and help in place (OD8 to OD10)
- Sign-up leads to What will you study?, then the first practice session. The other onboarding screens
  leave the first run; each question moves to the screen that needs it.
- An "i" beside each tree term opens a short note with a link to How your tree grows.
- One first-run tip on Today, shown once.
- Ticks replace dots in every learner string.

### Phase 6 — Ship
- Docs, the version bump, and a phone walk of ranks 1 to 15 against the target column.

## Relation to plan 2 (continue, then this plan)

Plan 2 continues unchanged. Its Phase 1 (rules, extraction, contract v2, eval) touches no
navigation file, so nothing here blocks it.

These plan 2 tasks edit files this plan also edits. All land first:

| Plan 2 task | Shared file | Effect on this plan |
|---|---|---|
| T3, T4 (Phase 2) | `your_tree_widget.dart`, onboarding entry | Add a sheet starts working. Phase 1 keeps it on Your tree. |
| T10 (Phase 5) | `quiet_room_library_widget.dart` | Removes the Week rows. Phase 1 rebuilds Library's chips on top. |
| T11 (Phase 5) | `item_detail_widget.dart` | The item page follows board LTItem. Phase 3 adds entry points only. |
| T13 (Phase 5) | `your_tree_widget.dart` | Your tree follows board LTSheets. Phase 2 changes only where a pill leads. |
| T14 (Phase 5) | `tonight_card.dart`, `quiet_room_japanese_widget.dart`, `all_goals_widget.dart` | Home follows board LTHome. Phase 3 adds the Discuss count to the card. |

Risk in plan 2: Task 14 lists `quiet_room_japanese_widget.dart`, the orphan home. A worker may
spend effort on a screen no learner reaches. Before Phase 5 runs, drop that file from Task 14,
or note that only `tonight_card.dart` matters for Home.

The cost of this order: ranks 4 to 9 and 11 to 13 stay awkward until plan 2 ships, an estimated
several days of runs.

## Done when (draft end states)

1. From signed-in Today, each task in the ranked table takes at most its target taps
   (a widget test walks each path).
2. `QuietRoomJapaneseWidget` and its route are gone.
3. Every lesson row, in Your tree and in Lessons, opens the one lesson page.
4. The Discuss toggle shows on every session card kind.
5. No learner path opens the Study record to reach an item.
6. A new account opens its first practice session after one choice past sign-up.
7. Each tree term on Today and Your tree has an "i" that opens its note.
