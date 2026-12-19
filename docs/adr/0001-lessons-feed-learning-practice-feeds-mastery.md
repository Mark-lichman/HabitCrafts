# 0001. Lessons feed Learning, practice feeds Mastery

- Status: accepted
- Date: 2026-12-16
- Decided by: Mark (user rulings, 2026-12-16)
- Plan: `docs/plans/2026-12-16-lessons-and-learning-tree.md`, decisions D2, D3, D4 and D10

## Context

The app runs one Learning and Mastery rule. An item earns ticks in each format on separate days
(`kFormatCreditsNeeded` in `attempt.dart`). It then needs surprise checks inside fixed windows
(`kCheckWindows` in `mastery_rule.dart`, placed by `check_scheduler.dart`). Daily practice is the
one session that asks for these answers today.

The premise of HabitCrafts is study material cut into short lessons on a phone. A lesson is a cut
of one sheet, aimed at the lesson time target. A learner may run a lesson more than once, and on
more than one device.

The record is an append-only event log with pure replay. A rule change is a change to the replay
fold, so it is hard to reverse once events carry it.

Two questions follow. Does a lesson answer count toward the rule? If so, toward which part?

## Decision

- A first-run lesson answer earns Learning ticks by the same rule as daily practice.
- A repeat of a lesson earns nothing. It changes no tick and no check.
- A lesson answer never counts as a surprise check.
- Daily practice is the Mastery path. Its new items come only from unfinished lessons added in the
  recent window (`kRecentLessonDays` in `daily_choosing.dart`). Foundation items (conjugation
  ideas, verb pairs and table rows) sit on no lesson, so they pass this filter, and a grammar
  point still opens after its conjugation ideas (operator ruling 2026-12-17).
- The fold tells the cases apart by source: `Source.lesson` for a first run, `Source.lessonRepeat`
  for a repeat. A `lesson_done` side event marks a first run as finished, so every device agrees.

## Consequences

- A surprise check stays a surprise. A lesson the learner chose cannot stand in for a check the
  learner did not expect, so Mastered keeps its meaning.
- A lesson grows the tree at once: its answers fill leaves and the lesson pill.
- A learner can repeat a lesson freely for comfort. A repeat cannot inflate ticks.
- Older builds keep the new sources and the side event as unknown and opaque. They do not count
  lesson answers until they update.
- The record gains two sources and one side event. Each store, sync path and export must keep them.
- Reversing this later means a fold change and a new rule version, because events already carry
  the lesson sources.
- A learner who only does lessons never reaches Mastered. Daily practice is required for that, by
  design.
