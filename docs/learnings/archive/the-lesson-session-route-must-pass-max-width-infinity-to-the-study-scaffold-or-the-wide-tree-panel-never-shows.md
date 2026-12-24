---
name: the-lesson-session-route-must-pass-max-width-infinity-to-the-study-scaffold-or-the-wide-tree-panel-never-shows
description: "QrStudyScaffold caps its body at 600 px, so a host of the session layout must pass maxWidth infinity, and no test guards the two practice hosts."
metadata:
  type: project
  keywords: [QrStudyScaffold, maxWidth, readMax, 600 px cap, session_layout, LessonSessionScreen, Task 11, Task 13, wide layout unreachable, host edit untested, route]
  provenance: code-verified
  slug: the-lesson-session-route-must-pass-max-width-infinity-to-the-study-scaffold-or-the-wide-tree-panel-never-shows
  phase: 2
  tags: [hand-off, plan-mismatch, lessons-and-learning-tree]
  created: 2026-12-17
---

`QrStudyScaffold` in `lib/components/pages/quiet_room_grammar/jp_study_kit.dart` holds its body to `QuietRoomMetrics.readMax` (600 px) by default. Task 9 added a `maxWidth` parameter. A session host must pass `double.infinity`, or the layout never reaches the 1000 px wide arm.

Passed at the tip: `review_page.dart` and `tonight_card.dart` (`openExtraPractice`).

Open hand-off: `LessonSessionScreen` had no route when phase 2 landed. The Task 11 slice says only "add the lesson session route" and does not name this rule. If the route keeps the default scaffold, End state 6 stays green because its tests host the screen in a bare `Scaffold`. The loss shows only on a real wide screen.

Test gap: no test goes through a host. Removing `maxWidth: double.infinity` from either practice host leaves all `test/session_layout_test.dart` cases green. Three audit seats asked for a host-level case at 1280 px.

Rule: when a plan task adds an opt-in layout parameter, name the task that passes it at each host. The End state test must open the real route, not the widget alone. Same shape as [[a-new-optional-parameter-that-turns-a-rule-on-needs-a-task-that-passes-it-at-every-app-caller]].

Verify still present before acting: Grep `maxWidth: double.infinity` in `lib/components/pages/quiet_room_mastery/review_page.dart` and `tonight_card.dart` (found at phase 2, landed tip 5933caa). The contract is stated in the header of `lib/quiet_room/tree/session_layout.dart`.

> archived 2026-12-23: resolved — moved to archive
