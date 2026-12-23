---
name: the-lesson-session-say-sets-the-voice-error-after-the-await-with-no-try-check-so-a-late-failure-shows-under-the-next-try
description: Resolved in phase 7, the lesson player _say now guards on the try index, and two sibling play handlers still check mounted only
metadata:
  type: project
  keywords: [_voiceError, _say, late voice error, stale async result, lesson session, Play button, SpeechService speak, mounted guard, TeachCard, HearProbe, _audioError, try index]
  provenance: code-verified
  slug: the-lesson-session-say-sets-the-voice-error-after-the-await-with-no-try-check-so-a-late-failure-shows-under-the-next-try
  phase: 7
  tags: [flutter, widget-state, async, voice, resolved]
  created: 2026-12-22
---

The item page Play button had a stale voice result bug. Late fix `p6-latefix-3` fixed it in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`. `didUpdateWidget` now clears `_voiceError`. `_say` also checks `itemId == widget.itemId` after the await.

The lesson player had the same shape, and phase 6 left it open as a Nit. Phase 7 task `seed-1` fixed it. `_say` in `lib/quiet_room/lessons/lesson_session_widget.dart` now captures `final index = _index;` before the await. It then guards with `if (mounted && index == _index) setState(() => _voiceError = error)`. The next-try reset still clears `_voiceError`. Test `test/lesson_session_test.dart` maps to the task.

Still open, and not in any task slice: two sibling handlers in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` use the mounted-only form.
- `_TeachCardState._play` sets `_audioError` after `await speak(...)` with `if (mounted)`.
- The `HearProbe` `_play` does the same.
- Hypothesis, agent-unverified: a late failure shows under the next probe only if the session reuses one widget state across probes. An auditor did not check this. Check the probe keys in `session_widget.dart` before fixing.

Rule: any `_say`, `_play` or `speak` call that sets screen state after an await needs an identity check. See [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]]. When one copy of a handler is fixed, grep the sibling screens for the same call.

Lifecycle note: the phase 7 audit flagged the phase 6 copy of this lesson as stale ("says still live"). This copy supersedes it at the same tier.

Grounded on the `_refinery` worktree of the phase 7 run, HEAD at the integration tip `b23ce64` (rung 2). The landed tip `ada0e63` merges that tip. Verify still present before acting: Grep `index == _index` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at line 505).
