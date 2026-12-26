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

**Rule.** Before a delete-the-screen task, grep each helper that only the screen called. Then assign a consumer, or name the orphan in the plan so an auditor does not raise it each round.
When a slice says "point X at the file that now does Y", check that the file exists at the base.
A helper marked "waits for a later task" needs that task's slice to name it. Otherwise the later task builds its own and the helper stays dead.
See [[a-plan-slice-that-names-controls-from-an-earlier-task-must-check-that-task-ships-them-or-the-later-task-builds-its-own]] for the same shape.

**Instance.** Navigation phase 4 deleted the Japanese home. Task 3 said to point the Home reader in `test/core_skills_test.dart` at "the file that now loads the core skills on Today", but no such file existed. The worker kept `lib/quiet_room/goals/all_goals_widget.dart` as the one `loadCoreSkills` reader, which auditors judged faithful.
`discussLinkLabel` waited for Task 9, but Task 9 wrote its own `discussCountLabel` in `tonight_card.dart`. A fix round in phase 7 deleted the old helper.

**Still open.** `CoreSkillsPanel` in `lib/components/pages/quiet_room_mastery/core_skills.dart` has no lib caller. Only `test/core_skills_test.dart` pumps it, and no plan says to delete it. Grep `CoreSkillsPanel` in `lib` again before deleting it.
