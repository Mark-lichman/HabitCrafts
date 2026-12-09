---
name: splitting-a-screen-into-pages-leaves-findsnothing-checks-on-the-moved-key-that-can-no-longer-fail
description: "When a key moves to page 3, a findsNothing check for it on page 1 passes even if the gate opens."
metadata:
  type: project
  keywords: [findsNothing, vacuous assertion, ia-submit, ia-q0-yes, four pages, shut screen, key moved to later page, negative test, self_assessment_test, test can no longer fail]
  provenance: code-verified
  slug: splitting-a-screen-into-pages-leaves-findsnothing-checks-on-the-moved-key-that-can-no-longer-fail
  phase: 2
  tags: [tests, widget-test, paging, design-update]
  created: 2026-12-09
---

Task 9 turned the "I did it" screen into four pages. The submit button (`ia-submit`) now shows on page 3 only. Five shut-screen tests in `test/self_assessment_test.dart` asserted `findsNothing` on `ia-submit` to prove the form stayed closed. After the split they passed even if the form opened on page 1.

The worker had moved the two positive checks to `ia-q0-yes` and left the five negative ones. Two audit seats caught it. Audit finding resolved in a fix round before land: at the phase 2 tip `934fa09` those assertions read `ia-q0-yes`, the first-page key, still expecting `findsNothing`, and `ia-submit` is used only in tap steps.

Rule: when a task moves a control to another page, grep the tests for every positive and negative check on its key. A negative check on a key that no longer renders there cannot fail. Point it at a key that renders on the page the check guards.
The positive text assertions in the same tests (the not-ready line and the gate text) still caught a wrong open, so the loss was small.
Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]].

Grounding: Grep on the `_refinery` worktree of the design-update run, branch ref equal to the landed tip (rung 2). Verify still present before acting: Grep `ia-q0-yes` in `test/self_assessment_test.dart`.
