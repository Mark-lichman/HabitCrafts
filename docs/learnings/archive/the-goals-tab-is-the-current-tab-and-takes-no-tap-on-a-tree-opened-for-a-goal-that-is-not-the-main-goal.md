---
name: the-goals-tab-is-the-current-tab-and-takes-no-tap-on-a-tree-opened-for-a-goal-that-is-not-the-main-goal
description: The nav bar disables the current tab, so Goals takes no tap on the main goal's tree when a north star exists and no link leads up
metadata:
  promoted: dev/2026-12-07-design-update@phase-2
  type: project
  keywords: [Goals tab inert, current tab onTap null, QuietRoomNavFrame, GoalTreeWidget goalId, non-main goal tree, All goals push, current-tab rule, operator ruling pending, nav bar active tab, north star, _isMain, supportedGoalOf]
  provenance: code-verified
  slug: the-goals-tab-is-the-current-tab-and-takes-no-tap-on-a-tree-opened-for-a-goal-that-is-not-the-main-goal
  phase: 4
  tags: [navigation, nav-bar, goals, open-ask, design-update, onboarding]
  created: 2026-12-08
---

`QuietRoomNavBar._item` sets `onTap` to null for the current tab (`onTap: active ? null : ...` in `lib/quiet_room/quiet_room_nav_bar.dart`).

Phase 2 state (design-update, tip `77b94af`): `GoalTreeWidget.build` always named Goals current, so Goals was inert on a second goal's tree. The back arrow and the Progress tab still left the screen. Audits scored it Minor. It was parked as an ask.

Phase 4 state (onboarding, tip `503b475`): the non-main case is fixed. `GoalTreeWidget` now passes `current: _isMain ? QuietRoomTab.goals : null`, and `_isMain` is true only when no goal is named or the main goal is named.
Task 10 made the Goals tab open `NorthStarTreeWidget` when any goal supports another, and the main goal's tree falls back as the tab page otherwise.
A new gap remains, parked as an ask in the polish audit. On the main goal's tree, `_isMain` is true with no check for a north star. A learner reaches that tree by `goNamed` with a goal id (from the skill detail screen), so no back arrow shows.
The "Up to your north star" link shows only when `_supportsAnother` is true. A main goal at the top of a chain has neither, so a tap on Goals does nothing.
Fork one marks the tab current only when no goal supports another, so a tap opens the north star tree. Fork two keeps the tab current and relies on the back arrow or the link up.

The inert-current-tab rule came from the old Today `_navItem` (`active || route == null ? null`), which Task 1 moved into the shared bar. The plan states no such rule. The fix-round note called it "the plan's", and two audit seats grepped the plan and found no support.
Rule: when a task moves a behavior into a shared widget, check whether the behavior was ever a plan rule or only an accident of the first screen. When a later task adds a new page for the same tab, re-check which screens still claim the tab as current.
Related: [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]], [[the-goal-tree-back-arrow-follows-whether-the-goal-is-main-so-a-pushed-main-tree-has-none-and-a-named-main-shows-one-while-loading]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `4b6f24b`, the second parent of the landed merge `503b475` (rung 2). Verify still present before acting: Grep `_isMain ? QuietRoomTab.goals` and `_supportsAnother` in `lib/quiet_room/goals/goal_tree_widget.dart`, and `onTap: active ? null` in `lib/quiet_room/quiet_room_nav_bar.dart`.

> archived 2026-12-14: resolved — moved to archive
