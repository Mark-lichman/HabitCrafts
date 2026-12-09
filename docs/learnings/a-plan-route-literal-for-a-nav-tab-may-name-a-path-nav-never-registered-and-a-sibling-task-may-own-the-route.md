---
name: a-plan-route-literal-for-a-nav-tab-may-name-a-path-nav-never-registered-and-a-sibling-task-may-own-the-route
description: The plan named /quietRoomLibrary for the Library tab, but nav registers that screen as libraryPage
metadata:
  type: project
  keywords: [quietRoomLibrary, libraryPage, LibraryPageWidget, QuietRoomTab, route name, nav.dart, quietRoomYou, Task 2 registers, plan route literal, goNamed unknown route]
  provenance: code-verified
  slug: a-plan-route-literal-for-a-nav-tab-may-name-a-path-nav-never-registered-and-a-sibling-task-may-own-the-route
  phase: 1
  tags: [navigation, plan-mismatch, nav-bar, design-update]
  created: 2026-12-08
---

Task 1 of the design-update plan lists the Library tab as `/quietRoomLibrary`. `lib/flutter_flow/nav/nav.dart` has no such route. It builds `QuietRoomLibraryWidget` under `LibraryPageWidget.routeName`, which is `libraryPage`. A `goNamed('quietRoomLibrary')` would find no route.
The worker used `libraryPage` in `QuietRoomTab` (`lib/quiet_room/quiet_room_nav_bar.dart`), said so in the file header, and pinned it in the test "each tab goes to the route the plan names" against `LibraryPageWidget.routeName`. Audits ruled it a Nit: the intent holds and the plan literal could not be followed.
A second case in the same task: the You tab names `kQuietRoomYouRoute` (`quietRoomYou`) before Task 2 registered it. Task 2 owns `nav.dart` and `lib/quiet_room/you_widget.dart`. The bar's comment says "Task 2 registers the route". The constant is shared, so the two tasks agree on the name. At the landed tip `77b94af` both routes resolve.
Rule: before a task puts a route name in a tab or link table, grep `nav.dart` for it. If another task registers it, share one constant and say so in the slice. A name typed in two places drifts.

Grounding: Grep on the `_refinery` worktree, HEAD equal to the landed tip (rung 2). Verify still present before acting: Grep `LibraryPageWidget` in `lib/flutter_flow/nav/nav.dart` and `kQuietRoomYouRoute` in `lib/quiet_room/you_widget.dart`.
