---
name: the-goal-tree-back-arrow-follows-whether-the-goal-is-main-so-a-pushed-main-tree-has-none-and-a-named-main-shows-one-while-loading
description: The goal tree back arrow tracked the main goal, and the operator ruled it must follow Navigator.canPop
metadata:
  type: project
  keywords: [back arrow, showBack, _isMain, goal tree, All goals, pushed route, tab page, loading state, Navigator.canPop, goToQuietRoomTab]
  provenance: code-verified
  slug: the-goal-tree-back-arrow-follows-whether-the-goal-is-main-so-a-pushed-main-tree-has-none-and-a-named-main-shows-one-while-loading
  phase: 2
  tags: [navigation, quiet-room, open-decision, goals]
  created: 2026-12-10
---

Phase 2 Task 5 removed the back arrow from tab pages. In `lib/quiet_room/goals/goal_tree_widget.dart` the rule is `final back = !_isMain`, and the nav bar marks Goals current when `_isMain` is true. All goals passes `showBack: false` in `lib/quiet_room/goals/all_goals_widget.dart`.
So the rule follows the nav bar's current tab. It does not follow whether the page is the router's tab page or a pushed copy.

Two edges, both left open:
- All goals pushes the tree for the main goal from its `goal-main` row. That pushed tree shows no arrow, while a second goal's tree does. No learner is stranded, because the nav bar's `goToQuietRoomTab` pops pageless routes first. See [[a-nav-tab-for-the-location-under-a-pushed-screen-is-a-dead-tap-until-the-pageless-routes-are-popped]].
- `_isMain` starts as `_noGoalNamed(widget.goalId)` in `initState`, which is false for any named goal. A tree opened for the main goal by id (after I did it, or from skill detail) draws the loading state with an arrow. `_load` then sets `_isMain` and the arrow drops, so the content shifts up by one app bar height for a moment.

The audit raised the first edge as an `ask` with two options: keep `back = !_isMain`, or show the arrow when `Navigator.canPop(context)` is true.
Ruled by the operator (Mark, 2026-12-10): show the arrow when the page can go back (`Navigator.canPop`), and none on the router's tab page. It is fixed in Phase 3 as a seeded task. The second edge goes away with it, because the rule no longer reads `_isMain`.
The tests check the loaded state for a named goal and the loading state only on All goals. The tree has no loading-state test.

Related: [[the-goals-tab-is-the-current-tab-and-takes-no-tap-on-a-tree-opened-for-a-goal-that-is-not-the-main-goal]], [[hand-built-back-controls-call-maybepop-and-do-nothing-when-the-screen-is-the-only-route]].

Verify still present before acting: Grep `_isMain` and `showBack` in `lib/quiet_room/goals/` @ phase 2, read at the landed tip cbca8c0 (rung 2).

> archived 2026-12-14: resolved — moved to archive
