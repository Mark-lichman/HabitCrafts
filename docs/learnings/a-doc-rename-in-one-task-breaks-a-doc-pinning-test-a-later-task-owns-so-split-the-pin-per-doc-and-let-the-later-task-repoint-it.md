---
name: a-doc-rename-in-one-task-breaks-a-doc-pinning-test-a-later-task-owns-so-split-the-pin-per-doc-and-let-the-later-task-repoint-it
description: "Renaming the Little tree card in the design doc broke a doc test that a later task owns, so the pin became per-doc."
metadata:
  type: project
  keywords: [home_cards_doc_test, design doc rename, Little tree card, See your Little tree, kSeeYourTree, files list, sibling task, per-doc pin]
  provenance: code-verified
  slug: a-doc-rename-in-one-task-breaks-a-doc-pinning-test-a-later-task-owns-so-split-the-pin-per-doc-and-let-the-later-task-repoint-it
  phase: 1
  tags: [docs, tests, plan-slice, naming]
  created: 2026-12-28
---

Task 1.6 renamed "Your tree card" to "Little tree card" and "See your tree" to "See your Little tree" in the design doc.

`test/home_cards_doc_test.dart` pinned the old card name against that doc. The test sits in Task 5.1's Files list and not in Task 1.6's. The full gate runs it, so Task 1.6 had to edit it.

The worker split the expected card name and the see-link label per doc in `_cardNames` and `_seeLinks`. The design doc entry holds the new text. The lessons doc entry still reads `kYourTree` and `kSeeYourTree` from code. No assertion was removed.

Three audit seats called the edit out of the file list, and all three approved it as needed and intent-consistent.

Open follow-up for Task 5.1: point both entries at the renamed constants, and keep both assertions.

Two rules for a plan that renames text in a doc:
- Grep `test/` for tests that read that doc. List each one in the renaming task's Files, or its audit asks who owns it.
- A worker report can lag the diff. Here the report said "See your tree" stayed in the doc, and the diff had renamed it. The diff rules.

Locate: `test/home_cards_doc_test.dart` (`_cardNames`, `_seeLinks`). Verify still present before acting. Read at the phase 1 refinery worktree, integration tip cf227f4.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].
