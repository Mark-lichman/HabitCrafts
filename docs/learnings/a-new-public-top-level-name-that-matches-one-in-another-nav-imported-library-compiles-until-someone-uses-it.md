---
name: a-new-public-top-level-name-that-matches-one-in-another-nav-imported-library-compiles-until-someone-uses-it
description: A new public top-level function that shares a name with another library compiles until a file imports both and calls it
metadata:
  type: project
  keywords: [ambiguous import, duplicate public name, top-level function, nav.dart, whole-library import, openSkillsOf, openSkillsOfGoal, rename, name collision]
  provenance: agent-unverified
  slug: a-new-public-top-level-name-that-matches-one-in-another-nav-imported-library-compiles-until-someone-uses-it
  phase: 5
  tags: [dart, naming, gotcha, pattern]
  created: 2026-12-10
---

Pattern, not a live instance. Audit finding resolved in a fix round before land, recorded as pattern, not live instance.

`lib/flutter_flow/nav/nav.dart` imports many page libraries whole, with no `show` or prefix. Two libraries may then export the same public top-level name, and nothing breaks while no file calls it. The first file that imports both and calls the name gets an ambiguous-import compile error.
In phase 5 Task 14 a new `openSkillsOf(BigGoal, Iterable<SmallGoal>)` in the starter tree widget library matched an older `openSkillsOf(String, GoalSnapshot)` in the item detail widget library. Two audit seats caught it. The worker renamed the new one to `openSkillsOfGoal`.
The older name stayed, because a test names it and it predates the task.

Rule: before a new public top-level name goes into a file under `lib/`, Grep the name across `lib/`. If another library exports it, pick a distinct name for the new one. Do not rename the old one if a test names it.

Verify before acting: Grep `openSkillsOf` in `lib/quiet_room/goals/starter_tree_widget.dart` and `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` @ phase 5. The defect itself was not re-read as live, because the rename landed.
Related: [[a-deprecated-shim-keeps-old-consumers-compiling-while-they-read-the-old-meaning]].
