---
name: a-go-after-a-push-never-completes-the-pushed-screens-future-so-an-await-that-reloads-needs-a-pop-back
description: "Under go_router a go from a pushed screen never completes the opener's pushNamed future, so the opener never reloads."
metadata:
  promoted: dev/2026-12-16-lessons-and-learning-tree@phase-3
  type: project
  keywords: [go_router, pushNamed future, goNamed, stale screen, See your tree, fromTree, openLessonSession, await push reload, _completeRouteMatch, ImperativeRouteMatch, pageKey, lesson session, canPop, pop then pushNamed, second Your tree]
  provenance: code-verified
  slug: a-go-after-a-push-never-completes-the-pushed-screens-future-so-an-await-that-reloads-needs-a-pop-back
  phase: 3
  tags: [gotcha, go_router, navigation, stale-state, lessons-and-learning-tree]
  created: 2026-12-17
---

`YourTree._open` awaits `openLessonSession` and then rereads the record. Under the router that await is `context.pushNamed`. A `goNamed` from the pushed screen replaces the match list and never completes that future. The opener keeps its page key and State, so it shows stale data. Only a pop completes a push future (read from go_router 12.1.3 source, not run).

Rule: if a screen reloads after `await push`, every exit from the pushed screen must pop. A go skips the await. Test the router arm with `MaterialApp.router`. A plain `MaterialApp` makes `GoRouter.maybeOf` null, so only the fallback arm runs.

Landed: `_seeTree` in `lib/quiet_room/lessons/lesson_session_page.dart` pops whenever `router.canPop()` holds. If `fromTree` is not set, it then pushes Your tree with `pushNamed`, so Back returns to the screen beneath. `goNamed` runs only when nothing sits beneath, as after a web reload. `openLessonSession` takes `fromTree` and adds the `from=tree` query parameter. `test/your_tree_test.dart` has a `MaterialApp.router` group for See your tree after a lesson.

When this arm changes, re-read the nav.dart row in `adopted-files.md` too. See [[a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes]].

Related: [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]] and [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]].

Verify before acting: Read `_seeTree` in `lib/quiet_room/lessons/lesson_session_page.dart` and Grep `MaterialApp.router` in `test/your_tree_test.dart`.
