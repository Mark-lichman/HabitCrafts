---
name: a-comment-line-inside-a-pubspec-assets-list-ends-the-line-matching-guard-scan-early
description: "A comment between pubspec asset entries stops a guard test that breaks at the first non-matching line."
metadata:
  type: project
  keywords: [pubspec assets, comment in list, guard test, _assetEntries, course_material_removed_test, line scan, break on first non-match, yaml comment]
  provenance: agent-unverified
  slug: a-comment-line-inside-a-pubspec-assets-list-ends-the-line-matching-guard-scan-early
  phase: 3
  tags: [onboarding, pubspec, test-guard]
  created: 2026-12-12
---

Audit finding resolved in a fix round before land, recorded as pattern, not live instance.

The pattern: `test/course_material_removed_test.dart` reads the `assets:` list of `pubspec.yaml` with a line pattern for 4-space `- entry` lines.
It stops at the first line that does not match.
Flutter accepts a YAML comment inside the list, but the test does not.
A comment placed between entries cuts the scan short, so later entries (here `assets/jsons/starter_course/`) escape the guard.
The guard still passes, so nothing fails to show the loss.

Task 6 added the starter course entry with a comment in the list.
Two audit seats caught it, and the comment moved into the block above `assets:`.

Rule: put an explanation for an asset entry above `assets:`, or in the docstring of the file that needs it.
Keep every asset entry a plain list line.
Add the starter course entry as a folder entry of its own, because a folder entry skips subfolders.

Related: [[a-guard-test-for-a-removed-path-names-the-path-so-a-grep-zero-done-when-over-the-same-tree-reads-one]].
