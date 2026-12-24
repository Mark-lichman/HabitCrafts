---
name: a-repo-root-glossary-escapes-a-sweep-of-lib-test-and-docs-so-it-keeps-the-old-rule-wording
description: "GLOSSARY.md at the repo root sits outside a lib, test and docs sweep, so it kept the old end-of-run wording."
metadata:
  type: project
  keywords: [GLOSSARY.md, glossary, sweep scope, sibling sites, last try, last answerable try, First run row, phase-close sweep, repo root file, git grep pathspec, polish task]
  provenance: code-verified
  slug: a-repo-root-glossary-escapes-a-sweep-of-lib-test-and-docs-so-it-keeps-the-old-rule-wording
  phase: 4
  tags: [docs, sweep, plan-mismatch, lessons-and-learning-tree]
  created: 2026-12-18
---

Plan 2026-12-16, phase 4: Task 26 moved `lesson_done` to the last answerable try. The polish task reworded four sites to "last answerable try": rule 4 of `docs/learning-and-mastery-pathways.md`, `docs/design/lessons-and-learning-tree.md`, the `jp_event.dart` header and `markLessonDone` in `jp_store.dart`.
Its sibling sweep was `git grep "last try"` over `lib`, `test` and `docs`. The repo-root `GLOSSARY.md` is in none of those folders.
Four audit seats found it at line 13, the First run row: "It ends when the last try is answered". They routed it `absorb` with `phaseClose: true`. The phase landed with the tree of the polish branch, so the line stayed.

A glossary defines domain terms, so a reader predicts the write wrongly. A trailing rule card is a try that is never answered, so it no longer holds `lesson_done` back.
Rule: when a task restates a domain rule, add every root-level file that defines terms to the sweep pathspec: `GLOSSARY.md`, `README.md`, `CLAUDE.md`. A pathspec of `lib test docs` skips them.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[lesson-done-is-written-on-the-finish-tap-though-the-design-doc-and-pathways-rule-4-say-the-run-ends-at-the-last-answer]].

Grounding: read on the `_refinery` worktree of this run, branch ref `045e9b0`, the source tree of the landed tip `e2ca5a0` (rung 2). Verify still present before acting: Grep `last try` in `GLOSSARY.md` (found at line 13). If it no longer matches, a later change fixed it.

> archived 2026-12-23: resolved — moved to archive
