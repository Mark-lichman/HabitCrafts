---
name: a-lesson-say-try-logs-got-it-as-a-clear-self-graded-answer-so-it-earns-a-say-tick-with-no-speech-check
description: "A lesson say try and a you role-play line earn a Say tick when the learner taps Got it, and the operator has not ruled on it."
metadata:
  type: project
  keywords: [say try, Got it, sayCard, selfGraded, Grade.clear, Grade.self, Say tick, speech scoring, open ruling, role-play you line, isSelfGraded, plan 2]
  provenance: code-verified
  slug: a-lesson-say-try-logs-got-it-as-a-clear-self-graded-answer-so-it-earns-a-say-tick-with-no-speech-check
  phase: 2
  tags: [open-ruling, behavior, lessons-and-learning-tree]
  created: 2026-12-17
---

Task 8 logs a lesson say try with template `sayCard`, `selfGraded` true and `Grade.clear` when the learner taps Got it. `creditOf` then returns earned, so the first-run answer earns a Say tick.

The pathways doc says Speech recognition scores the Say format. The existing say card turns an unverified Got it into `Grade.self`, which earns nothing. Four audit seats raised it. The plan slice and D17 do not rule on it. The worker chose to keep it as an in-band call.

Open ruling at land, sent to the operator:
- Keep it: Got it earns the Say tick on self-report until plan 2 scores speech.
- Change it: log `Grade.self` so a lesson say try earns no tick until speech scoring joins.

A test pins the current behavior: "a your-line role-play is said and graded with the You voice".

Verify still present before acting: Grep `isSelfGraded` in `lib/quiet_room/lessons/lesson_tries.dart` and the grade line in `lib/quiet_room/lessons/lesson_session_widget.dart` (found at phase 2, landed tip 5933caa).

> archived 2026-12-23: resolved — moved to archive
