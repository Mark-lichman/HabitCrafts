---
name: the-goals-tab-is-the-current-tab-and-takes-no-tap-on-a-tree-opened-for-a-goal-that-is-not-the-main-goal
description: The nav bar disables the current tab, and every goal tree names Goals current, so Goals is inert on a second goal's tree
metadata:
  type: project
  keywords: [Goals tab inert, current tab onTap null, QuietRoomNavFrame, GoalTreeWidget goalId, non-main goal tree, All goals push, current-tab rule, operator ruling pending, nav bar active tab]
  provenance: code-verified
  slug: the-goals-tab-is-the-current-tab-and-takes-no-tap-on-a-tree-opened-for-a-goal-that-is-not-the-main-goal
  phase: 1
  tags: [navigation, nav-bar, goals, open-ask, design-update]
  created: 2026-12-08
---

`GoalTreeWidget.build` always wraps its screen in `QuietRoomNavFrame(current: QuietRoomTab.goals)`. `QuietRoomNavBar._item` sets `onTap` to null for the current tab.
`GoalTreeWidget` takes a `goalId`: "null or empty shows the main goal". When All goals pushes a tree for a paused or second goal, Goals shows as current and a tap does nothing. End state 1 says Goals opens the main goal's tree, and on that screen it does not.
The back arrow and the Progress tab still leave the screen, so no learner is stuck. Audits scored it Minor.

The inert-current-tab rule came from the old Today `_navItem` (`active || route == null ? null`), which Task 1 moved into the shared bar. The plan states no such rule. The fix-round note called it "the plan's", and two audit seats grepped the plan and found no support.
Status at the landed tip `77b94af`: unruled, parked as an ask. Fork one keeps the rule and relies on back or Progress. Fork two marks Goals current only when `goalId` is null or empty, or lets a tap on the current tab pop pushed screens and open its own route.
An earlier round-1 suggestion was a `currentIsHome` flag on the bar and frame. It was not adopted.
Rule: when a task moves a behavior into a shared widget, check whether the behavior was ever a plan rule or only an accident of the first screen.
Related: [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]].

Grounding: Read and Grep on the `_refinery` worktree, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `onTap: active ? null` in `lib/quiet_room/quiet_room_nav_bar.dart` and `current: QuietRoomTab.goals` in `lib/quiet_room/goals/goal_tree_widget.dart`.
