---
name: a-prereq-gate-that-reads-an-excluded-item-as-taken-lets-a-grammar-point-skip-its-conjugation-idea
description: "Hypothesis: the recent-lesson filter may exclude lesson-free foundation items, so a grammar point enters New without its prerequisite idea."
metadata:
  type: project
  keywords: [newIntakeOrder, mayBeNew, prereqs, taken set, foundation items, conjugation idea, exclusion set, rule 10, practiceable, untouched Practice, plan_builder.dart]
  provenance: agent-unverified
  slug: a-prereq-gate-that-reads-an-excluded-item-as-taken-lets-a-grammar-point-skip-its-conjugation-idea
  phase: 1
  tags: [hypothesis, open-ruling, daily-practice, lessons-and-learning-tree]
  created: 2026-12-17
---

Hypothesis from one audit seat, rated Minor and sent to the operator as an open ruling. The effect is latent because no app caller passes `lessons` yet ([[a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller]]).

Task 7 added `mayBeNew` in `lib/components/pages/quiet_room_mastery/plan_builder.dart`. It lets only items of recent unfinished lessons become New. Foundation items (conjugation ideas, verb pairs, table rows) sit on no lesson, so the exclusion set holds every untouched one.

`newIntakeOrder` checks a grammar point's prerequisites with `g.prereqs.every(taken.contains)`. If an excluded prerequisite counts as taken, the grammar point enters New without its idea ever opening. `practiceable()` drops the same items from untouched Practice, so no daily path would introduce them.

Gotcha pattern: an exclusion set that also feeds a prerequisite check changes the meaning of "taken". Keep "excluded from New" and "already learned" as two sets.

Open ruling at land: either exempt foundation items from the filter and name the exception in rule 10 of `docs/learning-and-mastery-pathways.md`, or keep it strict and say foundation items are never New.

Related open rulings from the same phase, undecided at land:
- A first-run lesson answer on an already-scheduled item (Waiting or Mastered) still reschedules it as a full review, though it never counts as a check.
- `learningTreeOf` without `formatsOf` takes leaf formats from the lesson's own tries, so a word shows no write leaf.

Grounding: landed tip not readable (cwd on branch exp/extraction-lab, refinery worktree reaped). Facts come from audit findings pinned at 9f90a2a, 6adb71b and 7610d93. Not re-read at the tip. Verify before acting: Grep `mayBeNew` and `prereqs.every` in `plan_builder.dart`.
