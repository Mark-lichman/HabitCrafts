# Test plan: Learning and Mastery Pathways in the app (Japanese)

Tests for `docs/plans/2026-11-30-learning-mastery-build.md`. The rules come from
`docs/learning-and-mastery-pathways.md`. The journeys are J13 to J18 in `docs/testing/journeys.md`.

## Scope

In: the replay fold (Learning, Mastery), the surprise check scheduler, the daily practice and extra
practice, studied lessons, teach and hear cards, help without penalty, speech matching, the home
screen and core skill counts, goals (tree, setup, "I did it", reminders), course material per
account, and the history rewrite.

Out: the second subject, the kanji track, coach edits, and AI goal checks (behind a flag, off).

## Test levels

| Level | Tool | Runs where | What it proves |
|---|---|---|---|
| Unit and replay | `flutter test` | CI `analyze-and-test` | Rules as pure functions of the event log |
| Simulation | `flutter test` with `test/support/synthetic_learner.dart` and a fake clock | CI | Behavior over weeks: windows, caps, daily new limit |
| Widget | `flutter test` | CI | Cards, labels, help, home screen, goal screens |
| Web | `flutter test --platform chrome` | CI `web-build-and-chrome-tests` | The same screens on the web |
| Rules | Firestore and Storage emulators, `npm --prefix firebase/rules-tests test` | CI `firestore-rules-tests` | Owner-only goals and course material |
| Real record | A script over Mark's exported record | Dev machine, once per phase that changes the fold | No loss, sensible counts |
| Compatibility | Two app builds against the emulators | Dev machine, before Phase 1 merges | Old and new versions sync together |
| Phone by hand | Mark, a script below | Mark's phone, after CI is green | Speech, keyboard, pictures offline, feel |

## 1. Unit and replay tests

Each row is a test file. Every test states the rule it checks in its name.

| Task | Test file | Cases |
|---|---|---|
| 1 | `test/jp_event_test.dart`, `test/jp_store_test.dart`, `test/jp_sync_test.dart`, `test/study_export_test.dart` (new), `test/mastery_rule_test.dart` | An unknown kind parses as `unknown` and keeps its raw wire name. Every store keeps it as an opaque event. Sync and export write it back unchanged. Import keeps or skips an unknown line without throwing. Replay skips it. An unknown grade, source or template replays as no change. |
| 2 | `test/attempt_test.dart` | A right answer earns 1 credit in its format. A second right answer the same day in the same format earns nothing. Hint, look at the sheet and reveal earn nothing and are not a miss. The local day boundary uses the device's time zone. |
| 3 | `test/mastery_rule_test.dart` | Pick needs 1, hear, say and write need 3. An item without a format skips it. All needs met → waiting. A miss while learning keeps the ticks. A replay of the same log twice gives the same states. |
| 4 | `test/check_scheduler_test.dart` | Check 1 falls 2 to 5 days after waiting, check 2 5 to 12 after check 1, check 3 12 to 21 after check 2. The same item and day give the same check day on any device. 2 of 3 checks use write or say. No day holds more than 3 checks; extra checks move to the next free day. A miss before Mastered → learning from zero. 3 right → Mastered. A miss after Mastered → checks reset to 0, label stays. |
| 5 | `test/studied_test.dart`, `test/seed_test.dart` | First launch writes words 2 to 30 and grammar 26 to 31. A toggle off then on restores the state. The later event wins across devices. "Met" needs the same hiragana AND a shared meaning (は "tooth" does not meet は "leaf"). A grammar pattern is met through its grammar lesson. |
| 23 | `test/goal_model_test.dart` | Skill status and gates. An empty goal source. A unit counts once across goals, not for a goal that began after it was known, and on the day it reaches Mastered or its skill is done. |
| 6 | `test/daily_practice_test.dart` (absorbs the old `test/plan_builder_test.dart`, which is deleted), `test/welcome_back_test.dart` | 10 items, fewer only when the pools run short. With no goals, studied lessons only; with no goal and nothing studied, the first lessons of the course, each taught (#322). At most 3 surprise checks. At most 2 new, each a teach card then a pick. Order New, Practice, Keep. Keep first when space is short. New pauses once the practice passes about 15 minutes. With a stored goal, New comes from its open small goals, nearest due date first. 2 places for studied words no goal uses, latest lesson first. 8 new a day, 12 when the previous queue is done. Extra practice: no checks, only formats not earned today, new counts toward the day's cap. Welcome back after 2 or more missed days pauses New. |
| 9 | `test/pronunciation_service_test.dart`, `test/speech_service_test.dart`, `pipeline/jp/tests/test_speech_kanji.py` | Azure keeps scoring say cards. A failed Azure call, a failed sign-in or silence is unscored. The learner can play back their recording. On the practice screen, 頭が痛いんです matches あたまが いたいんです through its speech-only kanji form. Listening ends after a silence that follows speech, never before speech. |
| 12 | `test/core_skills_test.dart` | Words = Mastered words out of every word on the sheets, with studied apart. Studying a lesson adds no point. A word in two goals counts once. Adding a sheet raises the total. |
| 14 | `firebase/rules-tests/goals_rules.test.js`, `test/goal_store_test.dart` | Only the owner reads and writes `users/{uid}/jp_goals`. Anonymous users cannot. Account delete removes goals. |
| 18 | `flutter analyze`, `grep -rn GoalsRecord lib` | The old `goals` record, its queries and the Lifestyle tab are gone. |
| 19 | `firebase/rules-tests/course_rules.test.js` (Storage emulator), `test/lesson_catalog_test.dart`, `pipeline/jp/tests/*` | Only the owner reads course files. The catalog loads from the account, then from cache with the network off. Item ids match the old asset ids. |

## 2. Simulation tests

`test/learning_mastery_simulation_test.dart` (Task 6) runs the synthetic learner on a fake clock.

1. **30 days, always right.** Each item leaves Learning no sooner than day 3. No item reaches
   Mastered before 19 days after it left Learning (2 + 5 + 12 at the earliest). No day has more
   checks than the cap.
2. **30 days, 80% right.** Missed checks return items to Learning. The daily practice stays at
   10 items. No day holds more than 3 checks.
3. **A 5-day break.** Day 6 opens Welcome back with New paused. No item changes state because of
   the break. Overdue checks spread over the next days, never one pile.
4. **Extra practice every day.** Learning goes faster, but no format earns twice in a day, and no
   check moves earlier.
5. **Studied lessons change mid-run.** Unmarking a lesson turns its goal items new (teach card
   next time). Marking it again restores them.

## 3. Widget and web tests

| Task | Test file | Cases |
|---|---|---|
| 7 | `test/session_widget_test.dart`, `test/probe_widgets_test.dart` | A teach card shows picture, meaning, audio, Speak and, for a pattern, its grammar point. It earns nothing. The pick of the same item follows. A hear card plays audio and shows no Japanese text. |
| 8 | `test/probe_widgets_test.dart`, `test/session_widget_test.dart` | After the second try, the item returns later in the same session, at most twice. Hint shows the first hiragana. "Look at lesson N" opens the lesson with the item marked, and closing it returns to the same card. Both mark the answer "no credit, not a miss". A wrong answer gets one more try. |
| 10 | `test/probe_widgets_test.dart`, `test/item_detail_test.dart`, `test/mastery_debug_test.dart` | Ticks per format while learning, checks while waiting. No check date appears anywhere. |
| 11 | `test/quiet_room_today_tonight_test.dart` | The hero shows one card count and parts that add up to it. Done shows "Done. Close the app.", what moved, and Extra practice. No session dots. |
| 13 | `test/studied_test.dart` (widget part) | Each lesson has a Studied toggle. A toggle shows what moved. Grammar headings use plain English names. |
| 15 | `test/goal_tree_test.dart` | Crown shows skills done. Locked skills name their gate. Each skill has one bar. Tap opens each item as Mastered, waiting or learning. |
| 16 | `test/goal_setup_test.dart` | Under 4 recommended goals plus "Write my own". The key phrase, 3 success questions, end date and milestone are required. The pace line warns above the daily new limit. An exam sheet starts a small goal with the exam date. |
| 24 | `test/big_goal_test.dart` | A big goal by the guided path or free text. The if-then is required. A weekly check-in day. Pass, ask or fail per check. Pause and drop. |
| 17 | `test/self_assessment_test.dart` | "Do it again" and "Level up". The whole goal completes at any time. The can-do adds 1 Conversation point tagged "you said". "I did it" opens only with nothing in Learning. Every answer is one tap. The celebration quotes the key phrase. The English trend updates. Reminder the day before shows the key phrase. |
| 15, 16, 17, 24 | `test/web_routes_smoke_test.dart` (`--platform chrome`) | Every new route opens in Chrome with no uncaught error. |

## 4. Your real record

Run before each merge that changes the fold (Tasks 3, 4, 5, 6).

1. Export the study record from the phone (the study record export, `study_export.dart`).
2. Run `/c/src/flutter/bin/flutter test tool/replay_report.dart --dart-define=EXPORT=<path to the export file>` (built in Task 3) on the old and the new build.
3. Pass when:
   - the event count is equal (nothing lost),
   - every item has a state (learning, waiting or Mastered),
   - Mastered under the new rule is 0 or explained item by item (A1),
   - items in studied lessons count as met, and goal items outside them show as new.
4. Keep the report in the PR description. Never commit the export: it holds course words.

## 5. Old and new versions together

Run once, before Phase 1 merges, against the emulators.

1. Build A = the Phase 0 release. Build B = the first build that writes a `studied` event.
2. Sign both into the same emulator account.
3. B writes `studied` events and new templates. A syncs.
4. Pass when A keeps syncing with no error, its counts stay sane, and A re-uploads nothing it did
   not write.
5. Then update A to B. Pass when the `studied` events now apply.

## 6. Phone by hand (Mark)

Only after the PR's CI is all green. About 20 minutes.

1. Open Japanese. The home shows one card count, no dots.
2. Start the daily practice. A new word opens with a teach card and a picture.
3. On a say card, say the word. Azure scores it. On the practice screen, say 頭が痛いんです. It counts as right.
4. Say nothing on a say card. It shows unscored, not wrong.
5. On a write card, use the Japanese keyboard. A katakana answer for a hiragana word counts.
6. Tap Hint, then "Look at lesson N", then come back. The card is the same, no tick.
7. Finish. Open Extra practice. It has no surprise checks.
8. Open Your tree in the Library. Unmark a studied sheet. Confirm the change. The notice says what moved.
9. Open the goal. The tree shows the crown, the branches and the roots.
10. Turn on airplane mode, close and reopen. Pictures and lessons still load.

Write each result on the PR: pass, or what happened.

## 7. History rewrite

On a fresh clone after Task 21:

- `git log --all --oneline -- assets/lessons pipeline/jp/drafts pipeline/jp/review | wc -l` prints `0`, and the same for every other course-material path in the build plan's D4.
- `git grep -i "きょうしつ" $(git rev-list --all) | wc -l` prints `0` (a word from lesson 3).
- GitHub shows no open PR that still holds the old commits.

## Exit criteria

- Every test above passes in CI.
- The real record report passes on the final build.
- The compatibility run passed before Phase 1 merged.
- Mark's phone script passes.
- J13 to J18 in `docs/testing/journeys.md` move from `UNVERIFIED` to `WORKS` after the phone run.
