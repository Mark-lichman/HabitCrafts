---
name: a-doc-sentence-test-that-reads-a-widget-source-path-breaks-when-plan-3-deletes-it-and-the-sentence-says-more-than-the-code
description: "A doc test in core_skills_test reads the Home widget source that plan 3 deletes, and its pinned sentence says all core skills count own-sheet items."
metadata:
  type: project
  keywords: [core_skills_test, japanese-lessons.md, quiet_room_japanese_widget, plan 3, Home widget deletion, doc sentence guard, own-sheet items, Listening, Words, Grammar, loadCoreSkills, consumer list, p4-polish]
  provenance: code-verified
  slug: a-doc-sentence-test-that-reads-a-widget-source-path-breaks-when-plan-3-deletes-it-and-the-sentence-says-more-than-the-code
  phase: 4
  tags: [plan-3-recheck, docs, flutter, sheet-upload-and-extraction]
  created: 2026-12-20
---

The phase 4 polish task fixed a consumer list in `docs/japanese-lessons.md` and pinned it with a test in `test/core_skills_test.dart`. The test reads two widget sources with `File(...).readAsStringSync`, and asserts a fixed doc sentence.

Two durable points:
1. Plan 3 deletes the Home widget, `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`, per the Task 14 slice. When it does, the test throws on that read. Plan 3 must retarget the test and the doc sentence. Add this to the plan 3 recheck of Files. Task 14 of the next phase owns the test file and `all_goals_widget.dart`, so an edit to the pinned strings there goes red inside that task.
2. The pinned sentence reads "The core skills on Home and on All goals count them too (Listening counts a Mastered own-sheet item with a hear card)." The lead clause over-claims. `onWordSheet` and `onGrammarSheet` in `lib/components/pages/quiet_room_mastery/core_skills.dart` require `item.lesson != null`, and an own-sheet item has no lesson number, so only Listening counts it. The audit marked the fix absorb, but the doc and the test still carry the sentence at the landed tip. A fix must change both together.

Sibling consumer-list drift left for a sweep: the header of `lib/quiet_room/lessons/lesson_builder.dart` lists the readers of the merged catalog, and the audit asked to add the core skills (the last audit round only reflowed its width). `docs/architecture/01-system-context.md` shows no Azure voice render edge and no OpenRouter node for extraction, and no task owns the diagram.

Rule: a test that reads a doc sentence and a widget source ties two files to one fixed string. Name the files plan 3 deletes in its Files list, and write the sentence only as wide as the guard in the code.
Related: [[a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it]] and [[a-new-item-source-merged-into-the-shared-catalog-reaches-every-catalog-consumer-so-sweep-them-by-grep-not-by-the-slice]].

Grounding: rung 2. The `_refinery` worktree of this run sits on the phase 4 integration branch at e23b1fd, merged into the landed tip 129de18. Verify still present before acting: Grep `count them too` in `docs/japanese-lessons.md` (line 296) and `quiet_room_japanese_widget` in `test/core_skills_test.dart` (line 382).

> archived 2026-12-23: resolved — moved to archive
