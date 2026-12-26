---
name: the-sheet-lesson-route-register-row-names-only-a-reload-or-link-though-every-in-app-lesson-row-now-pushes-it-by-name
description: "The nav.dart row says a regenerate breaks a reload or link, but three in-app lesson rows push the route by name."
metadata:
  type: project
  keywords: [adopted-files row, nav.dart row, quietRoomSheetLesson, regenerate consequence, openSheetLessonPage, web reload or link, register row understates, pushNamed, error page]
  provenance: code-verified
  slug: the-sheet-lesson-route-register-row-names-only-a-reload-or-link-though-every-in-app-lesson-row-now-pushes-it-by-name
  phase: 5
  tags: [gotcha, docs, adopted-files, navigation, navigation-and-journeys]
  created: 2026-12-23
---

Task 4 added the sheet lesson route to the nav.dart row in `docs/architecture/adopted-files.md`. The row says a regenerate would drop the route, so "a web reload or link to `/quietRoomSheetLesson`" would open the error page.

That was true at Task 4, because nothing called `openSheetLessonPage` yet. The correctness auditor noted it and said Task 5 would add callers.

Task 5 then made three in-app callers: the Your tree lesson rows, the Library Lessons chip rows, and Today's All parts. Under the router, `openSheetLessonPage` runs `context.pushNamed` on the route name. A regenerate that drops the route now breaks every in-app lesson row, not only a reload or a link.

The row sentence was not re-read when Task 5 landed. Task 5's audits raised other register findings and fixed the `from` clause and the session-route clause. They did not raise this clause. At the landed tip the row still names reload and link only.

Rule: when a task adds callers of a route a register row already names, re-read that row's consequence sentence for the new callers. A sentence written for "no caller yet" is a time-stamped claim.

Related: [[a-register-row-consequence-sentence-describes-the-method-arm-a-later-task-rewrote-so-re-read-the-row-when-the-method-it-names-changes]] and [[a-register-row-that-copies-a-sibling-rows-regenerate-consequence-must-check-how-the-screen-is-really-opened]].

Grounding: Read and Grep on the `_refinery` worktree of this run at integration tip b49b8c7, the second parent of landed tip fa0071b (rung 2). Verify still present before acting: Grep `sheet lesson route` in `docs/architecture/adopted-files.md` (line 107) and `pushNamed` in `lib/quiet_room/lessons/sheet_lesson_page.dart`.

> archived 2026-12-26: resolved — moved to archive
