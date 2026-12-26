---
name: a-cached-voice-keyed-by-speaker-and-text-misses-when-the-try-that-says-the-line-carries-no-speaker
description: "A fill-the-key try carries no speaker, so its voice lookup missed the staff file until voiceLineOf read the speaker from the role-play try."
metadata:
  type: project
  keywords: [voiceLineOf, RoleAudio, role_audio, voices.js, staff voice, you voice, narrator, fillKey, rolePlay, speaker, cached voice miss, device speech fallback, _lineTry]
  provenance: code-verified
  slug: a-cached-voice-keyed-by-speaker-and-text-misses-when-the-try-that-says-the-line-carries-no-speaker
  phase: 4
  tags: [pattern, flutter, firebase, sheet-upload-and-extraction, partly-open]
  created: 2026-12-20
---

Phase 4 task 6 played the cached role voice of an example line in the lesson tries. `firebase/sheet_functions/voices.js` renders each example once, in the voice of its speaker, as `staff-<key>.mp3` or `you-<key>.mp3`. The app looks the file up by speaker and key.

The Major defect, found in audit and fixed in one round:
1. The builder adds a fill-the-key try for an example that holds a pattern key. It carries no speaker.
2. That try comes before the example's role-play try.
3. `voiceLineOf` returned the first try whose voice text matched, so a `staff` line took the fill-the-key match with speaker null.
4. The app then asked for `narrator-<key>.mp3`, which the server never renders. The lookup missed and the line played device speech, though the staff render was made and billed.
5. The role audio test fixture had `patterns: []`, so no test reached it.

The fix: for a fill-the-key or tiles match, `voiceLineOf` looks for the role-play try of the same item with the same printed sentence, and takes its speaker.

Still open at land (operator ask, rare): a `staff` line with fewer than two meaning choices gets no role-play try, because `_lineTry` returns early to avoid a free-tick pick. If a pattern blanks that line, the fill-the-key try is the only try, and `voiceLineOf` returns a narrator line. The lookup misses and device speech plays. The fork is to carry `speaker` on the fill-the-key try, which also changes its Play label from Narrator to Staff, or to keep device speech. The label reads Narrator on a fill-the-key try while a staff voice plays, a Nit tied to the same fork.

Rule: when a cache key holds a role, derive the role from the example, not from the try that happens to say it. Test the case where two tries share one voice text, with a pattern that blanks a speaker line. Assert the path of the file each button looks up.
Related: [[every-pick-source-needs-a-two-choice-minimum-because-a-one-choice-pick-earns-a-free-tick]].

Grounding: rung 2. The `_refinery` worktree of this run sits on the phase 4 integration branch at e23b1fd, merged into the landed tip 129de18. The defect itself was resolved in a fix round before land, so read it as a pattern. The open gap is live. Verify still present before acting: Grep `voiceLineOf` in `lib/quiet_room/lessons/lesson_tries.dart` (its speakerless fallback `return VoiceLine(text: text, line: text);`) and the `void _lineTry(` definition in `lib/quiet_room/lessons/lesson_builder.dart` (its early return `if (!you && choices.length < 2) return;`).
