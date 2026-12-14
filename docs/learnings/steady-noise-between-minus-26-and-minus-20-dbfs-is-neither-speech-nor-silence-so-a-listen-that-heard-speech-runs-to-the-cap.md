---
name: steady-noise-between-minus-26-and-minus-20-dbfs-is-neither-speech-nor-silence-so-a-listen-that-heard-speech-runs-to-the-cap
description: "The room-relative listen rule leaves a dead band of steady noise that never ends a listen, and three claims still say it is never speech."
metadata:
  type: project
  keywords: [pronunciation listen, speechLevelFor, silenceLevelFor, speechCeilingDbfs, speechSilenceGapDb, listenCap, room level, dead band, steady noise, never speech, 423, say-it auto-stop]
  provenance: code-verified
  slug: steady-noise-between-minus-26-and-minus-20-dbfs-is-neither-speech-nor-silence-so-a-listen-that-heard-speech-runs-to-the-cap
  phase: 4
  tags: [pronunciation, audio, gotcha, stale-comment, onboarding]
  created: 2026-12-13
---

Task 21 (#423) made each listen measure its room and set the speech and silence levels from it.
In `lib/components/pages/quiet_room_practice/pronunciation_service.dart`, `speechLevelFor(room)` is room + 12 dB, clamped to -40 through -20 (`speechCeilingDbfs`).
`silenceLevelFor(room)` is the smaller of max(-50, room + 4) and `speechLevelFor(room) - 6` (`speechSilenceGapDb`).

Three bands follow for steady noise at level R in a loud room.
R below -26 dBFS is silence, so a listen that heard speech ends. R at or above -20 counts as speech.
R from -26 up to -20 is neither, so a listen that heard speech runs to `listenCap` (20 s), and the Stop button is the only exit.
The late-fix pass and the audit seats both named this band. The lesson `azure-scoring-constants-need-a-real-device-run` now states it. The plan slice said "noise below -20 no longer holds a listen", which is looser than the code.
The code is the truth here. No one has seen the band on a real device.

Stale claims left at the landed tip, found by Grep for "never speech":
- `docs/japanese-lessons.md` line 202: "steady background noise is never speech".
- The header comment at the top of `pronunciation_service.dart`, and the doc on the `_Listen` class: "steady noise is never speech and noise after speech is silence".
Both are false at or above -20 dBFS, and the second half is false in the -26 to -20 band.
The polish pass swept the goal-tree and `plusOneLines` comments and missed these.

Second limit, parked as an ask for the noisy-room phone check. The room level is the 20th percentile of the signal chunks so far and only falls. With five chunks or fewer it is the quietest chunk.
One low opening chunk (a microphone ramp, for example) can latch the room low for the whole listen. Steady noise then counts as speech and the listen runs to the cap.
The fix has a trade-off: skipping the quietest chunk breaks the test where a gap between words inside the window sets the room.

Rule: when a rule replaces a fixed threshold with two derived levels, write the dead band between them in the doc and sweep every "never" claim. Test the edge level, not only the clear cases.
Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-claimed-comment-width-limit-needs-a-grep-because-dart-format-leaves-comments-alone]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `4b6f24b`, the second parent of the landed merge `503b475` (rung 2). Verify still present before acting: Grep `silenceLevelFor` and "never speech" in `lib/components/pages/quiet_room_practice/pronunciation_service.dart` and `docs/japanese-lessons.md`.
