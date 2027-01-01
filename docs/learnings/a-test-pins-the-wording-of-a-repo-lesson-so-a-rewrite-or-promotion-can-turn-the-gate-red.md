---
name: a-test-pins-the-wording-of-a-repo-lesson-so-a-rewrite-or-promotion-can-turn-the-gate-red
description: "Some tests pin lesson wording, so a lesson edit or promotion can turn the gate red."
metadata:
  type: project
  keywords: [test reads lesson, docs/learnings, lesson promotion, overwrite on promote, servitor edit, archive lesson, doc pin test, gate red]
  provenance: code-verified
  slug: a-test-pins-the-wording-of-a-repo-lesson-so-a-rewrite-or-promotion-can-turn-the-gate-red
  phase: 3
  tags: [war, tests, learnings, promotion, lesson-end-and-fixes]
  created: 2026-12-31
---

Some tests under `test/` read a file in `docs/learnings/` and assert its text.
A lesson edit or a same-slug promotion can then fail `flutter test`.
An archive move fails a test that does not read through `lessonFile` (`test/support/lesson_file.dart`).

Tests that read lessons at the phase 3 land of lesson-end-and-fixes:

- `test/merged_word_alias_test.dart` read the merged-word alias lesson from the hot folder only, until Task 4.3 moved it to `lessonFile`.
- `test/old_trees_retired_test.dart` reads the blank-title sheet name lesson and the seeded pill-name lesson.
- `test/study_export_test.dart` reads the attempt extra map lesson.
- `test/pronunciation_service_test.dart` reads the Azure scoring constants lesson.

Before you edit, promote or archive a lesson, grep `test/` for the start of its slug.
A full-slug grep can miss, because a test may split the slug across two string literals.

A recurrence update can meet a stale local copy.
A fix task may update the repo lesson while the local copy keeps the old text.
A promotion of the stale copy then restores the old text over the repo file.
Start the update from the repo file at the landed tip, not from the local copy.

`test/merged_word_alias_test.dart` now finds the merged-word alias lesson in the hot folder or in `archive/`.

Related: [[a-test-written-before-a-sibling-merges-its-archive-aware-lesson-helper-repeats-the-hot-folder-only-read-and-the-private-helper-leaves-two-more-tests-exposed]], [[the-merged-word-alias-reaches-state-reads-only-so-raw-id-goal-membership-reads-still-miss-the-partner]].

Locate-cue: verify still present before acting. Read at landed tip 436a351: grep `test/` for `lessonFile(` and `docs/learnings`.
