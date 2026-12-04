---
name: a-shared-service-that-keeps-the-last-recording-leaks-it-to-the-next-card-unless-the-session-clears-it
description: Skip on a say card offered the previous card's recording because the session reads one shared service
metadata:
  type: project
  keywords: [lastRecording, forgetRecording, PronunciationService, session verdict card, Hear my recording, kPlayRecordingLabel, Skip, unscored, shared state, stale result, SayCardProbe]
  provenance: code-verified
  slug: a-shared-service-that-keeps-the-last-recording-leaks-it-to-the-next-card-unless-the-session-clears-it
  phase: 2
  tags: [session, speech, shared-state, cascading-impact]
  created: 2026-12-03
---

The daily session holds one `PronunciationService` for every card. The service resets `_lastRecording` only when a new check starts.
After a say card kept a recording, Skip on a later say card ran no check. The verdict card read the service, found a recording, and offered "Hear my recording" for the earlier card's audio.
`SayCardProbe` did not show the bug because it records its own flag after its own check. The session reads the shared state, so it did.
A recognizer error after speech showed a related gap: the words already heard were dropped. The last fix round now keeps them and judges them. A language error still drops them. Device behavior of Android and the web plugin on stop-with-error is unverified.

Fix, landed in the last Task 9 fix round: `PronunciationService.forgetRecording()` clears the value, and the session calls it when it moves to the next card and when it asks again.
Rule: a service that keeps "the last result" is shared state. Whoever shows a new card must clear it before the card builds. Test with a recorded card followed by a skipped card.
Open: no probe-level test covers Skip after a kept recording. That file was fenced in the task.
Related: [[overlapping-pronunciation-checks-close-the-second-microphone]], [[async-listen-result-needs-an-attempt-token]].

Locate-cue: `forgetRecording` in `lib/components/pages/quiet_room_practice/pronunciation_service.dart`, called from `lib/components/pages/quiet_room_mastery/session_widget.dart`. Verify still present before acting.
Grounding: the `_refinery` worktree of this run had HEAD equal to the landed tip (rung 2).
