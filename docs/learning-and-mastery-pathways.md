# Learning and Mastery Pathways

How a Japanese study item moves from new to Mastered, how small goals are completed, and how
points count. Mark approved these rules on 2026-11-29.

🚨 **Code owns every rule number.** This doc states each rule and names the constant that holds
its number. It never restates the value, so the doc cannot drift from the app.

| Number | Constant | File |
| --- | --- | --- |
| Right answers each format needs (ticks) | `kFormatCreditsNeeded` | `lib/components/pages/quiet_room_mastery/attempt.dart` |
| Surprise checks to Mastered | `kChecksToMaster` | `lib/components/pages/quiet_room_mastery/mastery_rule.dart` |
| Check windows, in days | `kCheckWindows` (defined), placed by `checkOffset` | `mastery_rule.dart`, `lib/components/pages/quiet_room_mastery/check_scheduler.dart` |
| Checks a day, checks in write or say | `kChecksPerDay`, `kProductionChecks` | `check_scheduler.dart` |
| New items a day, and after a finished day | `kNewPerDay`, `kNewPerDayFinished` | `lib/components/pages/quiet_room_mastery/plan_builder.dart` |
| New items in one practice, new to the learner a day | `kNewPerLesson`, `kTeachPerDay` | `plan_builder.dart` |
| Practice size, time target and ceiling | `kLessonSize`, `kTargetSeconds`, `kCeilingSeconds` | `plan_builder.dart` |
| Places for studied words no goal uses | `kStudiedWordPlaces` | `plan_builder.dart` |
| Shortest and longest small goal, in days | `kSmallGoalMinDays`, `kSmallGoalMaxDays` | `lib/quiet_room/goals/goal_checks.dart` |
| Recommended small goals shown at most | `kMaxRecommendations` | `lib/quiet_room/goals/goal_setup_widget.dart` |
| Success questions on each small goal | `kSuccessQuestionCount` | `lib/quiet_room/goals/goal_model.dart` |
| Predicted recall the scheduler aims for after Mastered | `fsrsDesiredRetention` | `lib/components/pages/quiet_room_mastery/fsrs.dart` |
| Lesson time target | `kLessonTargetMinutes` (plan 2026-12-16, Task 4) | `lib/quiet_room/lessons/lesson_builder.dart` |
| Days a lesson stays a source of new items | `kRecentLessonDays` (plan 2026-12-16, Task 7) | `lib/quiet_room/lessons/daily_choosing.dart` |
| Width where the tree panel sits beside the session | `kWideLayoutBreakpoint` (plan 2026-12-16, Task 9) | `lib/quiet_room/tree/session_layout.dart` |

`kLessonSize` and `kNewPerLesson` keep their older names but size daily practice, not a lesson.

The constants `kLessonTargetMinutes`, `kRecentLessonDays` and `kWideLayoutBreakpoint` arrive with plan `docs/plans/2026-12-16-lessons-and-learning-tree.md`.
The lessons, the learning tree and the layout are in `docs/design/lessons-and-learning-tree.md`.

Source of record for review and comments: the Claude Doc "HabitCrafts Learning and Mastery
Pathways" (https://claude.ai/artifact/8uL1f7GP5upSZESEipqNR4). This file is the repo copy.

## Summary

An item is Mastered when it passes the Learning pathway, then a set of surprise checks spread
over several weeks.

- **Lessons:** a lesson is a cut of one sheet, aimed at the lesson time target. A lesson teaches
  new items and counts toward Learning, never toward Mastery.
- **Learning pathway:** the learner answers an item right without help, in every format it has,
  on separate days.
- **Mastery pathway:** surprise checks (`kChecksToMaster`) land on pseudo-random days inside fixed
  windows. All of them right without help means Mastered.
- **Goal skills:** small goals, written as can-do sentences, build the 5 core skills. The learner
  completes them with a short self-assessment.
- **Daily practice:** each day mixes new items (taught first), practice on items in Learning, and
  surprise checks. Daily practice is the Mastery path. Items not on the learner's lesson sheets
  count as new.
- **Points:** real units. One point is one thing proven, counted on the day it reaches Mastered.
- **Good goals:** 7 checks (C1 to C7) at two levels. A small goal is measurable and ends in a
  dated real-world milestone.

```mermaid
flowchart LR
  L[Learning] -->|window 1| C1[Check 1]
  C1 -->|window 2| C2[Check 2]
  C2 -->|window 3| C3[Check 3]
  C3 --> M[Mastered]
  C1 -. miss .-> L
  C2 -. miss .-> L
  C3 -. miss .-> L
  M -. review miss: checks reset to 0 .-> C1
```

Each check window counts from the step before it. `kCheckWindows` in `mastery_rule.dart` holds the
windows, and `check_scheduler.dart` picks the day inside each one. A miss on a check restarts
Learning, but a miss on a later review only restarts the checks.

The 5 core skills are Words, Kanji, Grammar, Listening and Conversation.

## Lessons

Mark set these rules on 2026-12-16. The design doc `docs/design/lessons-and-learning-tree.md`
shows the screens.

1. **What a lesson is.** A lesson is a cut of one sheet's items, in the sheet's order, aimed at
   the lesson time target (`kLessonTargetMinutes`). No lesson runs past the top of the target
   (`kLessonMaxMinutes`). The cut keeps a pattern with the words its examples use while it fits
   one lesson. Only a pattern, table or example set too big for one lesson splits across lessons
   (#568). A short last lesson stands. A big sheet gives a few lessons.
2. **Lessons feed Learning.** A lesson teaches new items. A first-run lesson answer earns Learning
   ticks by the same rule as daily practice (Learning rules 2 and 3).
3. **Never a check.** A lesson answer never counts as a surprise check, right or wrong.
4. **First run and repeat.** A lesson's first run ends when its last answerable try is answered.
   A side event records it, so every device agrees. A repeat of a lesson changes no tick and no
   check.
5. **The rule card.** The lesson's rule card is one tap away. Opening it during a try voids that
   try's tick.
6. **The misses round.** Wrong answers return at the end of the lesson. A misses-round answer that
   is right with no help earns the day's tick.

## Learning pathway

An item finishes Learning after enough right answers without help in each format it has, each on
a different day. `kFormatCreditsNeeded` in `attempt.dart` sets the count per format: pick needs
fewer than the others. Each counted right answer is a tick. The item then enters the Mastery
pathway.

### Formats

| Format | What the learner does | Feeds |
| --- | --- | --- |
| Write | Types the answer (hiragana for Japanese) | The item's core skill |
| Say | Says the answer aloud. Speech recognition scores it. | The item's core skill |
| Hear | Hears audio only, then picks or types the meaning | Listening |
| Pick | Picks the answer from choices | The item's core skill |

An item uses only the formats it has. If a format does not exist for an item, the rule skips it.

### Sources

The learner's lesson sheets decide what counts as already met.

| Source | What the app assumes | First time in daily practice |
| --- | --- | --- |
| On a lesson sheet | The learner met it in class or on the sheet. | Goes straight to practice. |
| Not on a lesson sheet | Completely new, even if a goal lists it. | A teach card first, then an easy pick. |

A teach card shows the item, its meaning, audio and one example sentence. For a grammar pattern it
also explains what the pattern means. A teach card earns no credit.

### Rules

1. **New items.** A new item appears on its own first. An item not on a lesson sheet opens with a
   teach card. Later reviews mix it with other items and formats.
2. **One credit a day.** A right answer counts at most once per format per day. Learning therefore
   takes at least as many days as the largest count in `kFormatCreditsNeeded`.
3. **Without help.** A right answer counts only with no partial hint and no reveal. "Show English"
   is free in write and say, not in pick.
4. **Hint ladder.** The learner tries first. Then a partial hint (the first hiragana, or the
   grammar pattern name), then the full answer. A partial hint or a reveal earns no credit, but
   the item stays in review. At any step, the learner can open the item's lesson sheet with the
   item marked. Closing it returns to the same card. It earns no credit and is not a miss.
5. **Wrong answer.** The learner gets one more try before the answer shows. The item then returns
   later in the same session, with a cap on returns.
6. **Speech failure.** If speech recognition fails or hears nothing, the answer is "unscored", not
   wrong. The learner can retry or listen to their own recording. Only a recognized wrong word
   counts as a miss. The app compares readings in hiragana, not raw kanji transcripts.
7. **Sentence variety.** Each word and grammar pattern rotates through 3 or more example
   sentences. The first content work goes to grammar patterns.
8. **Kanji.** Kanji items show their components with a short memory story. Reading is trained in
   real words. Handwriting is not required.
9. **New items per day.** `kNewPerDay` by default. Up to `kNewPerDayFinished` only when the
   previous day's review queue is finished. New items pause when reviews pass the time target
   (`kTargetSeconds`). The default is encouragement, not a cap on lessons: a lesson may teach
   more new items in a day.

**Celebration.** A right answer gets quiet, specific feedback. The app never rewards minutes,
sessions or streaks.

## Mastery pathway

An item is Mastered after every surprise check (`kChecksToMaster`) is right without help. The
checks spread over several weeks. A miss before Mastered sends it back to Learning. Only daily
practice asks a check. A lesson never does.

### The checks

| Check | Lands on a pseudo-random day | Counted from |
| --- | --- | --- |
| 1 | Inside window 1 | The day Learning ends |
| 2 | Inside window 2 | Check 1 |
| 3 | Inside window 3 | Check 2 |

`kCheckWindows` in `mastery_rule.dart` holds each window's first and last day.
`check_scheduler.dart` picks the day.

### Rules

1. **Surprise.** The learner does not see check dates. The app picks each day at random inside its
   window.
2. **Format.** Each check uses a random format the item has. At least `kProductionChecks` of the
   checks use write or say.
3. **Without help.** The same rule as Learning: no partial hint, no reveal.
4. **Speech failure.** An unscored say answer is not a miss. The app asks again in another format
   the same day.
5. **Daily cap.** The app spreads checks across days and caps them per day (`kChecksPerDay`), so no
   day gets a pile.
6. **Miss before Mastered.** The item returns to Learning and starts again from zero in every
   format.
7. **Mastered.** After the last right check (`kChecksToMaster`). The item's unit counts that day.
8. **After Mastered.** The item resurfaces as an occasional surprise in daily practice, never as
   a scheduled review the learner sees. The app's scheduler (FSRS, a spaced repetition scheduler)
   picks the day, at the target predicted recall (`fsrsDesiredRetention`). A miss keeps the Mastered label but resets the check
   count to 0. The item then needs a full new set of surprise checks. Points never go down.
9. **Old rule.** Items Mastered under the old rule stay Mastered. No item reached it, so this has
   no effect.

**Why the last window is the longest.** It is not the habit myth. Cepeda 2008 found a
gap of about three weeks close to the best review gap for remembering something for a year. Habit
formation is a separate matter: a median of 66 days (Lally 2010).

## Daily practice

Daily practice is the Mastery path. Each day's practice balances 2 aims: keep what the learner
knows, and move toward the goal with new material. The practice does not name the goal. The goal's
progress shows after the practice ends.

Home shows daily practice beside one lesson suggestion: the oldest unfinished lesson, with
"Choose another". `daily_choosing.dart` picks it (plan 2026-12-16, Task 7).

### What goes in

| Part | What it is | Share of the items | Source |
| --- | --- | --- | --- |
| New | Items the learner has not practiced. One not on a sheet opens with a teach card. | About 20%, at most `kNewPerLesson` | The goal's open small goals, nearest due date first. With no goal, the studied lessons in lesson order. With no goal and nothing studied, the first lessons of the course (rule 8). Rule 10 filters all three sources: lesson items, goal items and the rule 8 fallback count as New only while they come from unfinished lessons of the recent window. Foundation items sit on no lesson and pass the filter (rule 10) |
| Practice | Items in Learning | About 50% | Goal items from sheets, then goal items a lesson taught, plus `kStudiedWordPlaces` places for studied words no goal uses |
| Keep | Surprise checks, and Mastered items resurfacing as occasional surprises | About 30% | What the schedule picks for today |

### Order

1. New items open the practice: a teach card, then an easy pick of the same item.
2. Practice follows, with formats mixed.
3. Keep items close the practice. A surprise check never follows straight after its teach card.

### Rules

1. **Size.** Aimed at the time target (`kTargetSeconds`), stopping before the ceiling
   (`kCeilingSeconds`). It holds up to `kLessonSize` items, plus their teach cards.
2. **Keep comes first when space is short.** If due checks fill the practice, new items pause for
   the day. Practice shrinks before Keep does.
3. **New every day when possible.** If the Keep part is light, the practice still includes at least
   1 new item, so the goal keeps moving.
4. **Sheets first.** Practice draws goal items from sheets, then goal items a lesson taught. It
   keeps `kStudiedWordPlaces` places for studied words that no goal uses, latest lesson first. If
   goal items run short, studied words fill the rest. In New and Practice, a goal word that a
   lesson merged into another word gives its place to that word.
5. **Two kinds of new.** "New to the learner" means not on a sheet, so it needs teaching. "New to
   Learning" means met on a sheet but not yet practiced. The daily count of new items (Learning
   rule 9) counts both kinds. At most `kTeachPerDay` of them are new to the learner.
6. **After the practice.** The done screen and Tonight show what moved on the goal: words that
   left Learning, checks passed, and a small goal that became ready.
7. **Extra practice.** After daily practice, the learner can start extra practice as often as
   they want. It counts toward Learning. A format still earns credit once a day (Learning rule 2),
   so extra practice trains formats the item has not earned today. Extra practice has no surprise
   checks. Its new items count toward the same daily count. A tap that finds nothing to practice
   says why, for example that today's new items are all used.
8. **A first practice with nothing studied.** With no goal and no lesson marked studied (a new
   learner, or one after a reset), New takes words and grammar from the first lessons of the
   course, a word then a grammar point in turn, lowest lesson first. None is on a sheet, so each
   opens with a teach card, and the caps of rule 5 hold. Once a lesson is marked studied or a
   goal supplies items, New comes from them again (operator ruling 2026-12-06, #322). Rule 10
   still filters this fallback. A first-course item is New only while it comes from an
   unfinished lesson of the recent window.
9. **Never done with nothing to do.** A day whose practice held nothing is never shown as done. If
   the course is empty, or did not load, the practice card says so.
10. **New only from recent lessons.** Every source of New items passes this filter: lesson items,
    goal items and the first-course fallback of rule 8. An item counts as New only while it comes
    from an unfinished lesson added in the recent window (`kRecentLessonDays`, plan 2026-12-16,
    Task 7). A lesson is added on the day its sheet was marked studied or on the day of its first
    lesson answer, whichever is earlier. A goal item or a first-course item outside that window
    waits (operator ruling 2026-12-16). Foundation items (conjugation ideas, verb pairs and
    table rows) sit on no lesson, so the filter lets them through, and a grammar point still
    opens after its conjugation ideas (operator ruling 2026-12-17). A learner with no lesson
    answer and no studied sheet still gets no New from a lesson. The numbers of rules 1 and 5
    and Learning rule 9 stay.

**Known gap.** Goals with aggressive dates should allow the learner to focus more on new material,
as a tradeoff against practice and mastery. The shares above are fixed for now. A later version
sets them from the goal's target date.

## Goal skills

A goal skill is a small goal, written as a can-do, that builds core skills. The learner says when
it is done through a short self-assessment. The app records no conversations.

### Setting a small goal

1. The app shows a few recommended small goals, up to `kMaxRecommendations`, tied to the big goal, plus "Write my own".
2. The learner edits a recommended goal in a few fields: topic, person, condition. A self-made
   goal gets the can-do pattern and an example.
3. The goal reads "I can [action] about [topic] with [person], [condition]." Its words and grammar
   sit under it as tools.
4. A small goal runs between `kSmallGoalMinDays` and `kSmallGoalMaxDays` days and shows the big goal it serves.
5. The learner picks a key phrase: the line they plan to say. The celebration quotes it.
6. An if-then plan is optional: "When Takako-san asks about lunch, I will…"
7. The learner writes the success questions (`kSuccessQuestionCount`) at creation (below).
8. An exam is a small goal. The exam date becomes its end date. Its words and patterns join the
   same daily practice and mastery rule. There is no separate exam plan.

### Success questions

Each is a yes or no "Did I…?" about a real event, never "Do I feel able to…?". One question covers
the real world. One covers doing it without help or English.

*Example: Food talk.* "I can tell Takako-san what I like to eat and ask what she likes, in short
Japanese sentences." Tools: 40 food words, 〜が好きです, 〜はどうですか.

- Did I say what I like to eat in Japanese, outside the app?
- Did I ask Takako-san what she likes and understand her answer?
- Did I get through the food chat with at most a couple of English words?

*Example: Ask for advice.* "I can ask Takako-san for a simple recommendation in Japanese and react
to her answer." Tools: おすすめは何ですか, 〜はどうですか, そうですね, いいですね.

- Did I ask her for a recommendation in Japanese without reading it off my phone?
- Did I react to her suggestion with a Japanese phrase?
- Did I follow her answer well enough to ask one follow-up question?

### Completion self-assessment

The learner opens it when they feel a goal skill is done. Every answer takes one tap, with no
required free text.

1. The success questions (`kSuccessQuestionCount`), answered "Yes" or "Not yet".
2. "How much help did you need?" None, A little, A lot.
3. "How much English did you use?" None, A little (1 or 2 English words, then back to Japanese),
   A lot.
4. "How did it feel?" One word, from a starter list or added by the learner. A short celebration follows, specific and unexpected. It quotes the key phrase:
   "You talked food with Takako-san. お寿司が好きです。たかこさんは？"

### Rules

- A goal skill can be marked done only when its words and grammar have left Learning. A word that
  a lesson merged into another word counts with that word.
- The whole big goal (for example, coffee with Takako-san) can be marked complete at any time.
  Unfinished items stay in Learning and can join a new goal.
- A goal skill's can-do adds 1 Conversation on the learner's word. The "you said" tag shows it is
  self-reported.
- A "Not yet" answer or "A lot" of help does not block completion. The app offers "Do it again" or
  "Level up".
- "How much English" is a trend line on the big goal. It replaces the old "under 3 switches"
  target and seal. It is never a pass gate.
- The goal tree shows one bar per goal skill: its grown items, as "N of M grown". Grown means
  Young tree or further (`stageName()` in `lesson_end_widget.dart`). Tapping a skill opens a
  detail screen with each item as Mastered, waiting for a surprise check, or learning.
- When the big goal is complete, the learner compares then and now on its small goals. This is
  reflection, not a test.

## Good goals

A good goal is measurable, breaks into short steps, and connects to the learner's own reason.
Mark set these 3 criteria on 2026-11-27. Research turned them into 7 checks. Mark confirmed the
two levels below on 2026-11-29.

### The 7 checks

| Check | Rule | Mark's criterion | Checked by |
| --- | --- | --- | --- |
| C1 Owned | The why names a personal value, not only duty | Connects to real motivation | AI |
| C2 Approach-framed | The goal names something to gain, not something to avoid | Added by research | Rule |
| C3 End state and date | An observable result with a date. For a new, complex skill, a learning goal or a can-do passes. | Measurable | AI |
| C4 Realistic stretch | The target sits above the start point, and the pace fits the learner's time | Measurable | Rule (arithmetic) |
| C5 Short-term step | Big goal: a weekly action. Small goal: a dated real-world milestone. | Breaks into short steps | Rule |
| C6 If-then plan | "If [obstacle], then I will [action]." | Added by research | AI |
| C7 Check-in | Every 2 weeks or more often | Breaks into short steps | App default |

Each check is pass, ask or fail, never a score. A gap prompts a question, not a rejection.

### Two levels

| Part | Big goal | Small goal |
| --- | --- | --- |
| Example | Coffee with Takako-san | Food talk |
| Why (C1) | Asked once | Borrowed from the big goal |
| End state and date (C3) | Set by the learner with a due date when making the goal. Example: "By March 31, 2027, a 30-minute coffee with no English, or a little." | Can-do sentence, the success questions (`kSuccessQuestionCount`) and an end date ("by Dec 26") |
| Measures | How much English, from the completion self-assessments | Learning measure, judged by the app: 15 new words and 2 patterns grown. Real-world measure, judged by the learner: the milestone, with every success question "yes". |
| Stretch (C4) | The weeks and the weekly time fit the target | One line of math: "25 of 40 words known. 15 new fit in about 2 weeks." The pace uses the daily new-item count (`kNewPerDay`). A warning shows if open goals need more than the daily new-item limit. |
| Short-term step (C5) | A weekly action | A milestone: "At coffee on Sat, Dec 12, ask Takako-san what she likes to eat." |
| Key phrase | None | The line the learner plans to say, picked from the tools or written. The celebration quotes it. |
| If-then plan (C6) | Required | Offered, one tap to skip |
| Check-in (C7) | The weekly check-in | Borrowed from the big goal. The day before the milestone, a reminder shows the key phrase. On the milestone date, the app asks "Did it happen?" and opens the completion self-assessment. |
| Setup | Guided path (WOOP: Wish, Outcome, Obstacle, Plan) or free text with the quality check | A recommended goal with edits, or a self-made one, in under 2 minutes |

### Rules

- Each measure names its judge: the app, the learner, a tutor or a friend.
- A small goal has no study amount. The app already sets the daily study.
- The tools list shows before the can-do. Beginners on complex tasks do better with learning goals.
- Pausing or dropping a goal is a normal choice, never a failure.
- Every goal gets a due date when it is made. Mark confirmed this on 2026-11-29.
- The goal tree center shows skills done, for example "2 of 7 skills done".

## Points

One point is one thing proven: a word, a kanji, a grammar pattern, a listening check or a can-do.
Mark chose real units over weighted XP on 2026-11-29.

- A word, kanji or pattern counts on the day it reaches Mastered.
- A can-do counts on the day the learner completes its goal skill.
- A unit counts once, even if it sits in two goals. Items the learner knew before a goal began do
  not count for that goal.
- Points never go down and never buy anything. The app never gives points for minutes, sessions or
  streaks.
- Words and Grammar show two numbers, out of everything on the learner's sheets: Mastered (the
  points) and studied. Example: "Words: 4 Mastered. Studied: 547 of the 632 words on your sheets."
  Loading more sheets raises the total. Studying a lesson never adds a point. The other core
  skills run to a named level, for example "Listening 6 / 10: slow, clear talk".
- The moment a goal skill is marked done reports the units counted so far and the ones still
  waiting for Mastered: "Food talk done. 6 words and 1 can-do so far, 11 more when Mastered."

## What changes in the shipped app

The build plan `docs/plans/2026-11-30-learning-mastery-build.md` holds this list as its scope.
The lesson rules above are the scope of `docs/plans/2026-12-16-lessons-and-learning-tree.md`.
This doc changes no code.

**This spec is the master.** Where the app differs, the app changes to match (decided 2026-11-30).

1. Replace the old Mastered rule (a fixed count of clears with a long last gap) with the two
   pathways above.
2. Add per-format credit: one credit a day, with the count per format in `kFormatCreditsNeeded`.
3. Add the hear format (audio only).
4. Add a scheduler for the windowed surprise checks, with a daily cap.
5. Change the old clears chip to a tick count per format, then a check count.
6. Add the hint ladder and the second try after a wrong answer.
7. Treat a speech recognition failure as unscored. Compare readings in hiragana.
8. Set new items to `kNewPerDay` a day, up to `kNewPerDayFinished` when the previous queue is
   finished.
9. Add goal setting, success questions and the completion self-assessment.
10. Replace the daily plan sections (Warm-up, Repair, Due, Keep-sharp, New) with the daily
    practice mix: New first, then Practice, then Keep.
11. Add teach cards for new items, with the picture and, for a pattern, its grammar point.
12. Decide what counts as met from the lessons the learner marks as studied. The app's first-launch
    seed already asks this, so it becomes the source of truth for Sources.
13. Load course material per account: word lists, pictures, grammar lessons and studied lessons.
    The public repo ships no course material.
14. Add extra practice after daily practice (Daily practice rule 7).
15. Bring studied words that no goal uses into Practice (Daily practice rule 4).
16. Show Words and Grammar as Mastered and studied, out of everything on the sheets (Points).
17. Turn exam sheets into small goals with the exam date as the end date. Retire the separate
    exam plan.
18. Remove life areas from the goals page. They do not fit a study app.

**Blocker:** speech recognition is broken on the phone (#88). The say format and every say check
depend on it.

## Research references

Three research agents gathered these sources on 2026-11-29. Many were read through abstracts or
summaries, not full texts. "Unverified" marks a source the agents could not confirm.

| Rule | Source | Finding | Strength |
| --- | --- | --- | --- |
| Credits spread over days (Learning 2), the surprise checks | [Rawson and Dunlosky 2011](https://www.researchgate.net/publication/51251736) | 3 correct recalls, then spaced relearning sessions, give durable memory. Extra recalls in one session add little. | Strong |
| Credits spread over days | [Vaughn, Dunlosky and Rawson 2016](https://link.springer.com/10.3758/s13421-016-0606-y) | Later spaced relearning can outweigh extra correct recalls in the first session. Full results unverified. | Medium |
| Relearning gets faster | [Dunlosky et al. 2023](https://www.unh.edu/teaching-learning-resource-hub/sites/default/files/media/2023-06/itow-successive-relearning-dunlosky-greve-badali-wissman-rawson.pdf) | Each relearning session takes less time than the one before. | Strong |
| One credit a day | [Nakata 2017](https://www.cambridge.org/core/journals/studies-in-second-language-acquisition/article/does-repeated-practice-make-perfect-the-effects-of-withinsession-repeated-retrieval-on-second-language-vocabulary-learning/F14BA8A576CD2563D14CEA46E35D842E) | More retrievals in a session help, but per minute one retrieval gives the most gain. | Strong |
| Check windows, the gap before the last check | [Cepeda et al. 2008](https://www.evullab.org/pdf/CepedaVulRohrerWixtedPashler-PS-2008.pdf) | The best gap shrinks as a share of the retention time. A gap that is too short costs more than one too long. | Strong |
| Check windows | [Latimier, Peyre and Ramus 2021](https://link.springer.com/10.1007/s10648-020-09572-8) | Spaced beats massed retrieval (g = 0.74). Expanding and equal gaps do not differ. | Strong |
| Check windows | [Karpicke and Bauernschmidt 2011](https://pcllab.github.io/downloads/2011/2011_Karpicke_Bauernschmidt_JEPLMC.pdf) | Total spacing matters, not whether gaps expand. | Strong |
| Scheduler after Mastered | [Settles and Meeder 2016](https://aclanthology.org/P16-1174) | Duolingo's model predicts recall per item and raised engagement 12%. | Strong |
| Scheduler after Mastered | [Anki deck options (FSRS)](https://docs.ankiweb.net/deck-options.html) | FSRS schedules by a target retention, 90% by default. | Strong |
| Pick counts less, checks use write or say | [Laufer and Goldstein 2004](https://doi.org/10.1111/j.0023-8333.2004.00260.x) | Recognition is easier than recall at every word frequency level. | Strong |
| Pick counts less | [Kang, McDermott and Roediger 2007](https://www.gwern.net/docs/spaced-repetition/2007-kang.pdf) | With feedback, short-answer practice beats multiple choice on a later test. | Strong |
| Pick counts less | [Webb 2005](https://cambridge.org/core/journals/studies-in-second-language-acquisition/article/receptive-and-productive-vocabulary-learning-the-effects-of-reading-and-writing-on-word-knowledge/DDF362AE7B13D1949B1CD591DA2F3414) | Productive practice builds productive knowledge. No study tests a fixed format order. | Medium |
| Speech failure is unscored | [Inceoglu, Chen and Lim 2023](https://www.cambridge.org/core/journals/recall/article/assessment-of-l2-intelligibility-comparing-l1-listeners-and-automatic-speech-recognition/7E499AD990383AC65A9688BB5BE17887) | Speech recognition matched human judges for only 1 of 4 learners. | Medium |
| Speech failure is unscored | Ashwell and Elam 2017, JALT CALL 13(1) | About 89% accuracy for native speakers, 66% for Japanese learners of English. Seen only through a citing paper. | Weak |
| Say format | [Ngo, Chen and Lai 2024](https://www.cambridge.org/core/journals/recall/article/effectiveness-of-automatic-speech-recognition-in-eslefl-pronunciation-a-metaanalysis/A915444CF252B61D14961D2FE733822D) | Speech recognition practice helps pronunciation (g = 0.69). English learners only. | Medium |
| Hint ladder | [Kornell, Hays and Bjork 2009](https://pubmed.ncbi.nlm.nih.gov/19586265/) | A failed try before the answer still helps later recall. | Medium |
| Second try after a wrong answer | Lyster and Saito 2010; Li 2010, Language Learning 60(2) | A prompt to self-correct beats being given the answer. Correction has a medium, lasting effect. Unverified this session. | Medium |
| New items mixed later | Nakata and Suzuki 2019, MLJ 103(3), DOI 10.1111/modl.12581 | Mixed grammar practice beats blocked practice for long-term retention. | Medium |
| Sentence variety | [Chandy, Serrano and Pellicer-Sánchez 2025](https://discovery.ucl.ac.uk/id/eprint/10203161/) | Varied contexts help in some designs and hurt in others. | Weak |
| Kanji components | [Flaherty and Noguchi 1998](https://jalt-publications.org/sites/default/files/pdf-article/jj-20.2-art4.pdf) | Component stories beat whole-kanji memorizing. Small studies. | Medium |
| New items a day (`kNewPerDay`) | Workload arithmetic by the research agent | The full tick counts in three formats, at the finished-day count of new items, fill a 20 minute session. Timings are estimates. | Arithmetic |
| Can-do goals | [JF Standard pamphlet](https://www.jfstandard.jpf.go.jp/pdf/jfs2024_pamphlet_en.pdf), [ACTFL Novice can-dos](https://www.actfl.org/uploads/files/general/Resources-Publications/Can-Do-Novice.pdf) | Goals as "I can…" tasks, by level. | Strong |
| Short goals under a big goal | [Bandura and Schunk 1981](https://uploads-ssl.webflow.com/59faaf5b01b9500001e95457/5bc552d85141987915dab842_Bandura%20&%20Schunk,%201981.pdf) | Near goals built more skill and interest than a distant goal alone. One study, children. | Medium |
| Specific goals | [Locke and Latham 2002](<https://goal-lab.psych.umn.edu/orgpsych/2020/readings/5.%20Motivation/Locke%20&%20Latham%20(2002).pdf>) | Specific, hard goals with feedback beat "do your best". | Strong |
| If-then plan | [Gollwitzer and Sheeran 2006](https://www.socmot.uni-konstanz.de/publications/implementation-intentions-and-goal-achievement-meta-analysis-effects-and-processes) | If-then plans add d = 0.65 to goal attainment. | Strong |
| A few recommended goals (`kMaxRecommendations`) | [Patall, Cooper and Robinson 2008](https://selfdeterminationtheory.org/wp-content/uploads/2019/10/2008_PatallCooperRobinson_PsychBulletin.pdf) | Choice raises motivation, most with up to about 4 options. No trial compares templates with self-made goals. | Medium |
| Success questions about real events | [Butler 2023](https://www.cambridge.org/core/journals/language-teaching/article/selfassessment-in-second-language-learning/00D73BD54F6227D484297EEAB8F51BC0) | Specific descriptors tied to the learner's experience make self-assessment more accurate. Beginners rate themselves too high. | Medium |
| Self-assessment limits | Li and Zhang 2021, Language Testing | Self-ratings correlate r = .47 with test scores across 67 studies. | Strong |
| One-tap answers | [Eisele et al. 2022](https://research.tilburguniversity.edu/en/publications/the-effects-of-sampling-frequency-and-questionnaire-length-on-per-) | Longer surveys raise burden and lower data quality. | Medium |
| English as a trend, not a gate | [de Bruin 2026](https://eprints.whiterose.ac.uk/id/eprint/237484), [Jylkkä et al. 2020](https://research.abo.fi/en/publications/assessing-bilingual-language-switching-behavior-with-ecological-m-) | Self-reported language switching matches recorded speech poorly. | Medium |
| Quiet, specific celebration | [Deci, Koestner and Ryan 1999](https://pubmed.ncbi.nlm.nih.gov/10589297/) | Expected rewards for completing a task lower intrinsic motivation. Informational feedback does not. | Strong |
| No streaks | Silverman and Barasch 2023, JCR 49(6), DOI 10.1093/jcr/ucac029 | A broken streak lowers engagement. | Strong |
| No streaks | [Hadi Mogavi et al. 2022](https://arxiv.org/abs/2203.16175) | Duolingo users chase badges and points at the cost of learning. | Medium |
| Habit timing | [Lally et al. 2010](https://www.ucl.ac.uk/news/2009/aug/how-long-does-it-take-form-habit) | Habits take a median of 66 days (18 to 254). One missed day does not derail them. | Strong |
| Celebration step | [Fogg, Tiny Habits](https://ideas.ted.com/?p=114805) | Celebration wires a habit. Based on coaching data, with no controlled trial. | Weak |
| C1 Owned | [Sheldon and Elliot 1999](https://pubmed.ncbi.nlm.nih.gov/10101878/), [Sezer et al. 2024](https://eprints.soton.ac.uk/493985) | Goals the learner owns get more effort and more well-being. | Strong |
| C2 Approach-framed | [Elliot and Sheldon 1997](https://worlddatabaseofhappiness.eur.nl/publications/avoidance-personal-goals-and-subjective-well-being-4370) | Gain goals beat avoid goals for well-being. Results vary across people and cultures. | Medium |
| C3 beginner exception, tools list first | [Seijts and Latham 2005](https://wku.edu/cebs/doctorate/documents/readings/seijts_latham_2005_learning_vs_performance_goals.pdf) | Learning goals beat outcome goals for new, complex skills. One team-level study disagrees. | Medium |
| C3, no rigid targets | [Ordóñez et al. 2009](https://www.hks.harvard.edu/publications/goals-gone-wild-systematic-side-effects-overprescribing-goal-setting) | Rigid numbers narrow focus and invite gaming. | Weak |
| C4 Realistic stretch | [Epton et al. 2017](https://pubmed.ncbi.nlm.nih.gov/29189034/) | Goal difficulty was the strongest moderator of behavior change. | Medium |
| No SMART label, open goals for beginners | [Swann et al. 2023](https://pubmed.ncbi.nlm.nih.gov/35094640/) | SMART has weak evidence. Open goals work as well as specific goals for beginners, mostly in exercise studies. | Medium |
| C7 Check-in | [Harkin et al. 2016](https://eprints.whiterose.ac.uk/87431/) | Monitoring progress helps goals, more when written down or shared. | Strong |
| Guided path (WOOP) | [Wang et al. 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8149892) | Contrasting a wish with real obstacles, then planning, helps. Publication bias likely inflates it. | Medium |
| Pausing or dropping a goal | [Wrosch et al. 2003](https://pubmed.ncbi.nlm.nih.gov/15018681/) | Letting go of unreachable goals predicts well-being. A 2025 meta-analysis of 235 studies agrees. | Strong |
