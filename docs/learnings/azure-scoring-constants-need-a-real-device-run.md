---
name: azure-scoring-constants-need-a-real-device-run
description: The dBFS floors (-40, -50), the room-relative listen rule, the recorder filters and the EnableMiscue boolean passed offline tests but were never observed live
metadata:
  type: project
  provenance: code-verified
  promoted: dev/2026-10-27-azure-pronunciation@phase-1
  keywords: [speechDbfs, silenceDbfs, speechCeilingDbfs, listenCap, EnableMiscue, auto-stop, backstop]
---

`speechDbfs` (-40) and `silenceDbfs` (-50) in `PronunciationService`
(`lib/components/pages/quiet_room_practice/pronunciation_service.dart`) are the quiet-room floors of
a rule that measures the room in each listen (#423). Steady noise counts as silence while it stays more
than `speechSilenceGapDb` (6) below `speechCeilingDbfs` (-20), so it no longer holds a listen to
`listenCap`. Louder steady noise is not silence, so a listen that heard speech still runs to
`listenCap`. At or above `speechCeilingDbfs` the noise counts as speech. `EnableMiscue` goes as a JSON
boolean (sent by `firebase/speech_functions/score.js`). The constants, the recorder filters
(`noiseSuppress`, `echoCancel` in `RecordPackageRecorder`, the Android
voice-recognition source) and `EnableMiscue` were never seen on a real device. The first real run on
phone and web is the check. The noisy-room phone check should also say whether the filter sends exact
zeros between words: a chunk of exact zeros carries no signal and does not measure the room.
