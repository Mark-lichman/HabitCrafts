---
name: a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes
description: "A regenerate-consequence sentence in an adopted-files row went false when a task rewrote the method it described."
metadata:
  type: project
  keywords: [adopted-files row, regenerate consequence, nav.dart row, stale register row, _seeTree, from=tree, second Your tree, register sentence, phase close sweep]
  provenance: code-verified
  slug: a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes
  phase: 3
  tags: [gotcha, docs, adopted-files, navigation, navigation-and-journeys]
  created: 2026-12-23
---

The nav.dart row in `docs/architecture/adopted-files.md` ends with a sentence on what a FlutterFlow regenerate would break. It said a regenerate that dropped the `from` read would make See your tree leave the tree beneath with the pill fill from before the lesson.

Task 2 rewrote `_seeTree` so the non-tree arm pops, then pushes Your tree. That made the sentence false. Dropping `from` now completes the old tree's await, so the fill is fresh. The real consequence is a second Your tree over the first.

The worker said the row "describes only the from=tree pop, which is still true". Its last sentence described the old `goNamed` arm. The row sat outside the task diff and the Files list. The auditor found it at the phase-close sweep, and a later fix round rewrote it.

Rule: a consequence sentence names a behavior of code, not just a file. When a task changes the method a row's sentence describes, re-read the whole row for each arm of that method, not only the clause the task meant to touch. Grep the register for the method name and the symbols it calls.

Related: [[adopted-files-row-ordered-before-the-code-it-describes-reads-false-at-an-older-pin]] and [[a-go-after-a-push-never-completes-the-pushed-screens-future-so-an-await-that-reloads-needs-a-pop-back]].

Grounding: Read and Grep on the `_refinery` worktree whose HEAD equalled the landed tip ab34fc7 (rung 2). Verify still present before acting: Grep `second Your tree` in `docs/architecture/adopted-files.md` (line 107) and read `_seeTree` in `lib/quiet_room/lessons/lesson_session_page.dart`.
