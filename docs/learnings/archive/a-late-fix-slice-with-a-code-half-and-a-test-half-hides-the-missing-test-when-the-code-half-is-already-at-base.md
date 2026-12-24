---
name: a-late-fix-slice-with-a-code-half-and-a-test-half-hides-the-missing-test-when-the-code-half-is-already-at-base
description: "An empty late-fix diff is a no-op only if the slice had no test half, and one audit rejected an empty task for that."
metadata:
  type: project
  keywords: [late-fix, empty diff, at-tip, late-fix:rejected, already at base, test half, p3-latefix-7, courseItemLookup, zero commit task, pin transfer, regression test]
  provenance: agent-unverified
  slug: a-late-fix-slice-with-a-code-half-and-a-test-half-hides-the-missing-test-when-the-code-half-is-already-at-base
  phase: 3
  tags: [war, late-fix, pattern, sheet-upload-and-extraction]
  created: 2026-12-20
---

Phase 3 of sheet-upload-and-extraction ran ten late-fix tasks. Four of them found their branch tip equal to the integration tip.

Three were true no-ops, and the audits closed them as `late-fix:at-tip` with Nit notes:
- p3-latefix-1: a learning item that an earlier phase commit had already reworded.
- p3-latefix-5: a runbook remedy that the earlier late fix 518836798 had already changed to name `key` and `keys`.
- p3-latefix-4: the same OPM line and test that p3-latefix-3 had just landed.
The slices named wording that differed from the shipped text. The audits accepted the shipped text, because it met the slice intent and carried a guard test.

One was not a no-op. p3-latefix-7 asked for two things: a production fix so the lesson session page loads with a `CourseNoMaterial` course, and a session-page test. Commit 581fc50 had already landed the production half. The task added no commit, so the test half was missing. Two seats rated it Major, and the first verdict was `late-fix:rejected`. A second round added the tests and the verdict became `late-fix:approve`.

Rule: when a late-fix slice has a code half and a test half, an empty diff only proves the code half. Before dispatch, grep the base for the test as well as the defect. Before accepting an empty late-fix audit, check that the slice's test exists and calls the default path.
A slice's literal code (here `widget.lookup ?? (await ItemCatalog.load()).byId`) can be stale at the base while the behavior is right. Compare behavior, not the literal.

Related: [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]], which covers the pin-transfer side. In this run no late-fix task escalated as empty-unmatched.
The missing-test pattern also fits [[a-widget-with-an-optional-dependency-needs-a-test-that-passes-null-because-the-route-builder-passes-none]].

Grounding: not read at the landed tip. No rung reached it: the cwd HEAD was branch exp/extraction-lab, the run worktrees were reaped, and the landed branch had a ref with no worktree. The claims rest on pinned audit rationale and merge records. Verify still present before acting: Grep `_NoMaterialSource` in `test/own_sheet_items_test.dart`.

merged into [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]]

> archived 2026-12-24: resolved — moved to archive
