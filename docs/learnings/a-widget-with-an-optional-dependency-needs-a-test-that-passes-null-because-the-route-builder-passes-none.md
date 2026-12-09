---
name: a-widget-with-an-optional-dependency-needs-a-test-that-passes-null-because-the-route-builder-passes-none
description: "A worker said every caller of SelfAssessmentWidget passes a catalog, but the nav route passes none, so the load-the-shipped-catalog arm needed its own test."
metadata:
  type: project
  keywords: [SelfAssessmentWidget, catalog null, ItemCatalog.load, nav.dart route, optional parameter, fallback arm, passCatalog, goal_moments_test, worker report claim, every caller, quietRoomIDidIt]
  provenance: code-verified
  slug: a-widget-with-an-optional-dependency-needs-a-test-that-passes-null-because-the-route-builder-passes-none
  phase: 3
  tags: [tests, nav, goals, design-update, plan-mismatch]
  created: 2026-12-09
---

Task 12 (design-update phase 3) made the "I did it" celebration read item kinds from an `ItemCatalog` for its Words and Grammar lines. When the widget gets no catalog, `_loadCatalog` in `lib/quiet_room/goals/self_assessment_widget.dart` calls `ItemCatalog.load()` after the save and reports a failure with `reportCaught`.

The worker report said every caller passes a catalog. The audit found that false. The `SelfAssessmentWidget` built in `lib/flutter_flow/nav/nav.dart` passes only `skillId`. The three in-app callers (`goal_tree_widget.dart`, `milestone_reminder.dart`, `skill_detail_widget.dart`) pass `catalog`. So a learner who opens the route by URL runs the fallback arm.

Every test in `test/goal_moments_test.dart` passed `catalog:` first, so neither the success arm nor the failure arm ran. The audit asked for a test. It landed before the tip: the `celebrate` helper takes `passCatalog`, and two tests (around lines 302 and 312) cover "with no catalog passed, loads the shipped one" and "the load failing, reports it". The same audit round found the field's doc comment named only the setup screen, so it lagged the new use.

Rule: when a widget takes an optional dependency, grep every construction site, including `nav.dart`, before accepting "every caller passes it". A route builder gets URL params only. Test the null arm on purpose.

Related: [[a-plain-materialapp-test-runs-only-the-fallback-arm-of-a-gorouter-maybeof-branch]], [[the-goal-screens-have-no-in-app-link-so-a-learner-reaches-them-only-by-url]].

Grounding: Grep of `SelfAssessmentWidget(` over `lib` and of `catalog` in `test/goal_moments_test.dart` on the `_refinery` worktree of the design-update run, branch ref equal to `5f6668a`, the second parent of the landed merge `393f724` (rung 2). Verify still present before acting: Grep `passCatalog` in `test/goal_moments_test.dart`.
