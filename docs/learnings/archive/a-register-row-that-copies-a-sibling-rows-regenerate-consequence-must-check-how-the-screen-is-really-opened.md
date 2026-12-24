---
name: a-register-row-that-copies-a-sibling-rows-regenerate-consequence-must-check-how-the-screen-is-really-opened
description: A nav.dart register row said a regenerate would break a link that pushes the screen directly and never uses the route
metadata:
  type: project
  keywords: [adopted-files, nav.dart row, regenerate consequence, quietRoomStarterTree, MaterialPageRoute, pushNamed, routeName, deep link, register row wrong claim, S3]
  provenance: agent-unverified
  slug: a-register-row-that-copies-a-sibling-rows-regenerate-consequence-must-check-how-the-screen-is-really-opened
  phase: 3
  tags: [docs, adopted-files, starter-tree, recurrence]
  created: 2026-12-10
---

Starter tree Task 8 registered the route `/quietRoomStarterTree` in `lib/flutter_flow/nav/nav.dart`. No plan task owned the `docs/architecture/adopted-files.md` row, so the phase-close sweep wrote it. This repeats [[generated-auth-file-hand-edit-needs-an-adopted-files-row]].

The sweep copied the shape of the Devices clause. It said the quest tree's Build a starter tree opens the route, and that a regenerate would send it to the error page.
Three audit seats found both claims false at the polish pin. `_openStarterTree` in `lib/quiet_room/goals/goal_tree_widget.dart` pushes `MaterialPageRoute(... StarterTreeWidget ...)` directly and never reads `StarterTreeWidget.routeName`.
Only a typed URL, a link or a web reload reaches the route, and the goal-screens case in `test/web_routes_smoke_test.dart` opens it by path.
The Devices clause is true only because `profile_page_widget.dart` calls `context.pushNamed(DevicesPageWidget.routeName)`.

The suggested fix: say the route is reached by a link or reload, and the quest tree link pushes the screen directly. A regenerate would send a deep link to the error page and fail the route smoke test.
I do not know if the sweep applied that fix before land. The polish verdict was approve with the findings marked absorb. Check the row before relying on it.

Rule: a register row exists to say what a regenerate would break. Before writing the consequence, Grep the callers of the route name. If none call it, say only a URL reaches it.

Provenance note: no worktree sat at the landed tip, so this is the pattern, not a live instance. Landed-tip grounding failed at rungs 1 to 3 (cwd HEAD was `exp/extraction-lab`, the `_refinery` worktree was reaped). Facts come from audit findings pinned at `225ea8fe`. Verify before acting: read the `lib/flutter_flow/nav/nav.dart` row in `docs/architecture/adopted-files.md`.

> archived 2026-12-23: resolved — moved to archive
