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

`YourTree._open` awaits `openLessonSession` and then rereads the record. Under the router that await is `context.pushNamed`.

Task 11 first sent the lesson page's See your tree button through `context.goNamed(YourTreeWidget.routeName)`. A go replaces the match list and never completes the pushed route's future. The Your tree page below kept its page key and its State. The learner saw the pill fills from before the lesson. Three audit seats rated it Major.

Mechanism, read from go_router 12.1.3 source by the auditors and not run: only a pop reaches `_completeRouteMatch` in the delegate, which completes the push future. The audit did not run the app. The fix and its router tests did land.

Fix at the tip: `openLessonSession` takes `fromTree` and adds a `from=tree` query parameter. `_seeTree` calls `router.pop()` when `fromTree` is set and `router.canPop()` holds. A session with no tree beneath, as after a web reload, still goes to a fresh Your tree. The doc on `openLessonSession` now says only a `fromTree` caller may await it and reread. Task 13's home card passes no marker, so it must not reload on that await.

Update, navigation-and-journeys phase 3 (landed tip ab34fc7): the non-`fromTree` arm changed. Under the router, `_seeTree` now pops whenever `router.canPop()` holds. If `fromTree` is not set, it then pushes Your tree over the screen beneath with `pushNamed`. `goNamed` runs only when nothing sits beneath. So a session from Today's lesson card also completes its opener's await, and Back from the new tree returns to that screen. This supersedes the earlier "Otherwise it calls goNamed" wording. The `adopted-files.md` nav.dart row also named the old arm. See [[a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes]].

Why the tests passed: the first See your tree test pumped a plain `MaterialApp`, so `GoRouter.maybeOf` was null and only the `pushReplacement` arm ran. `test/your_tree_test.dart` now has a `MaterialApp.router` group for See your tree after a lesson.

Rule: if a screen reloads after `await push`, every exit from the pushed screen must pop. A go skips the await. Test the router arm. See [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]] and [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]].

Grounding: Read and Grep on the `_refinery` worktree whose HEAD equalled the landed tip ab34fc7 (rung 2), after the earlier tip 2d789d3. Verify still present before acting: Read `_seeTree` in `lib/quiet_room/lessons/lesson_session_page.dart` and Grep `MaterialApp.router` in `test/your_tree_test.dart`.
