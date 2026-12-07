# Design update: one nav bar, reachable goals, and the designed progress marks

**Evidence consumed**, one row per linked artifact:
- Target design canvas "HabitCrafts Target Design" (claude.ai artifact MHCB8JeKMn992VthtRa2F8): 21 phone screens of the full journey, operator-approved 2026-12-07. This is the visual source of truth for every task; the older canvas below is history · read
- Design canvas "HabitCrafts Goals and Materials" (claude.ai artifact T1bTxEniMPj7aHEJnhg1Hn), rows 8 and 9 boards (MTQuestTree, MTQuestLog, MTPoints, MTMoments, FFGoalSet, FFAssess, FFItemPath, FFSkillDetail) and the canvas notes · read 2026-12-06
- `docs/learning-and-mastery-pathways.md` at `a415bcb` · read through the gap map
- Gap map of every board against `main` at `a415bcb` (Lead research pass, 2026-12-06) · read
- Phone screenshots of build 58 (Today, item page, practice result, say card) · read 2026-12-06

**Trials run**:
- None: no fork qualified.

## Context — the gap / problem

The Learning and Mastery build shipped the rules and the goal screens, but the app does not look or move like the design canvas (user).

- Only Today draws the Quiet Room bottom nav bar. Its Library, Progress and You items push the old FlutterFlow pages (`LibraryPageWidget`, `ProgressPageWidget`, `ProfilePageWidget`), which have no Quiet Room bar. So the footer disappears and those screens look old (verified: `_bottomNav` in `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart` at `a415bcb`).
- The goal screens exist (`/quietRoomGoals`, `/quietRoomGoalTree`, `/quietRoomSkill`, `/quietRoomGoalSetup`, `/quietRoomBigGoal`, `/quietRoomIDidIt`), but no in-app link reaches them except the milestone card (verified: git grep at `a415bcb`).
- Today still shows the habit card, "Add a habit" and the 14-day dots (verified: phone screenshot, build 58).
- Body text uses Figtree, and the design uses Schibsted Grotesk (verified: `_ui` in `lib/flutter_flow/flutter_flow_theme.dart` at `a415bcb`).
- The item page shows "Next review: <date>" and "Seen clear: 0 of 5", against the board rule "No dates, no countdowns" (verified: `item_detail_widget.dart` at `a415bcb`, FFItemPath board).
- The app has no tick dots per format, no check circles and no per-skill colour dots (verified: gap map).
- The goal screens are plain text and form layouts next to the boards (verified: gap map).

## Pivotal constraints

- No data model or wire schema change: `goal_model.dart`, `attempt.dart` and the Firestore shapes keep their fields (user).
- No server work: no new Cloud Function, no AI call (user).
- The learning and mastery rules in `mastery_rule.dart` stay as they are (user).
- The right-answer celebration (#319, branch `feat/right-answer-delight`) lands on `main` before this plan starts, so this plan builds on its result card (user).

## Resolved design tree

| # | Decision | Resolution | Source | Landing class |
|---|----------|------------|--------|---------------|
| D1 | Goals entry | A bottom tab: Today, Goals, Library, Progress, You. Goals opens the main goal's tree | (user) | PIN-1→end state 1 |
| D2 | Today | Retire the habit card, "Add a habit" and the 14-day dots. Show the main quest card in their place | (user) | PIN-2→slice (T1) |
| D3 | Tab targets | Library opens `/quietRoomLibrary`. Progress opens the quest log `/quietRoomGoals` with a Study record link. You opens a new Quiet Room page with Devices, Study record, Sign out and a link to the old profile page | (user) | PIN-3→slice (T1, T2) |
| D4 | Body font | Schibsted Grotesk across the whole app. Fraunces stays for headings | (user) | PIN-4→end state 4 |
| D5 | Scope | Board phases 1 to 3 only. Model changes, check-in, push reminders and server AI are a later plan | (user) | PIN-5→guardrail ‡ |
| D6 | Coffee boards | Not in this plan | (user) | PIN-6→non-goal |
| D7 | Sign out on the new You page | Reuse today's sign-out call path (`JpSyncHost.instance.signOut` then `authManager.signOut`), never a new one | [assumed: safest — if wrong: a second sign-out path skips the last sync] | PIN-7→guardrail ‡ |
| D8 | Milestone event and person, drafted success questions | Event and person need new goal fields, so they wait. Success questions and the if-then are drafted on the device from the chosen can-do | (user: no model change) | PIN-8→slice (T10) |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | `goal_tree_widget.dart` with no `goalId` shows the main goal | its doc comment at `a415bcb` | the Goals tab opens an empty tree | End state 1's test |
| A2 | The old profile page holds no step the new You page needs besides sign out and Devices | read of `profile_page_widget.dart` at `a415bcb` | a lost setting | the link to the old page stays on You |
| A3 | `google_fonts` serves Schibsted Grotesk on Android, iOS and web | Today's nav labels already use `GoogleFonts.schibstedGrotesk` | missing glyphs | End state 4's test and the phone check |

## Non-goals / deferred

- Goal creation with a proposed starter tree, grammar gates and grammar roots (target canvas row "Making a goal", model in `docs/opm-goals.md`). It needs model changes, so a later plan builds it.
- Main and side quests (a supports link on the big goal), grammar gates and grammar roots, gate picking in setup.
- The weekly check-in flow, push reminders, milestone event and person fields.
- `checkGoal` and `extractMaterial` Cloud Functions, the AddMaterial review screen, coach accept or revert.
- The coffee boards: Before coffee, Her voice, After coffee, Note to Mari. Monthly recap.
- Retiring the old FlutterFlow pages themselves. They stay reachable from You.
- Review findings of 2026-12-07 for later plans:
  - **Onboarding** (#327): a new account has no course, because the course is uploaded per account. Onboarding must give it one (a shared starter course, or the learner's own sheets), then set a first goal, explain the progress dots (#321), and ask for mic and notification permission.
  - **Beginner pathway** (#328): with no goal and nothing Studied, the first lesson teaches 2 new items a day (`kTeachPerDay`, an open operator call). Nothing on screen explains "Mark studied" or why the count is small.
  - **Sheet upload and extraction** (#329): only the operator's offline pipeline loads a course today. In-app capture, owner-only Storage writes, the `extractMaterial` function, the review screen, a home for learner-added items beside the read-only course files, and the extraction evals all remain.
  - **Starter tree data**: SD-G1 in `docs/opm-goals.md` needs grammar prerequisites and sheet topics in the published course, so the pipeline must emit them first.
  - **Screens with no target board**: the wrong-answer card ("Not quite. One more try"), Welcome back, Discuss with Mari, Study record, the lesson page and the topic page keep their current look.

## New domain terms · Recommended ADRs

- **Quiet Room nav bar**: the shared bottom bar (Today, Goals, Library, Progress, You) on every main screen.
- **Progress marks**: the shared widgets for tick dots per format, check circles and skill colour dots.
- ADRs: none.

## Commander's Intent

- **Purpose:** the app looks and moves like the design canvas, and every right answer that moves a word forward feels like progress. The right-answer card shipped in #319, and this plan carries the same marks onto the item page, the goal screens and the session end (operator, 2026-12-07).
- **Method:** one shared nav bar on every main screen, the goal screens restyled to rows 8 and 9 of the canvas, Schibsted Grotesk body text, the designed tick dots and check circles, and no dates on learning items.
- **Mechanism latitude:** widget structure, animation curves, where the shared widgets live inside `lib/quiet_room/`, and test fixture shapes are the implementer's choice. Substituting any of these mechanisms while the End states and binding guardrails hold is not a plan deviation and warrants no issue.
- **Binding guardrails:** no data model or wire schema change (PIN-5) · no server work · the rules in `mastery_rule.dart` stay as they are · sign out reuses today's call path (PIN-7) · no dates or countdowns on a learning item.
- **End state:**
  1. Today, Goals, Library, Progress and You all show the same Quiet Room nav bar, and Goals opens the main goal's tree · check: `/c/src/flutter/bin/flutter test test/quiet_room_nav_test.dart`.
  2. Today shows no habit card, no "Add a habit" and no 14-day dots · check: `/c/src/flutter/bin/flutter test test/quiet_room_nav_test.dart`.
  3. The item page and the result cards show no review date and no "Seen clear", and the item page shows tick dots per format and check circles · check: `/c/src/flutter/bin/flutter test test/item_path_marks_test.dart`.
  4. Body text uses Schibsted Grotesk and headings use Fraunces · check: `/c/src/flutter/bin/flutter test test/theme_font_test.dart`.
  5. The goal screens show the board elements: tree nodes with what they add, core-skill bars with Kanji, skill detail in three sections, and "I did it" as four pages · check: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart test/quest_log_test.dart test/skill_detail_sections_test.dart test/i_did_it_pages_test.dart`.
  6. The whole suite stays green · gate: all CI jobs.
  7. Every fill card whose item has a grammar point shows the plain title of the grammar point it practices, and never the answer · check: `/c/src/flutter/bin/flutter test test/fill_card_cue_test.dart`.
  8. A tap on a word in a card's sentence shows its English and marks the card hinted, and never shows the card's answer · check: `/c/src/flutter/bin/flutter test test/word_gloss_test.dart`.
  9. The goal screens, Today and the item page look like their boards on the phone · backstop: row 1.
  10. A Daily lesson card with one part shows its count once · check: `/c/src/flutter/bin/flutter test test/lesson_card_count_test.dart`.

## Build order (for /war)

Phase 1 (Tasks 1 to 5, 13 and 14: nav bar, Today, You page, font, item page marks, fill card cue, lesson card count) → Phase 2 (Tasks 6 to 9 and 15: goal screens visual pass, word taps) → Phase 3 (Tasks 10 to 12: moments and goal setup).

## Phase 1 — A way in, and the designed marks

### Task 1: Shared nav bar and Today
- Files: new `lib/quiet_room/quiet_room_nav_bar.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, `lib/quiet_room/goals/all_goals_widget.dart`, `lib/quiet_room/goals/goal_tree_widget.dart`, new `test/quiet_room_nav_test.dart`, `test/quiet_room_today_links_test.dart`, `test/quiet_room_today_tonight_test.dart`
- Plan slice: match the Today and nav bar screens of the target design canvas. Move `_bottomNav` out of Today into a shared Quiet Room nav bar with five items: Today, Goals (`/quietRoomGoalTree`, main goal), Library (`/quietRoomLibrary`), Progress (`/quietRoomGoals` with a Study record link to `/quietRoomStudyRecord`), You (the page from Task 2, route name only) (PIN-3). Put it on Today, the goal tree, the quest log and the Library. Tabs switch with `goNamed`, not `pushNamed`, so the back stack does not grow. On Today, retire the habit card, "Add a habit" and the 14-day dots (PIN-2), and show the main quest card in their place: the main goal's name, "N of M skills done", the ready skill when one is ready ("Food talk is ready"), and a tap that opens the tree. Empty states (review 2026-12-07): with no big goal, the Today card reads "Set your first goal" and the Goals tab shows the same call to action, both opening `/quietRoomBigGoal`. Neither screen is ever blank. Keep the Daily lesson card and the quiet links. Update the Today tests that assert the habit card.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_nav_test.dart test/quiet_room_today_links_test.dart test/quiet_room_today_tonight_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 2: The You page
- Files: new `lib/quiet_room/you_widget.dart`, `lib/flutter_flow/nav/nav.dart`, new `test/you_page_test.dart`
- Plan slice: a Quiet Room page at `/quietRoomYou` with the account name, Devices, Study record, Sign out and "Account and community", which opens the old profile page (PIN-3). Sign out runs the same calls as the old profile page, in the same order, with the same dialogs (PIN-7). Register the route in `nav.dart`. The page shows the shared nav bar once Task 1 lands.
- Done when: `/c/src/flutter/bin/flutter test test/you_page_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [1]
- target repo: superproject

### Task 3: Schibsted Grotesk body text
- Files: `lib/flutter_flow/flutter_flow_theme.dart`, new `test/theme_font_test.dart`
- Plan slice: set the body, title and label font to Schibsted Grotesk, and keep Fraunces for display and headline. Update the mapping comment. The test reads the theme's text styles and asserts both families.
- Done when: `/c/src/flutter/bin/flutter test test/theme_font_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 4: Progress marks
- Files: new `lib/quiet_room/progress_marks.dart`, new `test/progress_marks_test.dart`
- Plan slice: shared widgets drawn from the FFItemPath board: tick dots per format (filled sage `#456C51`, empty ring, dashed for a format the item lacks), check circles (28 px, filled blue `#2F5675` with a check mark, dashed while waiting), state chips ("Learning", "1 of 3 checks", "Mastered") and skill colour dots. Read every colour from the Quiet Room tokens in `lib/flutter_flow/quiet_room.dart`. Each widget carries a semantics label, for example "Say: 1 of 3".
- Done when: `/c/src/flutter/bin/flutter test test/progress_marks_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 5: Item page path
- Files: `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`, `lib/components/pages/quiet_room_mastery/topic_page_widget.dart`, new `test/item_path_marks_test.dart`, `test/item_detail_test.dart`, `test/lesson_page_test.dart`, `test/topics_widget_test.dart`
- Plan slice: follow the FFItemPath board. Remove "Next review: <date>" and "Seen clear: N of 5". In Learning, show the tick dots per format and "One tick a day per format, only when you answer without help. N to go." While the item waits for a check, show the check circles and "The next comes on a day you do not know." Once Mastered, show "You know <word> for good." When the item is a tool of an open skill, show "Part of: <skill>" linking to that skill's detail, computed from the goals already loaded (no model change). Keep the #319 result card, and drop its "Next review in N days." line (#324). Also make `nextReviewLine` in `topic_page_widget.dart` show no date, so the topic page, the lesson page and the topics list rows drop "Next review: <date>" too (operator, 2026-12-07). The debug study record keeps its dates.
- Done when: `/c/src/flutter/bin/flutter test test/item_path_marks_test.dart test/item_detail_test.dart test/lesson_page_test.dart test/topics_widget_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: [4]
- target repo: superproject

### Task 13: Every fill card names what it practices
- Files: `lib/components/pages/quiet_room_mastery/probe_widgets.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, new `test/fill_card_cue_test.dart`, `test/session_widget_test.dart`
- Plan slice: a fill card can have more than one correct answer. For example, きょうは しごとが やすみ＿＿。 takes ます as well as the target なんです (operator report, 2026-12-06). So every fill card shows its target up front, free: the grammar point's plain title from the catalog (for example "〜んです: giving a reason") under "Fill in the missing part". The cue never shows the answer, and it reveals less than "Show grammar hint", which stays the paid hint (a right answer after it earns no tick). "Show English" keeps its current rule. A card whose item has no grammar point shows no cue line. Also drop the "Next review in N days." line from the session result card (#324).
- Done when: `/c/src/flutter/bin/flutter test test/fill_card_cue_test.dart test/session_widget_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 14: The Daily lesson card counts once
- Files: `lib/components/pages/quiet_room_mastery/tonight_card.dart`, new `test/lesson_card_count_test.dart`
- Plan slice: when the lesson holds only one part, the parts line shows it once, for example "4 cards: 2 new items to learn", not "4 cards: 2 new (4 cards)" (#323). With several parts, keep the full form.
- Done when: `/c/src/flutter/bin/flutter test test/lesson_card_count_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 2 — The goal screens, as drawn

### Task 6: Quest tree
- Files: `lib/quiet_room/goals/goal_tree_widget.dart`, `test/goal_tree_test.dart`
- Plan slice: follow MTQuestTree. Each skill node shows one bar and what it adds ("adds 3 Grammar, 1 Conversation") from the existing points data. A done node shows its date, the feeling picked in "I did it" and a "you said" tag. A ready skill gets the gold outline and an inline "I did it". A locked skill stays dashed with "Opens after …". Add "+ New small goal" at the bottom. Use the progress marks from Task 4.
- Done when: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 7: Quest log and core skills
- Files: `lib/quiet_room/goals/all_goals_widget.dart`, `lib/components/pages/quiet_room_mastery/core_skills.dart`, new `test/quest_log_test.dart`
- Plan slice: follow MTQuestLog. The core skills panel shows a bar per skill with its real units (Words and Grammar as Mastered and studied per the spec's Points section, Listening and Conversation as N of 10), adds Kanji, and shows a "Next: …" line per skill. The quest list keeps the main goal first. Keep `core_skills.dart`'s counting rules as they are, and only add what the panel reads.
- Done when: `/c/src/flutter/bin/flutter test test/quest_log_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 8: Skill detail
- Files: `lib/quiet_room/goals/skill_detail_widget.dart`, new `test/skill_detail_sections_test.dart`
- Plan slice: follow FFSkillDetail. Three grouped sections with counts: Mastered, Waiting for a check, Learning. Show the key phrase, the milestone, "N already yours" and a Patterns section for grammar. Learning items show W/S/H/P tick dots. Add a back link to the goal. "Practice them now" waits for Task 11.
- Done when: `/c/src/flutter/bin/flutter test test/skill_detail_sections_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 9: "I did it" as four pages
- Files: `lib/quiet_room/goals/self_assessment_widget.dart`, new `test/i_did_it_pages_test.dart`
- Plan slice: follow FFAssess. Four one-tap pages: your questions ("Yes" or "Not yet"), help and English, feeling, celebration. The starter feeling words are Nervous, Fun, Proud, Hard, Easy, Surprised and Close to her, plus "+ Add your own", saved where feelings save today. The celebration names the event, quotes the key phrase and the feeling, lists the +1 lines with skill colour dots, and ends on "Back to the quest". No confetti, no streak. Save the same fields as today's form.
- Done when: `/c/src/flutter/bin/flutter test test/i_did_it_pages_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 15: Tap a word for its English
- Files: new `lib/quiet_room/word_gloss.dart`, `lib/components/pages/quiet_room_mastery/probe_widgets.dart`, `lib/components/pages/quiet_room_mastery/session_widget.dart`, new `test/word_gloss_test.dart`
- Plan slice: in a Japanese sentence on a card, each word is tappable and shows its English in a small popup (#325). Sentences already space their words, so each chunk looks up the course word it starts with, after a trailing particle or verb ending is stripped. A chunk with no match is plain text. A tap never shows the card's own answer: the blank on a fill card and the target word on a recall card stay plain. A tap marks the card hinted, in every format, so a right answer after it earns no tick. This uses the existing hinted state, with no new field and no change to `mastery_rule.dart`. The result card then shows the #319 hinted line.
- Done when: `/c/src/flutter/bin/flutter test test/word_gloss_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Phase 3 — Moments and goal setup

### Task 10: Small goal setup in four steps
- Files: `lib/quiet_room/goals/goal_setup_widget.dart`, `test/goal_setup_test.dart`
- Plan slice: follow FFGoalSet. Four steps with their C-tags: pick the can-do, why (with the borrowed-why banner from the big goal), done looks like (3 "Did I" questions drafted on the device from the can-do, editable), and plan (end date, milestone date, a suggested if-then). End on a summary card. Recommendations show "N of its M already yours". No new goal fields (PIN-8).
- Done when: `/c/src/flutter/bin/flutter test test/goal_setup_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 11: Session end moments and "Practice them now"
- Files: `lib/components/pages/quiet_room_mastery/session_widget.dart`, `lib/quiet_room/goals/skill_detail_widget.dart`, new `test/session_moments_test.dart`
- Plan slice: follow MTMoments. The session end card leads with the goal line ("Food talk 31 of 40 · 9 to go"), then "Words +N today", the waiting count and the day's Mastered items. A core skill that crosses a level shows one level-up line. On skill detail, "Practice them now" opens a session of that skill's learning items, through the existing session entry.
- Done when: `/c/src/flutter/bin/flutter test test/session_moments_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

### Task 12: Skill done unlocks and the English trend
- Files: `lib/quiet_room/goals/self_assessment_widget.dart`, `lib/quiet_room/goals/big_goal_widget.dart`, new `test/goal_moments_test.dart`
- Plan slice: the "I did it" celebration adds "Unlocks …" with the skills that open next and a "See the branch" link to the tree. The big goal page draws How much English as a small trend chart, oldest first, from the saved answers, in place of the text line.
- Done when: `/c/src/flutter/bin/flutter test test/goal_moments_test.dart`
- requiresTest: true
- requiresPackaging: false
- deps: []
- target repo: superproject

## Deferred validations (backstops)

1. The goal screens, Today and the item page look like their boards on the phone · why deferred: a visual match needs eyes on a real screen · runner: Mark, on the phone after each phase lands, with the canvas open beside it.

## Notes / conscious deviations

- The boards are 1280 px desktop pages, and the app runs mainly on a phone, so each task matches the layout intent and the components, not the pixel size.
- Task 2 waits for Task 1 because the You page shows the shared nav bar.
- Phases land in order, so a task may use any earlier phase's merged code (for example Task 6 uses Task 4's progress marks, and Task 12 edits Task 9's celebration) with no `deps` edge. A `deps` edge orders tasks inside one phase only, and no two tasks in one phase share a file.
- The font change in Task 3 also restyles the old FlutterFlow pages that read the theme. That is intended.

## Open decisions

None.
