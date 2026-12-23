---
name: the-lesson-session-say-sets-the-voice-error-after-the-await-with-no-try-check-so-a-late-failure-shows-under-the-next-try
description: The lesson player writes its voice error after the await with no try check, unlike the fixed item page
metadata:
  type: project
  keywords: [_voiceError, _say, late voice error, stale async result, lesson session, Play button, SpeechService speak, mounted guard, item_detail_widget, didUpdateWidget, try index]
  provenance: code-verified
  slug: the-lesson-session-say-sets-the-voice-error-after-the-await-with-no-try-check-so-a-late-failure-shows-under-the-next-try
  phase: 6
  tags: [flutter, widget-state, async, voice, open-nit]
  created: 2026-12-22
---

The item page Play button had a stale voice result bug. Late fix `p6-latefix-3` fixed it in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart`. `didUpdateWidget` now clears `_voiceError`. `_say` also checks `itemId == widget.itemId` after the await.

The same shape is still live in the lesson player. `_say` in `lib/quiet_room/lessons/lesson_session_widget.dart` awaits `speak(text)`. Then it runs `if (mounted) setState(() => _voiceError = error)`. It never checks which try the learner is on.
- The next-try reset clears `_voiceError` (the `setState` that sets `_index`).
- A play that fails after the learner moved on sets the error again, now under the new try.
- A success result after the move clears a message that belongs to the new try.

State at landed tip `66e120e`: the audit marked this `absorb` with `phaseClose: true`. The polish task did not fix it. No test holds it.

Fix: capture `final index = _index;` before the await. Guard with `mounted && index == _index`. Add one test that completes a held `speak` after the try advances and expects no error text.

Rule: any `_say` or `speak` call that sets screen state after an await needs an identity check. See [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]]. When one copy of a handler is fixed, grep the sibling screens for the same call.

Grounded on the `_refinery` worktree of this run, whose HEAD equals the landed tip (rung 2). Verify still present before acting: Grep `_voiceError = error` in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at line 503).
