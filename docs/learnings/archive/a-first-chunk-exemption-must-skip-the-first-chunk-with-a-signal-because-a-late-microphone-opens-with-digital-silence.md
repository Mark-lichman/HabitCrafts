---
name: a-first-chunk-exemption-must-skip-the-first-chunk-with-a-signal-because-a-late-microphone-opens-with-digital-silence
description: "An exemption for the first audio chunk is spent early when the microphone opens with exact-zero chunks, so key it on the first signal."
metadata:
  type: project
  keywords: [first chunk, ramp-up dip, digital silence, sawChunk, sawSignal, room level, microphone opens late, exact zeros, 433, ruling 8B, pronunciation listen, audio gotcha]
  provenance: code-verified
  slug: a-first-chunk-exemption-must-skip-the-first-chunk-with-a-signal-because-a-late-microphone-opens-with-digital-silence
  phase: 5
  tags: [pronunciation, audio, pattern, onboarding]
  created: 2026-12-14
---

Operator ruling #433 said the first chunk of a listen never sets the room level, because a microphone ramp-up can open with a dip.
Task 26 first coded that literally, with a flag set by the first chunk of any kind.
Digital silence (an exact-zero chunk) is already left out of the room measure. A late-opening microphone sends zeros first.
So the zero chunk used the exemption, and the ramp-up dip in chunk 2 was counted. With five counted chunks or fewer the room is the quietest one, and it only falls, so a -70 dBFS dip locked the room there.
Steady -35 dBFS noise then read as speech, ran to `listenCap` and went to Azure for scoring.

Two audit seats found it. One filed it as a Minor fix and one as an `ask`. The operator took the first-signal reading.
The shipped shape in `lib/components/pages/quiet_room_practice/pronunciation_service.dart`: `_sawSignal` replaces `_sawChunk`, and `first = db.isFinite && !_sawSignal`.
`_onChunk` also judges nothing until `_sorted` holds a counted chunk, so a lone first signal chunk past the window never reads steady noise as speech.

Rule: when a rule exempts "the first" sample, say which first. Define it on the stream after the filters that drop empty samples, then add a test that feeds zeros, a dip, then steady noise.
The suite had no zero-then-dip case until the audit named it. The worker had followed the ruling word for word.
Related: [[steady-noise-between-minus-26-and-minus-20-dbfs-is-neither-speech-nor-silence-so-a-listen-that-heard-speech-runs-to-the-cap]].

Grounding: Read on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `_sawSignal` in `lib/components/pages/quiet_room_practice/pronunciation_service.dart`.

> archived 2026-12-23: resolved — moved to archive
