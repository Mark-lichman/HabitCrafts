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

Rule: before a task puts a route name in a tab or link table, grep `nav.dart` for it. If another task registers it, share one constant and say so in the slice. A name typed in two places drifts.

Why: Task 1 of the design-update plan listed the Library tab as `/quietRoomLibrary`. `lib/flutter_flow/nav/nav.dart` has no such route. It builds `QuietRoomLibraryWidget` under `LibraryPageWidget.routeName`, which is `libraryPage`, so `goNamed('quietRoomLibrary')` would find no route. The worker used `libraryPage` in `QuietRoomTab` and said so in the file header. Audits ruled it a Nit.
In the same task, the You tab named `kQuietRoomYouRoute` (`quietRoomYou`) before Task 2 registered it. Both tasks used the one shared constant, so they agreed on the name. Both routes resolve on main.

Verify still present before acting: Grep `LibraryPageWidget` in `lib/flutter_flow/nav/nav.dart`. Grep `kQuietRoomYouRoute` in `lib/quiet_room/quiet_room_nav_bar.dart`, where it is defined and where `QuietRoomTab` uses `libraryPage`. `YouWidget.routeName` in `lib/quiet_room/you_widget.dart` reads the same constant.
