---
name: a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped
description: A nav tab that goes to the router location already held does nothing while a pushed screen sits on top
metadata:
  type: project
  keywords: [goNamed, Navigator.push, pageless route, dead tab, QuietRoomNavBar, goToQuietRoomTab, popUntil, go_router setNewRoutePath, nav bar tap does nothing, MaterialPageRoute over page]
  provenance: code-verified
  slug: a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped
  phase: 1
  tags: [navigation, go_router, nav-bar, design-update]
  created: 2026-12-08
---

Phase 1 of the design-update plan gave the goal screens the shared Quiet Room nav bar. Some of those screens open by `Navigator.push`, not by route.
`AllGoalsWidget._open` pushes `GoalTreeWidget` over `/quietRoomGoals`. `GoalTreeWidget._openAllGoals` pushes `AllGoalsWidget` over `/quietRoomGoalTree`.
On a pushed screen, the tab for the page underneath calls `goNamed` for the location the router already holds. go_router 12.1.3 `GoRouterDelegate.setNewRoutePath` returns at once when `currentConfiguration == configuration`. Nothing rebuilds, and the pushed screen stays on top. The tap is dead.

Evidence: two audit seats read go_router 12.1.3 `lib/src/delegate.dart` (line 167) and agreed. A third read of the same file confirmed the early return. No audit ran the app.
Fix, landed in one fix round: `goToQuietRoomTab` in `lib/quiet_room/quiet_room_nav_bar.dart` reads `GoRouter.of(context)` first, then runs `Navigator.of(context).popUntil((route) => route.settings is Page)`, then `goNamed`. A go_router page carries a `Page` as its settings. A `MaterialPageRoute` from `Navigator.push` carries plain `RouteSettings`, so the predicate stops at the router's top page.
Tests: `test/quiet_room_nav_test.dart`, group "a tab tapped on a screen opened by Navigator.push". They assert the widget shown, the router location and `canPop`.

Rule: a shared bar on a screen that can be pushed must pop the pageless routes before it calls `goNamed`. A test that only switches tab route to route cannot see this. Add one that pushes a screen first.
The task worker's own "back stack never grows" test passed in round 1 and missed the defect for the same reason.
Related: [[hand-built-back-controls-call-maybepop-and-do-nothing-when-the-screen-is-the-only-route]] (the other half of the push-versus-route split).

Grounding: Read and Grep on the `_refinery` worktree of this run, HEAD equal to the landed tip `77b94af` (rung 2). Verify still present before acting: Grep `popUntil` in `lib/quiet_room/quiet_room_nav_bar.dart`.
