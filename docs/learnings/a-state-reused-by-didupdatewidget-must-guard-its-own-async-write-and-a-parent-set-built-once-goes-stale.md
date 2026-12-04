---
name: a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale
description: Toggle state needs a key and kind check after an await, and a filtered list needs a live parent set
metadata:
  type: project
  keywords: [StudiedLessonToggle, didUpdateWidget, stale save, async guard, ValueKey, initialOn, StudiedSheetsList, filtered list, State reuse, changeStudied, read after write]
  provenance: agent-unverified
  slug: a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale
  phase: 3
  tags: [flutter, widget-state, async, pattern]
  created: 2026-12-04
---

Audit finding resolved in a fix round before land: recorded as pattern, not live instance. I did not re-read the fixed code.

Three defects showed up in the Task 13 Studied toggle (`lib/components/pages/quiet_room_mastery/studied_toggle.dart`) and each can recur in any toggle that writes to a store.
1. A toggle with no key sits under a screen that changes its lesson. Flutter reuses the State through `didUpdateWidget`. A save still in flight then finishes on the next lesson's switch and sets its state and notice. The read path already guarded the change. The write path did not. Fix: capture the identity before the await and apply the result only if it still matches, or key the toggle by lesson.
2. A list reads the stored set once and hands each row an `initialOn`. A search filter hides a row and shows it again, so a new State starts from the stale set. Fix: the row reports each change to the parent, or each row reads the store on mount.
3. A write succeeds and a later read in the same try fails. The catch reports "not saved" though the event is stored. Fix: treat the change as saved and report the read failure. The wording for an unknown move was left as an open nit ("Nothing moves" may be false when the read failed).

Rule: after any await in a State method, re-check the widget identity. Keep one source of truth for a set that several rows edit.
Related: [[studied-set-writes-must-not-turn-off-lessons-the-screen-never-showed-and-backfill-must-use-the-old-seed-time]].
