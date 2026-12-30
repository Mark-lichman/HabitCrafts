---
name: a-blank-title-own-sheet-reads-its-upload-title-in-sheetbranchtitle-and-the-pill-wrapper-is-gone
description: sheetBranchTitle holds the upload title fallback for a blank-title uploaded sheet, and the Little tree pill wrapper is deleted
metadata:
  type: project
  keywords: [sheetBranchTitle, lessonPillSheetName, sheetNamesOf, lesson_pill.dart, tree_labels.dart, blank title, own sheet, number null, raw sheet id, upload title, sheetSkill title, page position, PIN-9]
  provenance: code-verified
  slug: a-blank-title-own-sheet-reads-its-upload-title-in-sheetbranchtitle-and-the-pill-wrapper-is-gone
  phase: 5
  tags: [war, tree, sheets, labels, ruling]
  created: 2026-12-29
---

`sheetBranchTitle` in `lib/quiet_room/tree/tree_labels.dart` reads the sheet title, then the upload title (`sheetSkill.title`), then the lesson label of its number, then the raw sheet id.
Every uploaded (own) sheet is built with `number: null` in `lib/quiet_room/lessons/lesson_builder.dart`. So a blank-title own sheet never reads the 第N課 label. It reads its upload title, and its raw sheet id only when the upload title is blank too.

History, so an old note does not mislead:
- In Phase 4 the Little tree pill held the upload title fallback in a wrapper, `lessonPillSheetName` in `lib/quiet_room/tree/lesson_pill.dart`. The other screens read the raw sheet id for a blank-title own sheet.
- The Phase 4 Checkpoint ruling (fork B, 2026-12-29) folded the fallback into `sheetBranchTitle`. Phase 5 did the fold and deleted the wrapper (commit 4147eef).
- Do not add the wrapper again. Put a new name rule in `sheetBranchTitle`, so every screen reads one name.

The fold made sibling blank-title pages of one upload share a name. `sheetNamesOf` in `lib/quiet_room/tree/lesson_pill.dart` adds the page position for them, such as "Snack menu, page 2". The Little tree pill, Tonight and the sheet lesson page call that one rule (commit 1541481). Write no second copy of it.

Verify before acting: `sheet.sheetSkill?.title` in `lib/quiet_room/tree/tree_labels.dart`, `number: null,` in `lib/quiet_room/lessons/lesson_builder.dart` and `Map<String, String> sheetNamesOf(` in `lib/quiet_room/tree/lesson_pill.dart`. `test/old_trees_retired_test.dart` runs these greps.
