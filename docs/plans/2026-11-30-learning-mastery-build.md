# Build the Learning and Mastery Pathways into the app (Japanese)

**Evidence consumed** (one row per linked artifact):
- `docs/learning-and-mastery-pathways.md` at `72672ad` (merged in PR #249), "What changes in the shipped app" items 1 to 18 · read
- Code survey of `main` at `72672ad` on 2026-11-30: `lib/components/pages/quiet_room_mastery/` (`mastery_rule.dart`, `attempt.dart`, `plan_builder.dart`, `scheduler.dart`, `fsrs.dart`, `seed.dart`, `relaunch.dart`, `jp_store.dart`, `jp_store_sqlite.dart`, `jp_store_memory.dart`, `jp_store_web.dart`, `jp_event.dart`, `study_export.dart`, `item_catalog.dart`, `probe_widgets.dart`, `session_widget.dart`, `item_detail_widget.dart`), `lib/quiet_room/lesson_catalog.dart`, `speech_service.dart`, `pronunciation_service.dart`, `quiet_room_japanese_widget.dart`, `lib/backend/schema/goals_record.dart`, `firebase/firestore.rules`, `firebase/storage.rules`, `firebase/firebase.json`, `firebase/rules-tests/`, `pipeline/jp/`, `.github/workflows/ci.yml`, `docs/standards.md` · read
- Issue #88 (closed 2026-11-19, last comment) and issue #146 (open, sentence variety) · read
- Red-team rounds 1 and 2 on 2026-11-30, report at `docs/red-team/2026-11-30-learning-mastery-build.md` (committed with this plan) · read
- The study prototype, branch `study/students` at `2b7e575` (local, not pushed) · run in the browser
- Design canvas https://claude.ai/artifact/T1bTxEniMPj7aHEJnhg1Hn (v20), boards MTQuestTree, FFGoalSet, FFAssess, FFSkillDetail · read

## Context: the gap

The spec is the master (decided 2026-11-30). Where the app differs, the app changes to match. The app today runs a different rule and a different day:

- Mastered means 4 clears, the last one 21 or more days after the one before (verified: `mastery_rule.dart` `kClearsToMaster=4`, `kFinalGapDays=21`). The spec replaces it with Learning (3 right answers per format, 1 for pick, credit once per format per day) and Mastery (3 surprise checks in windows of 2 to 5, 5 to 12 and 12 to 21 days).
- The day plan has 5 sections: Warm-up, Repair, Due, Keep-sharp, New (verified: `plan_builder.dart` `buildPlan`). The spec has one daily lesson: New, then Practice, then Keep.
- There are no goals, no goal tree, no teach cards and no hear cards in the Japanese app (verified: code survey).
- Course material ships in the public repo: `assets/lessons/` (lesson files and 681 pictures) and lesson-derived files under `pipeline/jp/` (drafts, review, fixtures, corrections, particle sentences, uses) (verified: `git ls-files`). Git history holds every version.
- Which lessons the learner studied is asked once at first launch and then lost: only one `seed` event per item remains (verified: `seed.dart`, `relaunch.dart`).
- An older app version throws on an event kind it does not know (verified: `JpEventKind.fromWire` in `jp_event.dart`), and the stores switch over every kind with no default (verified: `jp_store_memory.dart`, `jp_store_sqlite.dart`). The export writes only known kinds and its import throws on an unknown line (verified: `study_export.dart`).
- Say cards that earn credit are scored by Azure against the hiragana, through `PronunciationService` and `gradeSpokenAnswer` (verified: `probe_widgets.dart` header). `SpeechService.judge()` already matches kanji transcripts against `kanjiForms`, but only on the vocabulary practice screen, where answers never count (verified: `speech_service.dart`, `quiet_room_practice_widget.dart`). Issue #88 is closed. Its last comment names the open fault: `kanjiForms` lacks kanji outside the N5/N4 list (頭が痛いんです), and listening ends too early.
- The Japanese home screen shows 14 session dots, which work like a streak (verified: `quiet_room_japanese_widget.dart`). The spec rules out streaks.
- The Firestore `goals` collection holds habit labels that current habit screens still read and write (verified: `goals_record.dart`, `create_habit_page_model.dart`).

Mark wants all of this on `main` now, for Japanese only (user, 2026-11-30).

## Pivotal constraints

- One repo: `Mark-lichman/HabitCrafts`. Base branch `main`. PRs target `main`.
- Hand-written code follows `docs/standards.md` S1 to S13. A hand edit to a FlutterFlow-generated file needs a row in `docs/architecture/adopted-files.md` (S3).
- CI has 5 jobs: `analyze-and-test`, `web-build-and-chrome-tests`, `pipeline-evals`, `speech-function-tests`, `firestore-rules-tests` (verified: `ci.yml`). All 5 must pass. `main` has no branch protection, so the team treats them as required by habit.
- The record is an append-only event log with pure replay (Plan 3, `docs/plans/2026-11-19-jp-web-sync.md`). Every rule change here is a change to the replay fold, so it re-derives every item's state from history.
- New Firestore and Storage rules call `signedIn()`, never a bare `request.auth != null`.
- Never install on the phone before the PR's CI is all green.
- The Flutter binary on the dev machine is `/c/src/flutter/bin/flutter`.
- Say "hiragana" in app text, never "kana".

## Resolved design tree

| # | Decision | Resolution | Source |
|---|----------|------------|--------|
| D1 | Which rule wins where the app and the spec differ | The spec. The app changes. | (user) 2026-11-30 |
| D2 | Scope | Japanese only. The second subject, the kanji track and coach editing wait. | (user) 2026-11-30 |
| D3 | New event kinds and old devices | First ship a release that keeps unknown event kinds as opaque events (raw wire name kept, written back unchanged), tolerates unknown grade, source and template values, and never throws. New kinds land only after that release is on every device. | (user) 2026-11-30; red-team round 1 |
| D4 | Course material | Per account, never in the repo. Course material = `assets/lessons/`, `pipeline/jp/drafts/`, `pipeline/jp/review/`, `pipeline/jp/fixtures/*/lesson_bundle.json`, `pipeline/jp/corrections.json`, `pipeline/jp/particle_sentences.json`, `pipeline/jp/particle_clozes.json`, `pipeline/jp/particle_english.json`, `pipeline/jp/uses.json`. The public JLPT lists (`kanji_n5_n4.json`, `tanos/`) stay. After the move, rewrite history for every listed path. Tests use a small made-up course. | (user) 2026-11-30, red-team decision 2 |
| D5 | Speech | Azure keeps scoring say cards. Issue #88's fix lands where it happens: speech-only kanji spellings drafted at extraction, and a later end to listening on the practice screen. | (user) 2026-11-30, red-team decision 1 |
| D6 | The 14 session dots | Removed. The home screen shows Mastered and studied instead. | (user) 2026-11-30 |
| D7 | Where goals live | A new owner-only collection, `users/{uid}/jp_goals`. The old `goals` collection retires in Task 18. Replaces the 11/26 ruling to reuse `goals`. | (user) 2026-11-30, red-team decision 4 |
| D8 | Surprise check days | Derived, not stored: a seeded pick from the item id and the day it left Learning, so every device replays the same days. | AI-declared, under D1 and the pure-replay guardrail |
| D9 | FSRS | Kept only to space Mastered items that resurface. It no longer decides Learning or Mastery. | AI-declared, under D1 |
| D10 | Studied lessons | A stored, editable fact: a new `studied` event per lesson change, last write wins. First launch writes the defaults (words 2 to 30, grammar 26 to 31). | spec item 12 |
| D11 | Exam sheets | A small goal with the exam date as its end date. No separate exam plan. | (user) 2026-11-30 |
| D12 | Life areas | Removed from the app. | (user) 2026-11-30 |
| D13 | AI goal checks (C1, C3, C6) | Behind a flag, off until the Anthropic key is confirmed in project secrets. The rule checks (C2, C4, C5, C7) ship on. | memory: key not confirmed 2026-11-26 |
| D14 | Goals before the lesson | The pure goal model lands in Phase 1 (Task 23). Until goals exist on the account, the daily lesson draws only from studied lessons. | (user) 2026-11-30, red-team decision 3 |
| D15 | Big-goal scope | In this build: big-goal setup (guided WOOP path or free text with the rule checks), required if-then, weekly check-in, pause or drop, "Do it again" and "Level up", whole goal complete, then-and-now. | (user) 2026-11-30, red-team decision 5 |
| D16 | Sentence variety (Learning rule 7) | Deferred. Tracked in issue #146. | (user) 2026-11-30, red-team decision 6 |
| D18 | Legacy wire values | Old stored values (for example `Source.keepSharp`) stay readable enum members. Replay folds them as ordinary credit. Only labels and constants of the old rule are removed. | AI-declared, red-team round 2 |
| D17 | Daily numbers | Daily lesson: 10 items, fewer only when the pools run short. New also pauses once the lesson passes about 15 minutes. No other backlog rule. Keep: at most 3 surprise checks a day; extra checks move to later days. A Mastered item resurfaces about 1 day in 3. New: 8 a day, 12 when the previous queue is finished, at most 2 in one lesson. | (user) 2026-11-30, red-team decision 7 |

## Assumptions ledger

| ID | Assumption | Basis | Blast radius if wrong | Check |
|----|-----------|-------|----------------------|-------|
| A1 | Mark has no item Mastered under the old rule | [assumed: spec Mastery rule 9 says none reached it] | The fold does not keep old-rule Mastered, so any such item returns to waiting and needs its surprise checks | Test plan section 4, the real-record report |
| A2 | Mark is the only account with course material | [assumed: the student pilot runs in separate repos] | Other accounts need an upload path | backstop row 3 |
| A3 | Firebase Storage per-user paths and `cached_network_image` cover pictures offline | [assumed: both are already dependencies] | Task 19 adds a disk cache | End state 12's test |
| A4 | Every device can update before Phase 1 merges | [assumed: Mark's phone and the web are the only devices] | A stale device keeps unknown events but shows no change from them | backstop row 1 |
| A5 | 681 pictures fit one first download on mobile data | [assumed: webp, about 20 MB in all] | First launch is slow on a phone | backstop row 3 |

## Non-goals / deferred

- The second subject and the multi-subject model (another agent owns it).
- The kanji track and the Little Prince goal.
- Coach comments and coach edits on goals.
- The "aggressive date" known gap: shares stay fixed.
- AI material extraction (`extractMaterial`).
- Groups: left as they are, to repurpose later.
- Romaji typing on the phone: Gboard's Japanese keyboard stays the input.
- Sentence variety, Learning rule 7: issue #146 (D16).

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
- **Method:** ship a sync-safe release first, rewrite the replay fold to the two pathways, replace the plan builder with the daily lesson, add teach and hear cards, fix the speech gaps from #88, add goals with the tree, setup and the self-assessment, move course material to his account, then remove it from the repo history.
- **Mechanism latitude:** widget structure, the seeded random function, the picture cache, where goal screens sit in navigation, and the push mechanism for milestone reminders are implementer's choice.
- **Binding guardrails:** the event log stays append-only and replay stays pure · a device never throws on an unknown event kind, grade, source or template, and keeps unknown events unchanged · a help (hint, look at the sheet, reveal) earns no credit and is never a miss · a speech failure is unscored, never wrong · surprise check dates are never shown · no streaks, no minutes, no XP anywhere · course material never enters the repo again · the phone keeps working offline.
- **End state:**
  1. A device keeps an unknown event kind with its raw wire name, writes it back unchanged on sync and export, skips it in replay, and tolerates unknown grade, source and template values · check: `/c/src/flutter/bin/flutter test test/jp_event_test.dart test/jp_store_test.dart test/jp_sync_test.dart test/study_export_test.dart test/mastery_rule_test.dart` (prints `All tests passed!`).
  2. Learning: an item leaves Learning after 3 right answers in write, say and hear and 1 in pick, at most one credit per format per local day · check: `/c/src/flutter/bin/flutter test test/attempt_test.dart test/mastery_rule_test.dart`.
  3. Mastery: 3 right surprise checks in the 3 windows make an item Mastered. A miss before Mastered returns it to Learning from zero. A miss after Mastered resets its checks to 0 and keeps the label · check: `/c/src/flutter/bin/flutter test test/mastery_rule_test.dart test/check_scheduler_test.dart`.
  4. Two devices replaying the same log get the same check days, and no day holds more than 3 checks · check: `/c/src/flutter/bin/flutter test test/check_scheduler_test.dart`.
  5. The daily lesson has 10 items (fewer only when the pools run short), at most 2 new, in the order New, Practice, Keep, with at most 3 surprise checks, Keep first when space is short, and 2 places for studied words no goal uses. With a stored goal, New draws from its open small goals, nearest due date first, and Practice draws goal items first. With no goals, it draws from studied lessons only. A break of 2 or more days pauses New · check: `/c/src/flutter/bin/flutter test test/daily_lesson_test.dart test/welcome_back_test.dart`.
  6. Extra practice opens after the daily lesson, trains only formats not earned today, has no surprise checks, and its new items count toward the daily cap · check: `/c/src/flutter/bin/flutter test test/daily_lesson_test.dart`.
  7. Over 30 simulated days, no item reaches Mastered sooner than 19 days after it left Learning, no day exceeds the caps, and a break pauses New with no state change · check: `/c/src/flutter/bin/flutter test test/learning_mastery_simulation_test.dart`.
  8. An item not on a studied lesson opens with a teach card, then a pick. The teach card earns nothing. A hear card shows no Japanese text · check: `/c/src/flutter/bin/flutter test test/session_widget_test.dart test/probe_widgets_test.dart`.
  9. Hint, "Look at lesson N" and reveal earn nothing and are not a miss. A wrong answer gets one more try, then returns later in the same session, up to a cap · check: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart test/session_widget_test.dart`.
  10. A say card whose Azure call fails or hears nothing is unscored. On the practice screen, 頭が痛いんです matches あたまが いたいんです through its speech-only kanji form, and listening waits for a silence after speech · check: `/c/src/flutter/bin/flutter test test/pronunciation_service_test.dart test/speech_service_test.dart` and `pytest pipeline/jp/tests`.
  11. No screen shows a check date. Labels show ticks per format while learning, then checks while waiting · check: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart test/item_detail_test.dart test/mastery_debug_test.dart`.
  12. Course material loads from the signed-in account and works offline after the first load. No D4 path remains in the tree · check: `/c/src/flutter/bin/flutter test test/lesson_catalog_test.dart` and `git ls-files assets/lessons pipeline/jp/drafts pipeline/jp/review 'pipeline/jp/fixtures/*/lesson_bundle.json' pipeline/jp/corrections.json pipeline/jp/particle_sentences.json pipeline/jp/particle_clozes.json pipeline/jp/particle_english.json pipeline/jp/uses.json | wc -l` (prints `0`).
  13. Only the owner reads or writes their goals (Firestore) and course files (Storage), and goals save and load through the goal store · check: `npm --prefix firebase/rules-tests test` (prints `# fail 0`), with the Storage emulator in its `--only` list, and `/c/src/flutter/bin/flutter test test/goal_store_test.dart`.
  14. Studied lessons are stored, editable on Sheets, and change what counts as met on the next lesson · check: `/c/src/flutter/bin/flutter test test/seed_test.dart test/studied_test.dart`.
  15. The home screen shows one card count and parts that add up to it, and no session dots. Words and Grammar show Mastered and studied out of everything on the sheets · check: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart test/core_skills_test.dart`.
  16. A goal shows as a tree: crown, trunk, a branch per skill, locked skills with their gate · check: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart`.
  17. A small goal can be set in the setup flow with key phrase, 3 success questions, end date and milestone, and an exam date becomes its end · check: `/c/src/flutter/bin/flutter test test/goal_setup_test.dart`.
  18. A big goal can be set by the guided path or free text, requires an if-then, sets a weekly check-in, and can be paused or dropped · check: `/c/src/flutter/bin/flutter test test/big_goal_test.dart`.
  19. "I did it" opens only when nothing in the small goal is in Learning. It offers "Do it again" and "Level up", and the whole goal can be marked complete at any time · check: `/c/src/flutter/bin/flutter test test/self_assessment_test.dart`.
  20. A fresh clone holds no D4 path in any commit · backstop: row 5, Mark runs `git log --all --oneline -- assets/lessons pipeline/jp/drafts pipeline/jp/review 'pipeline/jp/fixtures/*/lesson_bundle.json' pipeline/jp/corrections.json pipeline/jp/particle_sentences.json pipeline/jp/particle_clozes.json pipeline/jp/particle_english.json pipeline/jp/uses.json | wc -l` (prints `0`) on a fresh clone.
  21. Every new route opens in Chrome with no uncaught error · check: `/c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`.
  22. The whole suite stays green · gate: all 5 CI jobs.

## Build order

Phase 0 (sync-safe release) → Phase 1 (rule core and goal model) → Phase 2 (session) → Phase 3 (home and counts) → Phase 4 (goals) → Phase 5 (course material per account) → Phase 6 (course removal, history rewrite and ship).

## Phase 0: Sync-safe release

### Task 1: Keep unknown events and values
- Files: `lib/components/pages/quiet_room_mastery/jp_event.dart`, `jp_store.dart`, `jp_store_sqlite.dart`, `jp_store_memory.dart`, `jp_store_web.dart`, `jp_sync.dart`, `study_export.dart`, `attempt.dart`, `mastery_rule.dart` (`masteryAfter` no-change exit), `item_catalog.dart`, `test/jp_event_test.dart`, `test/jp_store_test.dart`, `test/jp_sync_test.dart`, new `test/study_export_test.dart`, `test/mastery_rule_test.dart`
- Plan slice: `JpEventKind.fromWire` returns `unknown` instead of throwing, and `JpEvent` keeps the raw wire name. Every store switch handles `unknown` by storing the event as an opaque side event. Sync and export write it back with its raw name. Import keeps or skips an unknown line type without throwing. Replay skips unknown events. An unknown grade, source or template value parses to an `unknown` member, keeps its raw string for write-back, and `masteryAfter` treats it as no change. Ship this release to the phone and the web before any Phase 1 merge.
- Done when: `/c/src/flutter/bin/flutter test test/jp_event_test.dart test/jp_store_test.dart test/jp_sync_test.dart test/study_export_test.dart test/mastery_rule_test.dart`
- deps: []

## Phase 1: Rule core and goal model (pure Dart)

### Task 2: Formats and per-format credit
- Files: `attempt.dart`, `item_catalog.dart`, `test/attempt_test.dart`
- Plan slice: name the 4 formats (pick, hear, say, write) on every template. A right answer without help earns one credit in its format, at most once per format per local day. Hint, "Look at lesson N" and reveal earn nothing and are not a miss. "Show English" is free in write and say, and voids credit in pick.
- Done when: `/c/src/flutter/bin/flutter test test/attempt_test.dart`
- deps: [1]

### Task 3: The Learning and Mastery fold
- Files: `mastery_rule.dart`, `jp_store.dart`, the mastery-state switches in `probe_widgets.dart`, `item_detail_widget.dart`, `mastery_debug_widget.dart`, `session_widget.dart`, `topic_index.dart`, `topic_page_widget.dart`, `quiet_room_japanese_widget.dart` and `plan_builder.dart` (add the `waiting` case only), `test/mastery_rule_test.dart`, `test/support/synthetic_learner.dart`, new `tool/replay_report.dart`
- Plan slice: replace the clears rule with states learning, waiting and mastered, plus per-format ticks and a check count. Needs: pick 1, hear 3, say 3, write 3, only formats the item has. The fold does not keep old-rule Mastered (none exist, A1). `kClearsToMaster`, `kFinalGapDays` and the clears accessors stay as deprecated shims so their callers compile; Task 10 removes them with their last callers. Every switch on the mastery state gains the `waiting` case. Rebuild the cached `mastery` tables on first open. `tool/replay_report.dart` reads an export and prints the event count and each item's state (test plan section 4).
- Done when: `/c/src/flutter/bin/flutter test test/attempt_test.dart test/mastery_rule_test.dart`
- deps: [2]

### Task 4: Surprise check scheduler
- Files: `scheduler.dart`, new `check_scheduler.dart`, `fsrs.dart`, `test/check_scheduler_test.dart`
- Plan slice: pick each check day at random inside its window (2 to 5, 5 to 12, 12 to 21 days), seeded from the item id and the day it left Learning (D8). At least 2 of the 3 checks use write or say. At most 3 checks a day; extra checks move to the next free day (D17). A miss before Mastered returns the item to Learning from zero. 3 right checks make it Mastered. A miss after Mastered resets checks to 0. FSRS spaces only Mastered items that resurface (D9).
- Done when: `/c/src/flutter/bin/flutter test test/mastery_rule_test.dart test/check_scheduler_test.dart`
- deps: [3]

### Task 5: Studied lessons as a stored fact
- Files: `jp_event.dart`, `seed.dart`, `seed_confirm_widget.dart`, `relaunch.dart`, new `studied.dart`, `test/seed_test.dart`, `test/studied_test.dart`
- Plan slice: a `studied` event per lesson change (kind words or grammar, lesson number, on or off). First launch writes the default set. Replay derives the studied set, last write wins. "Met" = on a studied lesson, matched by hiragana and meaning (a homograph such as は "tooth" and は "leaf" needs both).
- Done when: `/c/src/flutter/bin/flutter test test/seed_test.dart test/studied_test.dart`
- deps: [1]

### Task 23: The goal model
- Files: new `lib/quiet_room/goals/goal_model.dart`, new `lib/quiet_room/goals/goal_source.dart`, `test/goal_model_test.dart`
- Plan slice: pure Dart types for a big goal (why, end state, due date, check-in day, if-then, status active, paused or dropped), small goals (can-do, items, gate, roots, end date, milestone date, key phrase, 3 success questions, optional if-then, and the judge of each measure) and self-assessments. Skill status (locked, growing, ready, done) and gates. A `GoalSource` interface the daily lesson reads, with an empty source until goals are stored (D14). Points rules: a unit counts once across goals, items known before a goal began do not count for it, and a unit counts on the day it reaches Mastered or the day its skill is done.
- Done when: `/c/src/flutter/bin/flutter test test/goal_model_test.dart`
- deps: []

### Task 6: The daily lesson builder
- Files: `plan_builder.dart` (rewritten as the daily lesson), `relaunch.dart`, `welcome_back_widget.dart`, the section header in `session_widget.dart`, the `PlanSection` loop in `quiet_room_japanese_widget.dart`, `test/daily_lesson_test.dart`, `test/plan_builder_test.dart` (deleted, its cases folded into `daily_lesson_test.dart`), `test/welcome_back_test.dart`, `test/relaunch_test.dart`, `test/discuss_test.dart`, `test/srs_simulation_test.dart` (replaced by the new simulation, S9), `test/learning_mastery_simulation_test.dart`
- Plan slice: New (at most 2, a teach card then a pick each, from the goal source's open small goals, nearest due date first), Practice (goal items from studied lessons, then taught goal items, plus 2 places for studied words no goal uses, latest lesson first), Keep (at most 3 surprise checks, and a Mastered item about 1 day in 3). Order New, Practice, Keep. 10 items. Keep first when space is short. New pauses once the lesson passes about 15 minutes. 8 new items a day, 12 when the previous queue is finished, extra practice included. `PlanSection` becomes new, practice and keep, and every caller moves with it in this task. With an empty goal source, New and Practice draw from studied lessons only. Extra practice mode: New and Practice only, and only formats the item has not earned today. The welcome back plan keeps its rule (2 or more missed days, New paused) and loses its warm-up wording. `DayRecord` gains the part of each card.
- Done when: `/c/src/flutter/bin/flutter test test/daily_lesson_test.dart test/welcome_back_test.dart test/learning_mastery_simulation_test.dart`
- deps: [3, 4, 5, 23]

## Phase 2: Session

### Task 7: Teach cards and hear cards
- Files: `probe_widgets.dart`, `session_widget.dart`, `item_catalog.dart`, `test/session_widget_test.dart`, `test/probe_widgets_test.dart`
- Plan slice: a teach card shows the item, its picture, meaning, audio, a Speak button that never grades, one example sentence, and for a pattern its grammar point. A hear card plays audio only and asks for the meaning. A new item appears on its own first.
- Done when: `/c/src/flutter/bin/flutter test test/session_widget_test.dart test/probe_widgets_test.dart`
- deps: [6]

### Task 8: Help without penalty
- Files: `probe_widgets.dart`, `session_widget.dart`, `item_detail_widget.dart`, `test/probe_widgets_test.dart`, `test/session_widget_test.dart`
- Plan slice: the hint ladder (partial hint, then full answer). "Look at the sheet" opens the item's lesson with the item marked and returns to the same card. Both earn nothing and are not a miss (today a lesson review downgrades the answer). A wrong answer gets one more try. After the second try, the item returns later in the same session, at most twice (Learning rule 5).
- Done when: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart test/session_widget_test.dart`
- deps: [2, 7]

### Task 9: Speech gaps from #88
- Files: `speech_service.dart`, `pronunciation_service.dart`, `probe_widgets.dart` (`SayCardProbe`), `lib/quiet_room/lesson_catalog.dart` (speech-only kanji field), `pipeline/jp/stages.py`, `pipeline/jp/publish.py`, `pipeline/jp/tests/test_speech_kanji.py`, `test/pronunciation_service_test.dart`, `test/speech_service_test.dart`
- Plan slice: Azure keeps scoring say cards (D5). A failed Azure call, a failed sign-in or silence is unscored, and the app asks again in another format the same day. The learner can play back their own recording (Learning rule 6). For the practice screen: extraction drafts a speech-only kanji form for each spoken sentence, not limited to the N5/N4 list, and `judge()` uses it. Listening ends after a silence that follows speech, never before speech.
- Done when: `/c/src/flutter/bin/flutter test test/pronunciation_service_test.dart test/speech_service_test.dart && pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests -q`
- deps: [2, 8]

### Task 10: Labels for the new rule
- Files: `probe_widgets.dart` (`probeStateLabel`, `ProbeStatePill`), `item_detail_widget.dart`, `mastery_debug_widget.dart`, `test/probe_widgets_test.dart`, `test/item_detail_test.dart`, `test/mastery_debug_test.dart`
- Plan slice: replace "n of 4 clears" with ticks per format while Learning, then checks while waiting. Item detail says Mastered, waiting for a surprise check, or learning. Never a check date.
- Done when: `/c/src/flutter/bin/flutter test test/probe_widgets_test.dart test/item_detail_test.dart test/mastery_debug_test.dart`
- deps: [3, 9]

## Phase 3: Home and counts

### Task 11: Japanese home as Tonight
- Files: `quiet_room_grammar/quiet_room_japanese_widget.dart`, `test/quiet_room_japanese_test.dart`
- Plan slice: the hero shows one card count, then its parts ("12 cards: 2 new (4 cards), 5 practice, 3 surprise checks"). When done: "Done. Close the app.", what the lesson moved on the goal, and an Extra practice card. Remove the 14 session dots (D6). The habit line counts study nights from finished lessons.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart`
- deps: [6]

### Task 12: Core skill counts
- Files: `quiet_room_japanese_widget.dart`, `topic_index.dart`, new `core_skills.dart`, `test/core_skills_test.dart`
- Plan slice: Words and Grammar show Mastered (the points) and studied, out of everything on the sheets. More sheets raise the totals. Listening and Conversation run to a named level. The points rules come from the goal model (Task 23).
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart test/core_skills_test.dart`
- deps: [3, 5, 11, 23]

### Task 13: Sheets with Studied toggles
- Files: `quiet_room_library_widget.dart`, `lesson_page_widget.dart`, `quiet_room_grammar_widget.dart`, `test/studied_test.dart` (widget cases)
- Plan slice: each word list and grammar lesson has a Studied toggle. A toggle says what it moved ("3 goal words move from new to practice"). Grammar headings show plain English names for terms such as ふつうForm.
- Done when: `/c/src/flutter/bin/flutter test test/seed_test.dart test/studied_test.dart`
- deps: [5]

## Phase 4: Goals

### Task 18: Retire the old goals and life areas
- Files: `progress_page_widget.dart` (Lifestyle tab), `lifestyle_list_component_widget.dart`, `category_list_display`, `create_habit_page_model.dart`, `create_habit_page_widget.dart`, `home_page_widget.dart`, `profile_page_widget.dart`, `new_habit_component_widget.dart`, `habit_preview_component_widget.dart`, `single_unactive_habit_list_item_widget.dart`, `single_unactive_habit_list_item_model.dart`, `goal_habit_list_item_widget.dart`, `profile_goal_habit_list_item_widget.dart`, `lib/backend/backend.dart` (goals queries), `lib/backend/schema/goals_record.dart`, `firebase/firestore.rules` (`goals` match), `docs/architecture/adopted-files.md`
- Plan slice: remove the Lifestyle tab and life-area lists (D12). Habit screens stop reading and writing `goals`. Remove the `goals` record and its queries, and close its rules. Delete dead code (S9). Clear the old documents with an export first (operator step, after this release is on every device).
- Done when: `/c/src/flutter/bin/flutter analyze --no-fatal-infos --no-fatal-warnings && test "$(grep -rniE "goalsrecord|goals_record|collection\(['\"]goals['\"]\)" lib | wc -l)" -eq 0`
- deps: []

### Task 14: Goal storage and rules
- Files: new `lib/quiet_room/goals/goal_store.dart`, new `test/goal_store_test.dart` (fake Firestore), `firebase/firestore.rules`, `firebase/rules-tests/goals_rules.test.js`, `firebase/custom_cloud_functions/delete_all_user_data.js`
- Plan slice: store the goal model (Task 23) in `users/{uid}/jp_goals` (D7). Owner-only rules with `signedIn()`, requiring `users/{uid}` to exist. Account delete removes goals. The store implements `GoalSource` for the daily lesson.
- Done when: `npm --prefix firebase/rules-tests test && /c/src/flutter/bin/flutter test test/goal_store_test.dart`
- deps: [18, 23]

### Task 15: Goal tree, skill detail and all goals
- Files: new `lib/quiet_room/goals/goal_tree_widget.dart`, `skill_detail_widget.dart`, `all_goals_widget.dart`, `test/goal_tree_test.dart`, `test/web_routes_smoke_test.dart`
- Plan slice: the tree from the design: crown with skills done, a trunk to the roots, a branch per skill, locked skills dashed with their gate, one bar per skill (items past Learning). Tap a skill for each item as Mastered, waiting or learning. All goals lists the main goal and the others, with the core skills panel.
- Done when: `/c/src/flutter/bin/flutter test test/goal_tree_test.dart && /c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`
- deps: [12, 14]

### Task 16: Setting a small goal
- Files: new `lib/quiet_room/goals/goal_setup_widget.dart`, `goal_checks.dart`, `test/goal_setup_test.dart`, `test/web_routes_smoke_test.dart`
- Plan slice: 2 to 4 recommended small goals plus "Write my own", in under 2 minutes. A small goal runs 2 to 6 weeks and shows the big goal it serves. Can-do sentence, tools list first, key phrase, 3 yes or no success questions, end date, milestone date, optional if-then. An exam sheet starts a small goal with the exam date as its end (D11). Rule checks C2, C4 (the pace math, with a warning above the daily new limit), C5, C7 on. AI checks behind a flag (D13).
- Done when: `/c/src/flutter/bin/flutter test test/goal_setup_test.dart && /c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`
- deps: [14, 15]

### Task 24: Big goal setup and upkeep
- Files: new `lib/quiet_room/goals/big_goal_widget.dart`, `goal_checks.dart`, `test/big_goal_test.dart`, `test/web_routes_smoke_test.dart`
- Plan slice: set a big goal by the guided path (WOOP: Wish, Outcome, Obstacle, Plan) or free text with the quality check. Why, end state with a due date, required if-then, weekly check-in day. Pass, ask or fail per check, never a score. C4 checks that the weeks and the weekly time fit the target. Pause or drop a goal at any time, as a normal choice.
- Done when: `/c/src/flutter/bin/flutter test test/big_goal_test.dart && /c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`
- deps: [16]

### Task 17: "I did it", reminders and completion
- Files: new `lib/quiet_room/goals/self_assessment_widget.dart`, notifications code, `test/self_assessment_test.dart`, `test/web_routes_smoke_test.dart`
- Plan slice: opens only when nothing is in Learning. 3 success questions, help, How much English, one feeling word (starter list plus the learner's own). The celebration quotes the key phrase. The can-do adds 1 Conversation point with a "you said" tag, and the done moment reports units so far and units still waiting. "Not yet" or "A lot" offers "Do it again" or "Level up". The whole big goal can be marked complete at any time; unfinished items stay in Learning and can join a new goal; then-and-now reflection follows. The English answers form a trend on the big goal, never a gate. A reminder the day before the milestone shows the key phrase. On the day, the app asks "Did it happen?".
- Done when: `/c/src/flutter/bin/flutter test test/self_assessment_test.dart && /c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`
- deps: [15, 16, 24]

### Task 25: Tonight card on the signed-in Today screen
- Files: `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, new `lib/components/pages/quiet_room_mastery/tonight_card.dart`, new `test/quiet_room_today_tonight_test.dart`, `test/quiet_room_japanese_test.dart`
- Plan slice: a signed-in learner sees the Today screen, not the Japanese home. Move the Tonight hero card (one card count and its parts, "Done. Close the app." with what the lesson moved, and the Extra practice card) into one shared widget. The Japanese home and the signed-in Today Daily lesson card both use it, with the same behavior.
- Done when: `/c/src/flutter/bin/flutter test test/quiet_room_japanese_test.dart test/quiet_room_today_tonight_test.dart`
- deps: []

### Task 26: One shared goal source for every screen
- Files: `lib/quiet_room/goals/goal_source.dart`, `lib/components/pages/quiet_room_mastery/relaunch.dart`, `lib/components/pages/quiet_room_mastery/studied_toggle.dart`, `lib/components/pages/quiet_room_mastery/lesson_page_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart`, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart`, `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart`, new `test/goal_source_seam_test.dart`
- Plan slice: one shared goal-source default in `goal_source.dart` (like `sharedJpStore`). It gives the Task 14 goal store when signed in, else `EmptyGoalSource`. Every screen that defaults to `EmptyGoalSource` reads it instead, so the daily lesson and the Studied notice name goal words. The `goal_source.dart` consumer list names every reader, the Japanese home included.
- Done when: `/c/src/flutter/bin/flutter test test/goal_source_seam_test.dart test/studied_test.dart`
- deps: [14, 25]

## Phase 5: Course material per account

### Task 19: Load course material from the account
- Files: `lib/quiet_room/lesson_catalog.dart`, `probe_widgets.dart` (`wordImageAsset`), `firebase/storage.rules`, `firebase/firestore.rules`, `firebase/firebase.json` (Storage emulator), `firebase/rules-tests/package.json` (`--only auth,functions,firestore,storage`), `firebase/rules-tests/course_rules.test.js`, `test/lesson_catalog_test.dart`, `pipeline/jp/publish.py`, `pipeline/jp/catalog.py`, `pipeline/jp/vocab_clean.py`, `pipeline/jp/tests/*`, test fixtures under `test/fixtures/course/` and `pipeline/jp/tests/fixtures/`, the 30 tests that read `assets/lessons/*`, new `docs/runbooks/course-material-upload.md`
- Plan slice: course files live under the account in Storage, with a manifest in Firestore. The catalog loads them once and caches them for offline use. Pictures load from the cache. Item ids stay the same (a word's id is its picture stem). Storage rules become owner-only. `publish.py` uploads to an account instead of writing assets, and its upload tests check against a made-up course. The upload runbook names the steps Mark runs. Tests that read `assets/lessons` or the D4 pipeline inputs keep reading them until Tasks 27 and 28 move them (amended 2026-12-05).
- Done when: `/c/src/flutter/bin/flutter test test/lesson_catalog_test.dart && npm --prefix firebase/rules-tests test`
- deps: [13]

## Phase 6: Course removal, history rewrite and ship

### Task 27: Flutter tests on a made-up course
- Files: `test/fixtures/course/`, `test/flutter_test_config.dart`, the Dart files under `test/` that read `assets/lessons`, `tool/replay_report.dart`
- Plan slice: grow the made-up course under `test/fixtures/course/` until every Flutter test runs on it, then point every test and `tool/replay_report.dart` at it. Rewrite assertions that name real course content to name made-up content. `test/speech_service_test.dart` keeps its 頭が痛いんです case only when `JP_COURSE_DIR` names a real course folder, and skips it otherwise (backstop 6).
- Done when: `/c/src/flutter/bin/flutter test && test "$(grep -rl "assets/lessons" test tool | wc -l)" -eq 0`
- deps: [19]

### Task 28: Pipeline inputs from a local folder
- Files: `pipeline/jp/publish.py`, `pipeline/jp/catalog.py`, `pipeline/jp/common.py`, `pipeline/jp/tests/conftest.py`, the tests under `pipeline/jp/tests/` that read D4 inputs, new `pipeline/jp/tests/fixtures/inputs/`, `docs/runbooks/course-material-upload.md`
- Plan slice: `publish.py` and `catalog.py` read their inputs (drafts, source bundles, corrections, particle files, uses, judge review) from the folder named by `JP_COURSE_INPUT_DIR`, outside the repo. Tests use a small made-up input set under `pipeline/jp/tests/fixtures/inputs/`. `docs/japanese-lessons.md` keeps Mark's course counts, and `test_catalog_sources.py` checks them only when `JP_COURSE_INPUT_DIR` names a real folder, and skips otherwise. Checks that prove real course content (頭が痛いんです) run the same way (backstop 6). The runbook names the variable.
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests -q`
- deps: [19]

### Task 29: Signed out, the app opens on the login screen
- Files: `lib/flutter_flow/nav/nav.dart`, `lib/components/pages/quiet_room_mastery/tonight_card.dart`, `lib/components/pages/quiet_room_auth/quiet_room_login_widget.dart`, new `test/signed_out_start_test.dart`, `test/web_routes_smoke_test.dart`
- Plan slice: the course needs an account, so a signed-out launch opens the login screen, not the Japanese home (#306). `/` and the error route both open it, on the phone and the web. Sign-in still reaches Today. The Tonight card shows plain words when the course cannot load, never the `CourseUnavailable` type name.
- Done when: `/c/src/flutter/bin/flutter test test/signed_out_start_test.dart && /c/src/flutter/bin/flutter test --platform chrome test/web_routes_smoke_test.dart`
- deps: [27]

### Task 30: Course cache key check and one download per path
- Files: `lib/quiet_room/course_source.dart`, `lib/quiet_room/course_cache_io.dart`, new `test/course_cache_hardening_test.dart`
- Plan slice: `CourseManifest.fromJson` keeps a `files` key only when it is `kCourseLessonsFile` or `kCourseGrammarFile`, and a picture key only when it is a plain `.webp` name with no `/`, `` or `..` (#297). `fetch` keeps one download in flight per path, so a shown picture and the picture prefetch share it and never write one `.part` file twice (#302).
- Done when: `/c/src/flutter/bin/flutter test test/course_cache_hardening_test.dart`
- deps: [19]

### Task 31: The mastery rule rebuild retries after the course loads
- Files: `lib/components/pages/quiet_room_mastery/jp_store_sqlite.dart`, new `test/mastery_rebuild_retry_test.dart`
- Plan slice: when `upgradeMasteryRule` fails because the course is unavailable, the rebuild runs again in the same app run once the course loads, not only at the next launch (#303). Its comment names when it retries.
- Done when: `/c/src/flutter/bin/flutter test test/mastery_rebuild_retry_test.dart`
- deps: [19]

### Task 20: Remove course material from the tree
- Files: `pubspec.yaml`, every D4 path (deleted), `docs/standards.md`
- Plan slice: Mark uploads his course first (runbook, backstop row 3). Then delete every D4 path and the asset entries. Point the "Verify a lesson file has one loader" command in `docs/standards.md` at the course loader (#304).
- Done when: `test "$(git ls-files assets/lessons pipeline/jp/drafts pipeline/jp/review 'pipeline/jp/fixtures/*/lesson_bundle.json' pipeline/jp/corrections.json pipeline/jp/particle_sentences.json pipeline/jp/particle_clozes.json pipeline/jp/particle_english.json pipeline/jp/uses.json | wc -l)" -eq 0`
- deps: [19, 27, 28]

### Task 21: Rewrite history (operator, Mark confirms first)
- Files: new `docs/runbooks/course-material-history.md`
- Plan slice: back up the repo, run `git filter-repo` on every D4 path, force-push every branch, close or rebase open PRs, re-clone every worktree. Same steps as the 10/26 password removal.
- Done when: None — Mark runs the history rewrite and End state 20's check by hand after this runbook merges (approval gate ruling, 2026-11-30)
- deps: [20]

### Task 32: CI fails if course material comes back
- Files: new `test/course_material_absent_test.dart`
- Plan slice: the test runs `git ls-files` over every D4 path (`assets/lessons pipeline/jp/drafts pipeline/jp/review 'pipeline/jp/fixtures/*/lesson_bundle.json' pipeline/jp/corrections.json pipeline/jp/particle_sentences.json pipeline/jp/particle_clozes.json pipeline/jp/particle_english.json pipeline/jp/uses.json`) and fails if git tracks any file there. The `analyze-and-test` CI job runs it through `flutter test`. Untracked files such as `assets/lessons/lab/` stay visible to `git status`, so add no `.gitignore` entry (operator ruling 2026-12-06).
- Done when: `/c/src/flutter/bin/flutter test test/course_material_absent_test.dart`
- deps: [20]

### Task 33: The OPM model draws the Learning and Mastery rule
- Files: `docs/opm-lesson-extraction.md`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.drawio`
- Plan slice: redraw the mastery part of the OPM model to the Learning and Mastery rule in `mastery_rule.dart`. Remove the old four-clears path and the two-clears regain. Edit the three files together: run the generator to write the `.drawio`, so `test_opm_sync.py` stays green (operator ruling 2026-12-06).
- Done when: `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests/test_opm_sync.py -q && test "$(cat docs/opm-lesson-extraction.md docs/opm-lesson-extraction.gen.js docs/opm-lesson-extraction.drawio | grep -ciE "clears on four days|two clears|clears: 0 to 4|of 4 clears|2 clears")" -eq 0`
- deps: [22]

### Task 22: Docs and ship
- Files: `docs/japanese-lessons.md`, `docs/testing/journeys.md`, `mastery_rule.dart` (old-rule constants and comments), `plan_builder.dart` (comments), `quiet_room_japanese_widget.dart` (comments), `quiet_room_speak_widget.dart` (comments), `test/mastery_rule_test.dart`, `test/seed_test.dart`, `test/item_detail_test.dart`, `test/mastery_debug_test.dart`
- Plan slice: rewrite both docs to the new rule and the daily lesson. Each number the docs mention (credits per format, check windows, daily caps) points at its constant in code or the spec section instead of restating the value. Remove every old-rule label and constant. Legacy wire values stay (D18). Deploy the web after CI. Install on the phone only after CI is all green.
- Done when: `test "$(grep -rniE "(4|four)[[:space:]]+clears|kClearsToMaster|kFinalGapDays|kRegainClears|keep[-_ ]?sharp|warm[-_ ]?up" lib docs/japanese-lessons.md docs/testing/journeys.md --exclude=attempt.dart | grep -vE "Source\.keepSharp|'keepSharp'|keepSharpRan" | wc -l)" -eq 0`
- deps: [10, 11, 21, 29, 30, 31]

## Deferred validations (backstops)

1. Every device runs the Phase 0 release before Phase 1 merges · why deferred: needs Mark's real phone and browser, which CI cannot reach · runner: Mark, after the Phase 0 deploy and before the first Phase 1 merge.
2. A week of real daily lessons feels right: about 15 minutes, new words each day, surprise checks never in a pile · why deferred: needs a week of real use, which no test can stand in for · runner: Mark, in the week after Phase 3 lands.
3. Mark's course uploads to his account and the first load on mobile data is acceptable · why deferred: needs his account, his course files and a real phone network · runner: Mark, per `docs/runbooks/course-material-upload.md`, before Task 20 merges.
4. On the phone, a say card scored by Azure feels fair, and the practice screen accepts 頭が痛いんです · why deferred: needs the real microphone and the live Azure function · runner: Mark, after Phase 2 lands.
5. A fresh clone holds no D4 path in any commit (End state 20) · why deferred: the history rewrite force-pushes every branch, so it runs outside WAR · runner: Mark, per `docs/runbooks/course-material-history.md`, after the WAR run lands its last phase.
6. 頭が痛いんです still matches on the practice screen against the real course, and the catalog counts in `docs/japanese-lessons.md` match it · why deferred: after Task 20 the real course lives only in Mark's local folder and account, which CI cannot reach · runner: Mark, after Task 20 lands, with `JP_COURSE_DIR` and `JP_COURSE_INPUT_DIR` set: `/c/src/flutter/bin/flutter test test/speech_service_test.dart` and `pytest pipeline/jp/tests`.

## Notes

- This plan replaces the 11/02 mastery queue plan's rule (4 clears, 21-day gap) and its plan sections.
- Files written by more than one task: `probe_widgets.dart` (Tasks 7, 8, 9, 10, 19), `jp_event.dart` (Tasks 1, 5), `jp_store.dart` (Tasks 1, 3), `item_catalog.dart` (Tasks 1, 2, 7), `firestore.rules` (Tasks 14, 18, 19), `quiet_room_japanese_widget.dart` (Tasks 11, 12), `test/studied_test.dart` (Tasks 5, 13), `goal_checks.dart` (Tasks 16, 24), `test/web_routes_smoke_test.dart` (Tasks 15, 16, 17, 24), `lesson_catalog.dart` and `publish.py` (Tasks 9, 19), `mastery_rule.dart` (Tasks 1, 3), `session_widget.dart` (Tasks 3, 6, 7, 8), `quiet_room_japanese_widget.dart` (Tasks 3, 6, 11, 12), `plan_builder.dart` (Tasks 3, 6), `test/mastery_rule_test.dart` (Tasks 1, 3). Same-phase writers carry a `deps` edge.
- Tasks 23 and 24 were added at red-team round 1, so their numbers run out of order.
- Amended 2026-12-03 (operator look-ahead): Task 20 moved to Phase 6 so the Phase 5 checkpoint waits for the course upload (backstop 3). Phase 6 claims End state 12. Task 22 owns the old-rule constants and comments, and its check skips the D18 wire values. End state 20 is backstop 5.
- Amended 2026-12-04 (Phase 3 operator rulings): Tasks 25 and 26 join Phase 4. Task 25 brings the Tonight card to the signed-in Today screen. Task 26 adds one shared goal source. `quiet_room_japanese_widget.dart` and `quiet_room_today_widget.dart` are written by Tasks 25 and 26, joined by a `deps` edge.
- Amended 2026-12-05 (Phase 5 hold, operator rulings): Task 19 lands without moving the tests. Tasks 27 and 28 join Phase 6 and move the Flutter tests and the pipeline inputs before Task 20. End state 10 keeps its Phase 2 proof, and its real-course part after Task 20 is backstop 6.
- Amended 2026-12-05 (Phase 5 checkpoint, operator go): Tasks 29, 30 and 31 join Phase 6 for #306, #297, #302 and #303. Task 20 also fixes the `docs/standards.md` verify command (#304). Task 29 waits for Task 27 because both write `test/web_routes_smoke_test.dart`. Backstop 3: the course upload ran on 2026-12-05 (683 files), and the first load on mobile data took about 5 seconds.
- Amended 2026-12-06 (Phase 6 hold, operator go): Task 28 Done when runs pytest through the pipeline venv, because no `pytest` is on the shell PATH.
- Amended 2026-12-06 (second Phase 6 hold, operator rulings): Task 32 adds a CI test that fails if git tracks a D4 path. Task 33 redraws the OPM model to the new rule. Task 22 relaunches alone with its unaudited commit 6204f00 re-audited.
- The prototype (`habitcrafts-prototype-study`, branch `study/students`) shows each screen. It stays local because it reads the course material from a git-ignored account file.

## Open decisions

None.
