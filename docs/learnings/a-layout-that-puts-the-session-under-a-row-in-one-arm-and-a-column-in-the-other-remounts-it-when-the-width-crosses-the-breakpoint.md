---
name: a-layout-that-puts-the-session-under-a-row-in-one-arm-and-a-column-in-the-other-remounts-it-when-the-width-crosses-the-breakpoint
description: "A session placed under a Row on wide screens and a Column on narrow ones restarts when the width crosses the breakpoint unless it has a GlobalKey."
metadata:
  type: project
  keywords: [GlobalKey, KeyedSubtree, SessionLayout, breakpoint, rotation, resize, remount, State lost, lesson restarts, Row vs Column, reparent]
  provenance: code-verified
  slug: a-layout-that-puts-the-session-under-a-row-in-one-arm-and-a-column-in-the-other-remounts-it-when-the-width-crosses-the-breakpoint
  phase: 2
  tags: [gotcha, flutter, widget-state, lessons-and-learning-tree]
  created: 2026-12-17
---

Task 9 first built `SessionLayout` in `lib/quiet_room/tree/session_layout.dart` as a stateless widget. The wide arm was a `Row` and the narrow arm was a `Column`. The session had no key.

Flutter cannot move a `State` between parents of different types. A tablet rotation or a browser resize across 1000 px unmounted the session. `LessonSessionWidget` then restarted at try 1 under a new session id. A practice card lost its typed text.

Two audit seats rated it Major. No test resized across the breakpoint, so the first nine tests passed.

Fix at the tip: `_SessionLayoutState` owns one `GlobalKey`. Both arms wrap the session in `KeyedSubtree(key: _sessionKey, ...)`. The element moves to the new parent and keeps its state.

Rule: any layout that switches parent type by width must key the stateful child with a `GlobalKey`. Add a test that pumps wide, answers one try, shrinks the view, and asserts the second try still shows.

Verify still present before acting: Grep `_sessionKey` in `lib/quiet_room/tree/session_layout.dart` (found at phase 2, landed tip 5933caa).
