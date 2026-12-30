---
name: removing-a-route-hand-off-leaves-a-browser-only-smoke-test-that-pins-the-old-widget-type-and-no-vm-gate-runs-it
description: "Goals-tab hand-off removal left test/web_routes_smoke_test.dart pinning GoalTreeWidget, and only the CI chrome job runs that file."
metadata:
  type: project
  keywords: [web_routes_smoke_test, TestOn browser, platform chrome, web-build-and-chrome-tests, route widget map, GoalTreeWidget, NorthStarTreeWidget, hand-off removed, consumer link, worker gate blind spot, late fix, find.byType]
  provenance: agent-unverified
  slug: removing-a-route-hand-off-leaves-a-browser-only-smoke-test-that-pins-the-old-widget-type-and-no-vm-gate-runs-it
  phase: 2
  tags: [pattern, ci, tests, two-trees-and-design-gaps, late-fix]
  created: 2026-12-28
---

Task 2.2 made the no-goal Goals route always build the Big tree (`NorthStarTreeWidget`). Before, that widget handed an empty account to `GoalTreeWidget`.

`test/web_routes_smoke_test.dart` maps each route to the widget type it must build. Its `/quietRoomGoalTree` row still named `GoalTreeWidget`, so after the change nothing built that type and `find.byType` found none.

Why nothing caught it before audit:
- The file is `@TestOn('browser')`. The VM `flutter test` run in the worker gate skips it.
- CI runs it in the `web-build-and-chrome-tests` job with `--platform chrome`.
- Audit round 1 named it as a Major. The first fix round (two ace commits) did not touch it, and round 2 named it again.
- Late fix `p2-latefix-1` changed only that test file and landed it. Late fixes 2 and 3 handled the other round 2 Major and a doc claim.

Rule: when a task changes which widget a route builds, grep every test that maps routes to widget types, including `@TestOn('browser')` files. A VM gate cannot run them, so name them in the slice or the sweep. The audit "consumer link" that a fixer chain skipped was exactly this file.

Related: [[flutter-chrome-platform-tests-fail-to-connect-on-the-dev-machine-and-ci-skips-them]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: not read at the landed tip. Rung 1 failed (cwd HEAD was `exp/extraction-lab`, with no `lib/quiet_room/lessons`). Rung 2 found the `_refinery` entry with HEAD equal to tip 74c187e, but its worktree directory was reaped. Rung 4: facts come from pinned audit verdicts and the merged `p2-latefix-1` record. Verify before acting: Grep `_goalScreens` in `test/web_routes_smoke_test.dart`.
