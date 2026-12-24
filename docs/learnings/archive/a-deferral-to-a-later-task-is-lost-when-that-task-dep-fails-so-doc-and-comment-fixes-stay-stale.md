---
name: a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale
description: Task 29 left stale login comments for Task 22, and Task 22 never ran because its deps failed
metadata:
  type: project
  keywords: [deferred comments, Task 22, dep-failed, phaseClose, signed-out start screen, nav.dart, quiet_room_japanese_widget.dart, docs/japanese-lessons.md, login start screen, stale doc]
  provenance: code-verified
  slug: a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale
  phase: 6
  tags: [doc-cascade, deferral, held-phase, cascading-impact]
  created: 2026-12-05
---

Task 29 made the login the signed-out start screen. It left comments and docs that name the old rule, on purpose, because Task 22 owns those files and depends on Task 29. A pin-transfer conflict was the stated reason. The audits accepted the deferral as lawful.
Task 22 depends on Tasks 21 and 31. Task 28 escalated, so Tasks 20 and 21 became `dep-failed`, and Task 31 failed its gate. Task 22 never ran, and the phase held.

Still stale at the landed tip:
- `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart` line 3 says "Japanese study, no login". Lines 26 and 465 say `nav.dart` serves the signed-out home.
- `docs/japanese-lessons.md` line 59 says "the app opens on Japanese study when signed out". Nearby lines 80-81 and 93 say the same.
- The `phaseClose: true` absorb items (test plan COURSE define, stale "shipped" comments in `test/grammar_answer_test.dart` and `test/support/synthetic_learner.dart`) also wait for a sweep that did not run.

Rules:
- Before accepting a deferral to a later task, check that task's dependency chain. If that chain can fail, put a cheap one-line fix in the current task, or record the stale lines in the hold report for the operator.
- A held phase carries its deferred fixes to the operator by hand. List them at hold time.
- Doc claims about the start screen are pinned by no test, so nothing catches them.

Phase 6 rerun (landed tip `af7da29`): Tasks 28, 31, 20 and 21 landed, so the dependency chain held. Task 22 then ran and still did not land. Pin transfer escalated it with a tree mismatch after an ace commit (see [[a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents]]). The deferral was lost a second way.
Still stale at the tip, found as quoted: `docs/japanese-lessons.md` line 72 ("No login: the app opens on Japanese study when signed out") and line 106 ("serves the Japanese home at `/` and `/homePage` only signed out"). `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart` line 3 ("no login") and line 465.
- Line 106 is pinned word for word by `test/quiet_room_today_links_test.dart` (lines 161-171). A doc fix and the test pin must change in one commit. That test sat outside every ace's file list, so four audits raised it and none could absorb it.
- When a doc sentence is pinned by a test, name the test in the task's Files list. Otherwise the fix is unreachable.

Phase 6 second rerun (landed tip `4d9f9f9`): Task 22 landed this time. The doc rewrite fixed `docs/japanese-lessons.md` line 72 and the "no login" lines in `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`. Both greps now find nothing.
- One deferral was still lost. Line 106 of `docs/japanese-lessons.md` still says "`nav.dart` serves the Japanese home at `/` and `/homePage` only signed out". That is false since Task 29: `nav.dart` opens Today there when signed in.
- `test/quiet_room_today_links_test.dart` (lines 160-171) still pins that sentence, so the test passes while it protects the stale text. The header of `lib/components/pages/quiet_room_today/quiet_room_today_widget.dart` (line 27) repeats it.
- Three audits marked it `absorb` with `phaseClose: true`, and the fix rounds never took it. The phase then held on Task 33, so no phase-close sweep ran. The operator must change the doc, the test pin and the header comment in one commit.
- Rule: a `phaseClose` finding is a deferral to a sweep. If the phase can hold, list it in the hold report like any other deferral.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[signed-in-today-screen-needs-its-own-copy-of-every-japanese-home-quiet-link]], [[replay-report-reads-the-made-up-course-without-a-course-define-so-a-real-export-run-reports-zero-items]].

Grounding: read at the `_refinery` worktree whose branch ref equals the landed tip 4ba73de (rung 2). The three widget lines and `docs/japanese-lessons.md` line 59 were found as quoted. Verify still present before acting: Grep `no login` in `lib/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart`.

> archived 2026-12-23: resolved — moved to archive
