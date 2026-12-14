---
name: steady-noise-between-minus-26-and-minus-20-dbfs-is-neither-speech-nor-silence-so-a-listen-that-heard-speech-runs-to-the-cap
description: "The dead band of steady noise still never ends a listen, and phase 5 fixed the three stale claims and bounded the room fall."
metadata:
  promoted: dev/2026-12-11-onboarding@phase-4
  type: project
  keywords: [pronunciation listen, speechLevelFor, silenceLevelFor, speechCeilingDbfs, speechSilenceGapDb, listenCap, room level, dead band, steady noise, never speech, 423, 433, confirmRoom, sawSignal, suppressor fade, say-it auto-stop]
  provenance: code-verified
  slug: steady-noise-between-minus-26-and-minus-20-dbfs-is-neither-speech-nor-silence-so-a-listen-that-heard-speech-runs-to-the-cap
  phase: 5
  tags: [pronunciation, audio, gotcha, resolved, onboarding]
  created: 2026-12-13
---

Task 21 (#423) made each listen measure its room and set the speech and silence levels from it.
In `lib/components/pages/quiet_room_practice/pronunciation_service.dart`, `speechLevelFor(room)` is room + 12 dB, clamped to -40 through -20 (`speechCeilingDbfs`).
`silenceLevelFor(room)` is the smaller of max(-50, room + 4) and `speechLevelFor(room) - 6` (`speechSilenceGapDb`).

The dead band stays, and it is by design. Steady noise at level R in a loud room falls in three bands.
R below -26 dBFS is silence, so a listen that heard speech ends. R at or above -20 counts as speech.
R from -26 up to -20 is neither, so a listen that heard speech runs to `listenCap` (20 s), and the Stop button is the only exit.
The code is the truth. No one has seen the band on a real device.

Phase 5 fixed what phase 4 left open.
- The three stale "never speech" claims are gone at the landed tip. The header comment, the `_Listen` class doc and `docs/japanese-lessons.md` now bound the claim by `speechCeilingDbfs` and name the dead band. Seed-1 fixed the doc. Task 26 rewrote the two code comments, so the late-fix task for them found nothing to do.
- The low opening chunk can no longer latch the room low. Task 26 (#433) made the first chunk that carries a signal skip the room measure (`_sawSignal` in `_Listen`). See [[a-first-chunk-exemption-must-skip-the-first-chunk-with-a-signal-because-a-late-microphone-opens-with-digital-silence]].
- A steady stretch of `roomWindow` at the room level now confirms the room (`_Listen._confirmRoom`). A suppressor that fades the noise later can no longer turn the earlier noise into speech.

Trade-offs the operator accepted under #433, none seen on a phone yet:
- A voice held within `silenceMarginDb` of one level for about two `roomWindow` spans from the start reads as the room and is never scored.
- A gradual fade of about 4 dB per chunk leaves each fade chunk below the steady band, so the stretch resets. At the tip no code covers it, and the audit ask on it has no recorded ruling.
- The room level is still the 20th percentile of the counted chunks and only falls.

Rule: when a rule replaces a fixed threshold with two derived levels, write the dead band between them in the doc and sweep every "never" claim. Test the edge level, not only the clear cases.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-claimed-comment-width-limit-needs-a-grep-because-dart-format-leaves-comments-alone]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `06745e8`, the second parent of the landed merge `4a375b6` (rung 2, same tree). Verify still present before acting: Grep `_confirmRoom` and `_sawSignal` in `lib/components/pages/quiet_room_practice/pronunciation_service.dart`, and `roomWindow` in `docs/japanese-lessons.md`.
