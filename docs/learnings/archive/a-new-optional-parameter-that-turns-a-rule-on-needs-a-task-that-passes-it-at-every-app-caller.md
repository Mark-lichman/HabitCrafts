---
name: a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller
description: "Resolved in phase 2, every app caller of buildPlan now passes lessons, though three callers have no test that fails if it is dropped."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-1
  type: project
  keywords: [buildPlan, lessons parameter, recent-lesson filter, rule 10, relaunch.dart, tonight_card.dart, wiring gap, optional parameter, End state 4, unit-only pass, Task 13, Task 14]
  provenance: code-verified
  slug: a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller
  phase: 1
  tags: [plan-mismatch, wiring, cascading-impact, lessons-and-learning-tree]
  created: 2026-12-17
---

Phase 1 Task 7 added an optional `lessons` parameter to `buildPlan` in `lib/components/pages/quiet_room_mastery/plan_builder.dart`. The 14-day recent-lesson filter for New items runs only when `lessons` is non-null.

The two app callers, `onLaunch` in `lib/components/pages/quiet_room_mastery/relaunch.dart` and the extra-practice call in `lib/components/pages/quiet_room_mastery/tonight_card.dart`, passed nothing at the audit pins.

End state 4 passes on its unit test (`test/daily_choosing_test.dart`) while production daily practice stays unfiltered.

Three audit seats raised it. The plan slices for Task 13 (tonight_card.dart, home cards) and Task 14 (relaunch.dart, rename only) do not say to pass the lesson cut. The Lead had to rule on the owner.

Side effects to expect once wired: a brand-new learner has no studied mark and no lesson answer, so New is empty on day one and the home lesson card is the entry path. If only one caller is wired, the Tonight preview and the stored day plan disagree on New.

Rule: when a task adds an optional parameter whose absence keeps the old behavior, the plan must name the task that passes it at each app caller. The End state check should drive a caller, not only the function.

Resolved in phase 2 (Task 20, landed tip 5933caa). `onLaunch` in `relaunch.dart` passes `settings.lessons`. The callers in `tonight_card.dart`, `review_page.dart` and `welcome_back_widget.dart` pass lessons, and so does the Japanese home widget. Verify still present before acting: Grep `lessons:` and `launchLessons` in those files.

Cost of the wiring: a new learner with no lesson answer now gets no New, so the first-course fallback no longer holds in the app. The seed-confirm copy, `docs/japanese-lessons.md` and `test/seed_confirm_test.dart` still promise the fallback. The operator was asked whether to reword them now or after the home lesson card (Task 13).

Test gap, rated Minor: only the Tonight launch has a case that fails when `lessons` is dropped. The Japanese home, `QuietRoomReviewPage` and the Welcome back fallback have none, and `launch_lessons_test.dart` injects lessons into `onLaunch` directly, so it never reaches the widgets. Confirm whether the three cases landed before relying on them.

Related: [[seven-widgets-default-the-goal-source-to-empty-and-no-planned-task-passes-the-store-to-them]].

Grounding: landed tip 350fb33 was not readable. Rung 1 failed (cwd HEAD was the branch exp/extraction-lab, and a grep of lib there found none of the phase 1 symbols). Rung 2 found a refinery entry whose HEAD equals the tip, but its worktree directory was already reaped. Facts come from the pinned gate-audit verdicts. Verify before acting: Grep `lessons:` in the two caller files.

> archived 2026-12-23: resolved — moved to archive
