---
name: deleting-the-japanese-home-left-core-skills-panel-with-only-a-test-caller-because-the-plan-named-a-today-file-that-never-loaded-them
description: "The home deletion left CoreSkillsPanel and discussLinkLabel with no lib caller, and the plan named a Today file that does not exist."
metadata:
  type: project
  keywords: [core skills, CoreSkillsPanel, loadCoreSkills, discussLinkLabel, dead code, home deleted, plan mismatch, all goals]
  provenance: code-verified
  slug: deleting-the-japanese-home-left-core-skills-panel-with-only-a-test-caller-because-the-plan-named-a-today-file-that-never-loaded-them
  phase: 4
  tags: [plan-mismatch, dead-code, navigation-and-journeys]
  created: 2026-12-23
---

**Plan mismatch.** Phase 4 Task 3 said to point the Home reader in `test/core_skills_test.dart` at "the file that now loads the core skills on Today". No such file existed at the phase base. Only the deleted home and `lib/quiet_room/goals/all_goals_widget.dart` called `loadCoreSkills`, and no plan task adds it to Today. The worker dropped the Home reader, kept All goals as the one reader, and added a guard that `quiet_room_today_widget.dart` and `tonight_card.dart` hold no `loadCoreSkills`. The red team row allowed "or drop that entry". This kept the intent (delete the home, add no feature). Two auditors judged it faithful.

**What the deletion left behind.**
- `CoreSkillsPanel` in `lib/components/pages/quiet_room_mastery/core_skills.dart` has no lib caller. Only `test/core_skills_test.dart` pumps it. The plan does not say to delete it.
- `discussLinkLabel` in `lib/components/pages/quiet_room_mastery/discuss_list_widget.dart` has no lib caller. Only `test/discuss_test.dart` reads it. The plan's Task 9 (Today gains the Discuss count) is the planned consumer, so the gap is temporary.
- The home's kept rate, mastered count and study nights lines have no reader now. The signed-in Today never showed them.

**Rule.** Before a delete-the-screen task, grep each helper the screen alone called. Then either assign a consumer, or name the orphan in the plan so an auditor does not raise it each round. When a slice says "point X at the file that now does Y", check that file exists at the base. See [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]] for the same shape.

Locate cue: verify still present before acting. At phase 4 a grep of `lib` for `CoreSkillsPanel` finds only its own definition and a comment in `core_skills.dart`. A grep for `discussLinkLabel` finds only its definition. Re-run both before deleting, because Task 9 may have added a caller.

Grounding: read from the `_refinery` worktree of this run (tip f06c116, second parent of landed merge 148cf2d).
