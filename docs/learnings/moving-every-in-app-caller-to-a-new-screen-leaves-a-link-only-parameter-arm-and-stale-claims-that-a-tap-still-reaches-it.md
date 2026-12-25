---
name: moving-every-in-app-caller-to-a-new-screen-leaves-a-link-only-parameter-arm-and-stale-claims-that-a-tap-still-reaches-it
description: "After Task 5 moved every lesson pill to the sheet page, the fromTree arm has no in-app caller and three prose claims lagged."
metadata:
  type: project
  keywords: [fromTree, kLessonFromTree, from=tree, dead parameter arm, lesson pill, openLessonSession, comment lag, design doc claim, deferred removal, link or reload only]
  provenance: code-verified
  slug: moving-every-in-app-caller-to-a-new-screen-leaves-a-link-only-parameter-arm-and-stale-claims-that-a-tap-still-reaches-it
  phase: 5
  tags: [pattern, navigation, docs, navigation-and-journeys]
  created: 2026-12-23
---

Task 5 moved every lesson pill, Lessons row and All parts tap to the sheet lesson page. The old pill opened the lesson session with `fromTree: true`. No `lib` caller passes `fromTree: true` now.

The `from=tree` arm stays live for a link or a web reload. `lessonFromTree` in `lib/flutter_flow/nav/nav.dart` and the `fromTree` pop logic in `lib/quiet_room/lessons/lesson_session_page.dart` still run for it. `test/your_tree_test.dart` covers the arm. The worker left it, because removing it edits nav.dart and its register row, which Task 5 did not list. The plan-faithfulness seat called that a faithful deferral.

Three prose claims lagged behind the move. Audit finding resolved in a fix round before land, recorded as pattern, not live instance. The claims were the `kLessonFromTree` doc ("a lesson pill opened the session"), the nav.dart register row (it priced the `from` read as an in-app regression), and a design doc line ("A lesson pill opens that lesson's session"). The design doc sat outside the task diff and no test guarded it.

Rule: when a task moves the last in-app caller off a screen, Grep the parameter and the old caller's name in `lib`, `docs`, and test titles. Reword each claim to "only a link or a web reload reaches this". Say in the plan whether the arm is removed or kept.

Related: [[a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes]] and [[a-deprecated-shim-keeps-old-consumers-compiling-while-they-read-the-old-meaning]].

Grounding: Grep on the `_refinery` worktree of this run at integration tip b49b8c7, second parent of landed tip fa0071b (rung 2). Verify still present before acting: Grep `fromTree: true` in `lib` returns no match, and Grep `no in-app tap` finds the file header of `lib/quiet_room/lessons/lesson_session_page.dart`.
