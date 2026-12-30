---
name: library-lessons-shows-one-header-and-menu-per-page-so-a-multi-page-upload-repeats-the-same-header-and-own-sheets-get-no-studied-switch
description: Library Lessons draws one group per page, so a multi-page upload repeats one header, and own sheets have no Studied switch
metadata:
  type: project
  keywords: [SheetList, sheetSourceLine, Library Lessons, multi-page upload, page header, Studied switch, _studiedSwitch, own sheet, End state 11, sourceName, addedAt, open ask]
  provenance: code-verified
  slug: library-lessons-shows-one-header-and-menu-per-page-so-a-multi-page-upload-repeats-the-same-header-and-own-sheets-get-no-studied-switch
  phase: 4
  tags: [war, library, sheets, open-ask, plan-mismatch]
  created: 2026-12-29
---

Task 4.1 of plan two-trees-and-design-gaps built Library > Lessons. Two behaviors differ from a literal read of End state 11. Both were parked as asks for the Checkpoint. I saw no ruling in the audit log, so check the plan before acting.

Repeated page header. `SheetList` in `lib/quiet_room/sheets/sheet_list_widget.dart` draws one group, header and menu per `LessonSheet`. One material makes one `LessonSheet` per lean page, and every page copies the material's `sourceName` and `addedAt`.
So a multi-page upload shows N groups with the same header, such as "number.pdf · today". The lesson rows differ, but the learner cannot tell the groups apart. No test pumps a material with two lean pages.
The options put to the operator: group pages of one upload under one header (group by `sheetSkill.id`), or keep one group per page and add the page position to the header.

No Studied switch on own sheets. `_studiedSwitch` in `lib/components/pages/quiet_room_library/quiet_room_library_widget.dart` returns null when `sheet.number` is null. The studied set is keyed by course lesson number.
Every uploaded sheet is an own sheet with no number, so none of them shows the switch, though End state 11 says each sheet has one. A switch for own sheets needs a studied record keyed by sheet id, which is new work.

Side effect of the header: no source file name was stored before. The task added `sourceName` at upload and `addedAt` on the sheet, and carried them through seven files outside the plan's Files list. Sheets uploaded before this build have no `sourceName`, so `sheetSourceLine` shows their title in the file's place. The Firestore rules do not restrict extra fields on the material.

Verify still present before acting: `SheetList`, `sheetSourceLine` and `_studiedSwitch` at the paths above @ phase 4 (landed tip 87cfb44).
