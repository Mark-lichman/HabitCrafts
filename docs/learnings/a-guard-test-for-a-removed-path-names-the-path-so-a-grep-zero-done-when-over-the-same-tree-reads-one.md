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

When a plan removes a path and adds a guard test for it, the guard must name the path, so a grep-zero Done when over the same tree no longer reads 0. Under `test` and `tool`, three files now name `assets/lessons`: `test/course_material_removed_test.dart`, `test/course_material_absent_test.dart` and `test/tool/one_way_test.dart`. None reads course data. Only the grep proxy flips.

Rules:
- Exclude the guard files from any grep-zero check over the removed path. Or write the check as "no reader", not "no mention".
- When a guard test must know a name that a grep-zero check forbids, build the name from fragments at run time. `_retiredNames` in `test/navigation_docs_test.dart` joins stems this way, so no whole retired name stands in the file.
- Re-run the old Done when after the guard lands, and read its count or marker. The worker gate does not run those greps. Only an audit caught the literal names (Major).
- Keep the guard. Without it, nothing stops the folder from coming back.
- The two course-material tests each hold their own copy of the path list. If the list changes, edit both. `course_material_absent_test.dart` also finds End state 12 in the plan file by its text, so a plan edit that rewords that line turns CI red.

Related: [[a-plan-that-deletes-the-shipped-course-must-give-one-task-the-test-and-pipeline-repoint-with-a-sized-fixture]].

Verify before acting: Grep `assets/lessons` under `test` and `tool`, and Grep `_retiredNames` in `test/navigation_docs_test.dart`.
