---
name: a-blank-title-own-sheet-names-itself-by-its-raw-sheet-id-in-sheetbranchtitle-so-the-pill-wrapper-must-stay-and-its-doc-names-the-wrong-fallback
description: An uploaded sheet with a blank title reads its raw sheet id in sheetBranchTitle, so the Little tree pill wrapper must stay
metadata:
  type: project
  keywords: [sheetBranchTitle, _lessonPillSheetName, lesson_pill.dart, blank title, own sheet, number null, raw sheet id, Little tree pill label, upload title, sheetSkill title, fold wrapper]
  provenance: code-verified
  slug: a-blank-title-own-sheet-names-itself-by-its-raw-sheet-id-in-sheetbranchtitle-so-the-pill-wrapper-must-stay-and-its-doc-names-the-wrong-fallback
  phase: 4
  tags: [war, tree, sheets, labels, plan-mismatch]
  created: 2026-12-29
---

`sheetBranchTitle` in `lib/quiet_room/tree/tree_labels.dart` reads the sheet title, then the lesson label of its number, then the raw sheet id.
Every uploaded (own) sheet is built with `number: null` in `lib/quiet_room/lessons/lesson_builder.dart`. So a blank-title own sheet reads its raw sheet id there, never the 第N課 label.

The Little tree pill uses a wrapper, `_lessonPillSheetName` in `lib/quiet_room/tree/lesson_pill.dart`. It reads the upload's title (`sheetSkill.title`) when the sheet title is empty, and `sheetBranchTitle` otherwise.
The Phase 3 Checkpoint ruling (fork B, 2026-12-29) set this so pages of one upload with blank titles can share a name and take a page position.
If someone folds the wrapper into `sheetBranchTitle`, a blank-title pill reads `b1 · Lesson 1`, the sheet id, as the worker's mutation run showed.

Two follow-on facts:
- The doc comment on `_lessonPillSheetName` at the landed tip says `sheetBranchTitle` "would read the 第N課 label there". That is true only for a numbered sheet, which production never builds with an upload title. The audit asked for a reword (absorb), and the comment still says 第N課 at the landed tip. Fix it before trusting it.
- The Library > Lessons list, Tonight and the sheet lesson page still call `sheetBranchTitle`. A blank-title own sheet shows its raw sheet id on those three screens and its upload title on the Little tree pill. The ruling scopes the fallback to the pill. Moving it into `sheetBranchTitle` would change all three screens and needs an operator ruling.

Verify still present before acting: `_lessonPillSheetName` in `lib/quiet_room/tree/lesson_pill.dart` and `sheetBranchTitle` in `lib/quiet_room/tree/tree_labels.dart` @ phase 4 (landed tip 87cfb44, read from the refinery worktree whose HEAD equals the tip).
