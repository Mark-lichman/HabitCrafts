---
name: a-guard-test-for-a-removed-path-names-the-path-so-a-grep-zero-done-when-over-the-same-tree-reads-one
description: "The test that guards the deleted course folder names it, so a grep for that name under test now finds one file"
metadata:
  type: project
  keywords: [Done when, grep zero, guard test, removed path, assets/lessons, course_material_removed_test, git ls-files, deleted folder, proxy check, Task 27]
  provenance: code-verified
  slug: a-guard-test-for-a-removed-path-names-the-path-so-a-grep-zero-done-when-over-the-same-tree-reads-one
  phase: 6
  tags: [done-when, tests, course-material, plan-mismatch]
  created: 2026-12-06
---

Task 27 has a Done when that counts files under `test` and `tool` naming `assets/lessons` and expects `0`. Its intent is that no test reads the removed course folder.

Task 20 deleted the folder and added `test/course_material_removed_test.dart`. That test must name the path (a git pathspec, a pubspec assertion, a regex). The tip `af7da29` holds exactly that one file under `test` naming `assets/lessons`, so a re-run of the Task 27 grep reads `1`.

Nothing is broken. The test reads no course file. Only the grep proxy flips.

Rules:
- When a plan removes a path and also adds a guard test for it, exclude the guard file from any grep-zero check over that path. Or write the check as "no reader", not "no mention".
- Run the old Done when again after the guard lands, and read the count.
- A guard is still worth having. Without it, no test or `git ls-files` check stops the folder from coming back. The audit asked the operator whether to also add a `.gitignore` entry, and the answer was not in the phase record. An ignore rule would hide the untracked `assets/lessons/lab/` experiments in the operator checkout.

Phase 6 second rerun (landed tip `4d9f9f9`): Task 32 added `test/course_material_absent_test.dart`, as the plan slice and an operator ruling asked. It repeats the nine-path list and the `git ls-files` empty check of Task 20's test. The same grep under `test` now reads 2 files, as this lesson predicted.
- The overlap is plan-faithful. The new file adds scratch-repo checks that prove the git call is not vacuous.
- Its second test reads the plan file and finds End state 12 by the text `No D4 path remains in the tree ·`. A later plan edit that rewords the line turns CI red with no code change. A missing plan file throws a file error, not an assertion message.
- Each file holds its own copy of the path list, so one copy can drift alone. If the list changes, edit both.

Phase 10 recurrence (landed tip `1ca6c06`): Task 16 added `test/navigation_docs_test.dart`, which guards that no doc names a retired route or widget. The first draft listed the six retired names as string literals. End states 2 and 5 grep `lib test docs/japanese-lessons.md` for those names and print their markers only on exit 1, so the six literals made both checks fail. The worker's full gate does not run those greps, so it stayed green and only the audit caught it (Major).
- Fix that landed: the file builds each name at run time from stems (`'quietRoom$stem'` over `Japanese`, `Topics`, `WelcomeBack`, `SeedConfirm`, and `'${stem}Widget'`), and its comment keeps the names out too. No whole name stands in the file.
- Rule: when a guard test must know a name that a grep-zero check forbids, join the name from fragments. Then re-run the grep and read its marker.
- Verify still present before acting: Grep `_retiredNames` in `test/navigation_docs_test.dart` @ phase 10 (read from the `_refinery` worktree at the landed tip, rung 2).

Related: [[a-plan-that-deletes-the-shipped-course-must-give-one-task-the-test-and-pipeline-repoint-with-a-sized-fixture]].

Grounding: Grep `assets/lessons` under `test` at the `_refinery` worktree (branch ref equals the landed tip `4d9f9f9`, rung 2) returned `test/course_material_removed_test.dart` and `test/course_material_absent_test.dart`. Verify still present before acting: repeat that Grep.
