# Red team: Design update (docs/plans/2026-12-06-design-update.md)

- **Verdict:** ADJUDICATED
**Rounds:** 1
- **Run:** wf_88198850-854, 8 probes (2 executed, 6 analyzed), all on target, none dropped. Escape guard exit 0.
- **Artifact kind:** impl-plan

## Findings and resolutions

| Finding | Resolution |
|---|---|
| Tasks 6, 8, 9, 11 and 12 rely on earlier tasks with no `deps` edge | Adjudicated: those tasks sit in later phases, and phases land in order. Notes now state that a `deps` edge orders tasks inside one phase only. |
| Same files edited by several tasks | Adjudicated: the shared files sit in different phases. No two tasks in one phase share a file. |
| Purpose half ("every right answer feels like progress") has no task | Operator ruling 2026-12-07: keep the words, credit #319, and carry the marks to the item page, goal screens and session end. |
| End state 5 was a judged backstop that a command can check | Split: End state 5 is now a `check:` over the Phase 2 tests, and the new End state 9 keeps the phone look as backstop row 1. |
| Task 13 drops the session date line but did not list `test/session_widget_test.dart` | Added to Task 13's Files and Done when. |
| Topic, lesson and topics rows still show "Next review: <date>" | Operator ruling 2026-12-07: Task 5 also changes `nextReviewLine` and its two tests. The debug study record keeps its dates. |
| Study record target unnamed | Task 1 names `/quietRoomStudyRecord`. |
| End state 7 said "every fill card", but cards with no grammar point show no cue | Narrowed to "every fill card whose item has a grammar point". |
| Task 14 had no End state, and the Build order omitted Tasks 14 and 15 | Added End state 10, and the Build order lists every task by phase. |

## Residual risk

- The font change restyles the old FlutterFlow pages too. The operator accepts it, and Notes record it.
- Task 7 adds Kanji and a "Next" line to `core_skills.dart` but keeps its counting rules.
- The backstop row 1 visual check depends on the operator reviewing the phone after each phase.
