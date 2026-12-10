---
name: a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch
description: "A widget test under plain MaterialApp makes GoRouter.maybeOf return null, so the router arm of a back control never runs."
metadata:
  type: project
  keywords: [GoRouter.maybeOf, MaterialApp.router, _backToQuest, pushReplacement fallback, popUntil Page, pageless route, back to the quest, router arm untested, ia-back-to-quest, go_router test harness]
  provenance: code-verified
  slug: a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch
  phase: 2
  tags: [tests, go_router, navigation, design-update]
  created: 2026-12-09
---

`_backToQuest` in `lib/quiet_room/goals/self_assessment_widget.dart` reads `GoRouter.maybeOf(context)`. With a router it runs `popUntil((route) => route.settings is Page)` and then `go('/quietRoomGoalTree?goal=<id>')`. With none it falls back to `pushReplacement`.

Task 9's first "Back to the quest" test pumped a plain `MaterialApp`, so `maybeOf` returned null and only the fallback ran. The app path is the router arm, and nothing tested it. The audit rated it a Nit and the task added a test in a fix round.

At the phase 2 tip `934fa09`, `test/i_did_it_pages_test.dart` pumps `MaterialApp.router` with a stub tree route. It pushes `SelfAssessmentWidget` as a pageless route over a router page, taps `ia-back-to-quest`, then asserts the stub text `tree:coffee`, the router location with `goal=coffee`, and that no `SelfAssessmentWidget` is left.

Rule: if code branches on `GoRouter.maybeOf`, write one test per arm. The harness decides the arm. Push the screen the way the app does, because pageless routes behave differently from router pages.
Related: [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]], [[hand-built-back-controls-call-maybepop-and-do-nothing-when-the-screen-is-the-only-route]].

Grounding: Grep on the `_refinery` worktree of the design-update run, branch ref equal to the landed tip (rung 2). Verify still present before acting: Grep `MaterialApp.router` in `test/i_did_it_pages_test.dart` and `GoRouter.maybeOf` in `lib/quiet_room/goals/self_assessment_widget.dart`.
