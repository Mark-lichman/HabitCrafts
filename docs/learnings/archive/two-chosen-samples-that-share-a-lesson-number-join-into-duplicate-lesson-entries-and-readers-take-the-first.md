---
name: two-chosen-samples-that-share-a-lesson-number-join-into-duplicate-lesson-entries-and-readers-take-the-first
description: "Resolved in phase 3, composeCourse joins same-number lessons into one and recomputes missingLessons after the join."
metadata:
  type: project
  keywords: [composeCourse, materials, sample join, duplicate lesson number, lessonByNumber, lesson merge, chosen samples, missingLessons, _addLesson, derived list after join]
  provenance: code-verified
  slug: two-chosen-samples-that-share-a-lesson-number-join-into-duplicate-lesson-entries-and-readers-take-the-first
  phase: 3
  tags: [onboarding, materials, resolved, pattern]
  created: 2026-12-12
---

The defect: `composeCourse` in `lib/quiet_room/materials.dart` once kept each sample's lesson object with its own number.
Two samples that both hold lesson 1 gave two lesson-1 entries. Readers key on the number and take the first match (`JpLessonsDoc.lessonByNumber`, the lesson page, `plan_builder.dart`, `seed.dart`).
The first join test used one sample twice, so every item deduped and no duplicate lesson survived.
`course_upload.py --sample` does not renumber a sample's sheets, so an overlap is normal.

Resolved at the phase 3 landed content (Task 7, PIN-9 carried defect).
- `_addLesson` appends a later source's items to the end of the lesson that already has that number. The earlier lesson's other fields stay. Each number appears once.
- The starter course stays apart, because its numbers are -19 to 0.
- A test with two distinct samples that share a lesson number checks the join and the item order.

A second defect came with the first fix, and the audit caught it.
The join appended every source's `missingLessons` into one list. A number that sample one lists as missing and sample two supplies stayed in the list, and could appear twice.
The lesson footnote then said "Lessons 2 have no usable source sheet" while lesson 2 existed.
Fix at the landed content: `missingLessons` is the distinct numbers from all sources that are not keys of `byNumber`, computed after the join.

Pattern: when a join merges entries, recompute every list derived from the entries (missing, count, names) after the join. Do not concatenate them from the sources. Add one assertion per derived list.

Locate-cue: verify still present before acting. Found at `lib/quiet_room/materials.dart` (`composeCourse`, `_addLesson`, the `missingLessons` comprehension) and `test/materials_test.dart` @ phase 3, read in the `_refinery` worktree on `integration/onboarding/phase-3` (HEAD `01c02e5`, the non-base parent of landed tip `097e744`), rung 2 by branch not exact SHA.
Related: [[starter-lessons-numbered-minus-19-to-0-print-as-di-minus-19-ka-on-every-lesson-label-site]], [[sample-upload-picks-manifest-json-and-sheetcount-and-no-reader-names-them-yet]].

> archived 2026-12-23: resolved — moved to archive
