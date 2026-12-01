# Build the Learning and Mastery Pathways into the app (Japanese)

**Evidence consumed** (one row per linked artifact):
- `docs/learning-and-mastery-pathways.md` at `c3cf37f` (branch `docs/learning-mastery-pathways`, PR #249), "What changes in the shipped app" items 1 to 18 · read
- Code survey of `origin/main` on 2026-11-30: `lib/components/pages/quiet_room_mastery/` (`mastery_rule.dart`, `attempt.dart`, `plan_builder.dart`, `scheduler.dart`, `fsrs.dart`, `seed.dart`, `relaunch.dart`, `jp_store.dart`, `jp_event.dart`, `item_catalog.dart`, `probe_widgets.dart`, `session_widget.dart`, `item_detail_widget.dart`), `lib/quiet_room/lesson_catalog.dart`, `speech_service.dart`, `pronunciation_service.dart`, `quiet_room_japanese_widget.dart`, `lib/backend/schema/goals_record.dart`, `firebase/firestore.rules`, `firebase/storage.rules`, `.github/workflows/ci.yml`, `docs/standards.md` · read
- Issue #88 (closed 2026-11-19, last comment) · read
- The study prototype, branch `study/students` at `2b7e575` (local, not pushed): the daily lesson, extra practice, teach cards, goal tree, Sheets with Studied toggles · run in the browser
- Design canvas https://claude.ai/artifact/T1bTxEniMPj7aHEJnhg1Hn (v20), boards MTQuestTree, FFGoalSet, FFAssess, FFSkillDetail · read

## Context: the gap

The spec is the master (decided 2026-11-30). Where the app differs, the app changes to match. The app today runs a different rule and a different day:

- Mastered means 4 clears, the last one 21 or more days after the one before (verified: `mastery_rule.dart` `kClearsToMaster=4`, `kFinalGapDays=21`). The spec replaces it with Learning (3 right answers per format, 1 for pick, credit once per format per day) and Mastery (3 surprise checks in windows of 2 to 5, 5 to 12 and 12 to 21 days).
- The day plan has 5 sections: Warm-up, Repair, Due, Keep-sharp, New (verified: `plan_builder.dart` `buildPlan`). The spec has one daily lesson: New, then Practice, then Keep.
- There are no goals, no goal tree, no teach cards and no hear cards in the Japanese app (verified: code survey).
- Course material ships in the public repo: `assets/lessons/jp_lessons.json`, `jp_grammar.json` and 681 pictures (verified: `pubspec.yaml`, `lesson_catalog.dart`). The repo is public, and git history holds every version.
- Which lessons the learner studied is asked once at first launch and then lost: only one `seed` event per item remains (verified: `seed.dart`, `relaunch.dart`).
- An older app version throws on an event kind it does not know (verified: `JpEventKind.fromWire` in `jp_event.dart`). A new kind would stop sync on any device that has not updated.
- Issue #88 is closed. Recognition works. The open fault: `judge()` in `speech_service.dart` cannot match a transcript written in kanji, and listening stops too early (verified: #88's last comment).
- The Japanese home screen shows 14 session dots, which work like a streak (verified: `quiet_room_japanese_widget.dart`). The spec rules out streaks.

Mark wants all of this on `main` now, for Japanese only (user, 2026-11-30).

## Pivotal constraints

- One repo: `Mark-lichman/HabitCrafts`. Base branch `main`. PRs target `main`.
- Hand-written code follows `docs/standards.md` S1 to S13. A hand edit to a FlutterFlow-generated file needs a row in `docs/architecture/adopted-files.md` (S3).
- CI blocks on analyzer `error` findings, format, lint counts, `flutter test`, the Chrome tests, pipeline evals, speech function tests and the rules emulator suite (verified: `ci.yml`). `main` has no branch protection, so the team treats these as required by habit.
- The record is an append-only event log with pure replay (Plan 3, `docs/plans/2026-11-19-jp-web-sync.md`). Every rule change in this plan is a change to the replay fold, so it re-derives every item's state from history.
- New Firestore rules call `signedIn()`, never a bare `request.auth != null`.
- Never install on the phone before the PR's CI is all green.
- The Flutter binary on the dev machine is `/c/src/flutter/bin/flutter`.
- Say "hiragana" in app text, never "kana".

## Resolved design tree

| # | Decision | Resolution | Source |
|---|----------|------------|--------|
| D1 | Which rule wins where the app and the spec differ | The spec. The app changes. | (user) 2026-11-30 |
| D2 | Scope | Japanese only. The second subject, the kanji track and coach editing wait. | (user) 2026-11-30 |
| D3 | New event kinds and old devices | First ship a release that skips unknown event kinds and unknown templates. New kinds land only after that release is on every device. | (user) 2026-11-30, gap item 1 |
| D4 | Course material | Per account, never in the repo. After the move, rewrite the repo history once to remove it, as on 10/26. | (user) 2026-11-30, gap item 2 |
| D5 | Issue #88 | Not a blocker. The kanji-transcript match and the early stop become Task 9. | (user) 2026-11-30, gap item 3 |
| D6 | The 14 session dots | Removed. The home screen shows Mastered and studied instead. | (user) 2026-11-30, gap item 4 |
| D7 | Where goals live | Repurpose the Firestore `goals` collection, owner-only, and clear the old habit-label documents. | (user) 2026-11-26 |
| D8 | Surprise check days | Derived, not stored: a seeded pick from the item id and the day it left Learning, so every device replays the same days. | implementer, under D1 and the pure-replay guardrail |
| D9 | FSRS | Kept only to space Mastered items that resurface. It no longer decides Learning or Mastery. | implementer, under D1 |
| D10 | Studied lessons | A stored, editable fact: a new `studied` event per lesson change, last write wins. First launch writes the defaults (words 2 to 30, grammar 26 to 31). | spec item 12 |
| D11 | Exam sheets | A small goal with the exam date as its end date. No separate exam plan. | (user) 2026-11-30 |
| D12 | Life areas | Removed from the app. | (user) 2026-11-30 |
| D13 | AI goal checks (C1, C3, C6) | Behind a flag, off until the Anthropic key is confirmed in project secrets. The rule checks (C2, C4, C5, C7) ship on. | memory: key not confirmed 2026-11-26 |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Mark has no item Mastered under the old rule | [assumed: spec Mastery rule 9 says none reached it] | Some items lose Mastered on replay | Task 3 test prints the count from Mark's exported record |
| A2 | Mark is the only account with course material | [assumed: the student pilot runs in separate repos] | Other accounts need an upload path | backstop row 3 |
| A3 | Firebase Storage per-user paths and `cached_network_image` cover pictures offline | [assumed: both are already dependencies] | Task 18 adds a disk cache | End state 12's test |
| A4 | Every device can update before Phase 1 merges | [assumed: Mark's phone and the web are the only devices] | A stale device stops syncing | backstop row 1 |
| A5 | 681 pictures fit one first download on mobile data | [assumed: webp, about 20 MB in all] | First launch is slow on a phone | backstop row 3 |

## Non-goals / deferred

- The second subject and the multi-subject model (another agent owns it).
- The kanji track and the Little Prince goal.
- Coach comments and coach edits on goals.
- The "aggressive date" known gap: shares stay fixed.
- AI material extraction (`extractMaterial`).
- Groups: left as they are, to repurpose later.
- Romaji typing on the phone: Gboard's Japanese keyboard stays the input.

## New domain terms

- **Daily lesson**: the one capped session a day, New, then Practice, then Keep.
- **Extra practice**: a session after the daily lesson. It earns Learning credit and has no surprise checks.
- **Teach card**: the first card for an item not on a studied lesson. No credit.
- **Hear card**: audio only, pick the meaning.
- **Waiting**: an item past Learning, waiting for its next surprise check.
- **Studied lesson**: a lesson the learner marks as studied. Its items count as met.
- Recommended ADR: "Learning and Mastery replace the clears rule" (hard to reverse, re-derives every item).

## Commander's Intent

- **Purpose:** Mark studies Japanese in a daily lesson that moves him toward his goals, and the app shows his progress in units he proved (user).
- **Method:** ship a sync-safe release first, rewrite the replay fold to the two pathways, replace the plan builder with the daily lesson, add teach and hear cards, fix speech matching, add goals with the tree and the self-assessment, move course material to his account, then remove it from the repo history.
- **Mechanism latitude:** widget structure, the seeded random function, the cache for pictures, where goal screens sit in navigation, and the push mechanism for milestone reminders are implementer's choice.
- **Binding guardrails:** the event log stays append-only and replay stays pure · a device must never throw on an unknown event kind or template · a help (hint, look at the sheet, reveal) earns no credit and is never a miss · a speech failure is unscored, never wrong · surprise check dates are never shown · no streaks, no minutes, no XP anywhere · course material never enters the repo again · the phone keeps working offline.
- **End state:**
  1. A device skips an unknown event kind and an unknown template, and sync continues · check: `/c/src/flutter/bin/flutter test test/jp_event_test.dart` (prints `All tests passed!`).
  2. Learning: an item leaves Learning after 3 right answers in write, say and hear and 1 in pick, at most one credit per format per day · check: `/c/src/flutter/bin/flutter test test/mastery_rule_test.dart`.
  3. Mastery: 3 right surprise checks in the 3 windows make an item Mastered. A miss before Mastered returns it to Learning from zero. A miss after Mastered resets its checks to 0 and keeps the label · check: `/c/src/flutter/bin/flutter test test/mastery_rule_test.dart test/check_scheduler_test.dart`.
  4. Two devices replaying the same log get the same check days · check: `/c/src/flutter/bin/flutter test test/check_scheduler_test.dart`.
  5. The daily lesson: about 10 items, at most 2 new, New then Practice then Keep, Keep first when space is short, 2 places for studied words no goal uses · check: `/c/src/flutter/bin/flutter test test/daily_lesson_test.dart`.
  6. Extra practice opens after the daily lesson, trains only formats not earned today, and has no surprise checks · check: `/c/src/flutter/bin/flutter test test/daily_lesson_test.dart`.
  7. An item not on a studied lesson opens with a teach card, then a pick. The teach card earns nothing · check: `/c/src/flutter/bin/flutter test test/session_widget_test.dart`.
  8. A spoken answer in kanji that matches the item's kanji forms is right. A failure to hear is unscored · check: `/c/src/flutter/bin/flutter test test/speech_service_test.dart`.
  9. Studied lessons are stored, editable on Sheets, and change what counts as met on the next lesson · check: `/c/src/flutter/bin/flutter test test/seed_test.dart test/studied_test.dart`.
  10. A goal with small goals, gates and roots shows as a tree. "I did it" opens only when a small goal has nothing in Learning · check: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart`.
  11. Words and Grammar show Mastered and studied out of everything on the sheets. No session dots remain · check: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart`.
  12. Course material loads from the signed-in account, works offline after the first load, and no file under `assets/lessons/` remains · check: `/c/src/flutter/bin/flutter test test/lesson_catalog_test.dart` and `git ls-files assets/lessons | wc -l` (prints `0`).
  13. Only the owner reads or writes their goals and course material · check: `npm --prefix firebase/rules-tests test` (prints `# fail 0`).
  14. The whole suite stays green · gate: the CI `analyze-and-test` and `web-build-and-chrome-tests` jobs.

## Build order

Phase 0 (sync-safe release) → Phase 1 (rule core) → Phase 2 (session) → Phase 3 (home and counts) → Phase 4 (goals) → Phase 5 (course material per account) → Phase 6 (history rewrite and ship).

## Phase 0: Sync-safe release

### Task 1: Skip unknown event kinds and templates
- Files: `lib/components/pages/quiet_room_mastery/jp_event.dart`, `jp_store.dart`, `jp_sync.dart`, `item_catalog.dart`, `test/jp_event_test.dart`
- Plan slice: `JpEventKind.fromWire` returns an `unknown` kind instead of throwing. Replay ignores unknown events, and sync keeps them, so a newer device's events survive. An attempt with an unknown template replays as no change. Ship this release to the phone and the web before any Phase 1 merge.
- Done when: End state 1.
- deps: []

## Phase 1: Rule core (pure Dart)

### Task 2: Formats and per-format credit
- Files: `attempt.dart`, `item_catalog.dart`, `test/attempt_test.dart`
- Plan slice: name the 4 formats (pick, hear, say, write) on every template. A right answer without help earns one credit in its format, at most once per format per local day. Hint, look at the sheet and reveal earn nothing and are not a miss.
- Done when: `/c/src/flutter/bin/flutter test test/attempt_test.dart`.
- deps: [1]

### Task 3: The Learning and Mastery fold
- Files: `mastery_rule.dart`, `jp_store.dart`, `test/mastery_rule_test.dart`, `test/support/synthetic_learner.dart`
- Plan slice: replace the clears rule with states learning, waiting and mastered, plus per-format ticks and a check count. Needs: pick 1, hear 3, say 3, write 3, only formats the item has. Old Mastered items stay Mastered (none exist, A1). Rebuild the cached `mastery` tables on first open.
- Done when: End states 2 and 3.
- deps: [2]

### Task 4: Surprise check scheduler
- Files: `scheduler.dart`, new `check_scheduler.dart`, `fsrs.dart`, `test/check_scheduler_test.dart`
- Plan slice: pick each check day at random inside its window (2 to 5, 5 to 12, 12 to 21 days), seeded from the item id and the day it left Learning (D8). At least 2 of the 3 checks use write or say. Cap checks per day and spread the overflow. FSRS spaces only Mastered items that resurface (D9).
- Done when: End states 3 and 4.
- deps: [3]

### Task 5: Studied lessons as a stored fact
- Files: `jp_event.dart`, `seed.dart`, `seed_confirm_widget.dart`, `relaunch.dart`, new `studied.dart`, `test/seed_test.dart`, `test/studied_test.dart`
- Plan slice: a `studied` event per lesson change (kind words or grammar, lesson number, on or off). First launch writes the default set. Replay derives the studied set, last write wins. "Met" = on a studied lesson, matched by hiragana and meaning (a homograph such as は "tooth" and は "leaf" needs both).
- Done when: End state 9.
- deps: [1]

### Task 6: The daily lesson builder
- Files: `plan_builder.dart` (rewritten as the daily lesson), `test/daily_lesson_test.dart`, `test/plan_builder_test.dart` (retired or folded in)
- Plan slice: New (at most 2, a teach card then a pick each), Practice (goal items from studied lessons, then taught goal items, plus 2 places for studied words no goal uses, latest lesson first), Keep (surprise checks, and a Mastered item resurfacing now and then). Order New, Practice, Keep. Keep first when space is short. 8 new items a day, 12 when the previous queue is finished. Extra practice mode: New and Practice only. The welcome back plan keeps its rule (2 or more missed days, New paused). `DayRecord` gains the part of each card.
- Done when: End states 5 and 6.
- deps: [3, 4, 5]

## Phase 2: Session

### Task 7: Teach cards and hear cards
- Files: `probe_widgets.dart`, `session_widget.dart`, `item_catalog.dart`, `test/session_widget_test.dart`, `test/probe_widgets_test.dart`
- Plan slice: a teach card shows the item, its picture, meaning, audio, a Speak button that never grades, and for a pattern its grammar point with an example. A hear card plays audio only and asks for the meaning. A new item appears on its own first.
- Done when: End state 7.
- deps: [6]

### Task 8: Help without penalty
- Files: `probe_widgets.dart`, `session_widget.dart`, `item_detail_widget.dart`, `test/probe_widgets_test.dart`
- Plan slice: the hint ladder (partial hint, then full answer). "Look at the sheet" opens the item's lesson with the item marked and returns to the same card. Both earn nothing and are not a miss (today a lesson review downgrades the answer). A wrong answer gets one more try.
- Done when: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart`.
- deps: [2]

### Task 9: Speech matching (was #88)
- Files: `speech_service.dart`, `pronunciation_service.dart`, `test/speech_service_test.dart`
- Plan slice: match a kanji transcript against the item's kanji forms from the catalog, and compare readings in hiragana. Listen until a silence after speech, not a fixed short time. A failure to hear, or a transcript that cannot be checked, is unscored. The app asks again in another format the same day.
- Done when: End state 8.
- deps: [2]

### Task 10: Labels for the new rule
- Files: `probe_widgets.dart` (`probeStateLabel`, `ProbeStatePill`), `item_detail_widget.dart`, `mastery_debug_widget.dart`, matching tests
- Plan slice: replace "n of 4 clears" with ticks per format while Learning, then checks while waiting. Item detail says Mastered, waiting for a surprise check, or learning. Never a check date.
- Done when: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart test/item_detail_test.dart`.
- deps: [3]

## Phase 3: Home and counts

### Task 11: Japanese home as Tonight
- Files: `quiet_room_grammar/quiet_room_japanese_widget.dart`, `test/quiet_room_japanese_test.dart`
- Plan slice: the hero shows one card count, then its parts ("12 cards: 2 new (4 cards), 5 practice, 3 surprise checks"). When done: "Done. Close the app.", what the lesson moved on the goal, and an Extra practice card. Remove the 14 session dots (D6). The habit line counts study nights from finished lessons.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart`.
- deps: [6]

### Task 12: Core skill counts
- Files: `quiet_room_japanese_widget.dart`, `topic_index.dart`, new `core_skills.dart`, `test/core_skills_test.dart`
- Plan slice: Words and Grammar show Mastered (the points) and studied, out of everything on the sheets. More sheets raise the totals. Listening and Conversation run to a named level. A unit counts once, even in two goals.
- Done when: End state 11.
- deps: [3, 5]

### Task 13: Sheets with Studied toggles
- Files: `quiet_room_library_widget.dart`, `lesson_page_widget.dart`, `quiet_room_grammar_widget.dart`, `test/studied_test.dart`
- Plan slice: each word list and grammar lesson has a Studied toggle. A toggle says what it moved ("3 goal words move from new to practice"). Grammar headings show plain English names for terms such as ふつうForm.
- Done when: End state 9.
- deps: [5]

## Phase 4: Goals

### Task 14: Goal data and rules
- Files: `lib/backend/schema/goals_record.dart` (adopted, S3 row), new `lib/quiet_room/goals/goal_model.dart`, `firebase/firestore.rules`, `firebase/rules-tests/goals_rules.test.js`, `firebase/custom_cloud_functions/delete_all_user_data.js`, `docs/architecture/adopted-files.md`
- Plan slice: repurpose `goals` (D7): big goal (why, end state, due date, check-in day), small goals (can-do, items, gate, roots, end date, milestone date, key phrase, 3 success questions, optional if-then), and self-assessments. Owner-only rules with `signedIn()`. Clear the old habit-label documents after an export (operator step). Account delete removes goals.
- Done when: End state 13.
- deps: [1]

### Task 15: Goal tree, skill detail and all goals
- Files: new `lib/quiet_room/goals/goal_tree_widget.dart`, `skill_detail_widget.dart`, `all_goals_widget.dart`, `test/goal_tree_test.dart`
- Plan slice: the tree from the design: crown with skills done, a trunk to the roots, a branch per skill, locked skills dashed with their gate, one bar per skill (items past Learning). Tap a skill for each item as Mastered, waiting or learning. All goals lists the main goal and the others, with the core skills panel.
- Done when: End state 10.
- deps: [12, 14]

### Task 16: Setting a small goal
- Files: new `lib/quiet_room/goals/goal_setup_widget.dart`, `goal_checks.dart`, `test/goal_setup_test.dart`
- Plan slice: 2 to 4 recommended small goals plus "Write my own", in under 2 minutes. Can-do sentence, tools list first, key phrase, 3 yes or no success questions, end date, milestone date, optional if-then. An exam sheet starts a small goal with the exam date as its end (D11). Rule checks C2, C4 (the pace math), C5, C7 on. AI checks behind a flag (D13).
- Done when: `/c/src/flutter/bin/flutter test test/goal_setup_test.dart`.
- deps: [14]

### Task 17: "I did it" and milestone reminders
- Files: new `lib/quiet_room/goals/self_assessment_widget.dart`, notifications code, `test/self_assessment_test.dart`
- Plan slice: opens only when nothing is in Learning. 3 success questions, help, How much English, one feeling word (starter list plus the learner's own). The celebration quotes the key phrase. The English answers form a trend on the big goal, never a gate. A reminder the day before the milestone shows the key phrase. On the day, the app asks "Did it happen?".
- Done when: `/c/src/flutter/bin/flutter test test/self_assessment_test.dart`.
- deps: [15, 16]

### Task 18: Remove life areas
- Files: `progress_page_widget.dart` (Lifestyle tab), `lifestyle_list_component_widget.dart`, `category_list_display`, FlutterFlow goal label uses in the habit screens, `docs/architecture/adopted-files.md`
- Plan slice: remove the Lifestyle tab and life-area lists (D12). Habit screens stop writing habit labels to `goals`. Delete dead code (S9).
- Done when: `/c/src/flutter/bin/flutter test` and `/c/src/flutter/bin/flutter analyze` show no new errors.
- deps: [14]

## Phase 5: Course material per account

### Task 19: Load course material from the account
- Files: `lib/quiet_room/lesson_catalog.dart`, `probe_widgets.dart` (`wordImageAsset`), `firebase/storage.rules`, `firebase/firestore.rules`, `pipeline/jp/publish.py`, `.github/workflows/ci.yml` (pipeline drift check), test fixtures under `test/fixtures/course/`, the 30 tests that read `assets/lessons/*`
- Plan slice: course files live under the account in Storage, with a manifest in Firestore. The catalog loads them once and caches them for offline use. Pictures load from the cache. Item ids stay the same (a word's id is its picture stem). Storage rules become owner-only. `publish.py` uploads to an account instead of writing assets. Tests use a small fixture course.
- Done when: End state 12 (first part) and End state 13.
- deps: [13]

### Task 20: Remove course material from the bundle
- Files: `pubspec.yaml`, `assets/lessons/` (deleted)
- Plan slice: delete the files and their asset entries. Upload Mark's course to his account first (operator step, backstop row 3).
- Done when: End state 12 (second part).
- deps: [19]

## Phase 6: History rewrite and ship

### Task 21: Rewrite history (operator, Mark confirms first)
- Plan slice: a runbook in `docs/runbooks/course-material-history.md`: back up the repo, run `git filter-repo` on `assets/lessons/` and the pipeline outputs, force-push every branch, close or rebase open PRs, re-clone every worktree. Same steps as the 10/26 password removal.
- Done when: `git log --all --oneline -- assets/lessons | wc -l` prints `0` on a fresh clone.
- deps: [20]

### Task 22: Docs and ship
- Files: `docs/japanese-lessons.md`, `docs/testing/journeys.md`
- Plan slice: update both docs to the new rule and the daily lesson. Deploy the web after CI. Install on the phone only after CI is all green.
- Done when: CI green on the final PR.
- deps: [21]

## Deferred validations (backstops)

1. Every device runs the Phase 0 release before Phase 1 merges · runner: Mark, by opening the app on the phone and the web.
2. A week of real daily lessons feels right: about 15 minutes, new words each day, surprise checks never in a pile · runner: Mark.
3. Mark's course uploads to his account and the first load on mobile data is acceptable · runner: Mark, per Task 19's runbook.
4. Speech on the phone: say cards score kanji transcripts right · runner: Mark, on the phone.

## Notes

- This plan replaces the 11/02 mastery queue plan's rule (4 clears, 21-day gap) and its plan sections.
- Files written in more than one phase: `probe_widgets.dart` (Tasks 7, 8, 10, 19), `jp_event.dart` (Tasks 1, 5), `firestore.rules` (Tasks 14, 19), `quiet_room_japanese_widget.dart` (Tasks 11, 12), `adopted-files.md` (Tasks 14, 18).
- The prototype (`habitcrafts-prototype-study`, branch `study/students`) shows each screen. It stays local because it reads the course material from a git-ignored account file.

## Open decisions

None.
