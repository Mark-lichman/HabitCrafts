---
name: docs-name-three-lesson-constants-that-tasks-4-7-and-9-must-define-with-exactly-those-names
description: Phase 0 docs name three constants that no later plan slice binds, so a task may spell them another way
metadata:
  type: project
  keywords: [kLessonTargetMinutes, kRecentLessonDays, kWideLayoutBreakpoint, constants table, docs before code, plan 2026-12-16, Task 4, Task 7, Task 9, name drift, GLOSSARY]
  provenance: code-verified
  slug: docs-name-three-lesson-constants-that-tasks-4-7-and-9-must-define-with-exactly-those-names
  phase: 0
  tags: [docs, plan-mismatch, sibling-task, cross-phase]
  created: 2026-12-16
---

Phase 0 Task 2 chose three constant names and wrote them into the docs before any code existed:
- `kLessonTargetMinutes`, for Task 4, in `lib/quiet_room/lessons/lesson_builder.dart`.
- `kRecentLessonDays`, for Task 7, in `lib/quiet_room/lessons/daily_choosing.dart`.
- `kWideLayoutBreakpoint`, for Task 9, in `lib/quiet_room/tree/session_layout.dart`.

The pathways doc, the design doc and the glossary name them. The plan slices for Tasks 4, 7 and 9 name no constant, so nothing binds the spelling.
At the landed tip none of the three exists in `lib`. The pathways doc says they "arrive with" the plan, which is honest at that tip.
If a later task picks another name or another file, the docs point at a constant that does not exist. The NO-RULE-NUMBERS check cannot catch it.

Rule: when Tasks 4, 7 and 9 land, Grep `lib` for each name and the file named in the constants table. Fix the docs or the code in the same task.
A phase-close sweep should confirm all three resolve at the integrated tip.
Related: [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]].

Grounding: read on the `_refinery` worktree for this run, HEAD equal to the landed tip 46c3fb5 (rung 2). Docs rows found in `docs/learning-and-mastery-pathways.md` lines 23 to 25. The names are absent in `lib` at phase 0, which is expected. Verify before acting.

> archived 2026-12-23: resolved — moved to archive
