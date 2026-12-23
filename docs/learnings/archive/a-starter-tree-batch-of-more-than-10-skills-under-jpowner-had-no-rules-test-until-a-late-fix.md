---
name: a-starter-tree-batch-of-more-than-10-skills-under-jpowner-had-no-rules-test-until-a-late-fix
description: Saving a starter tree is the first multi-document batch under jpOwner, and only an emulator test can show it passes past 10 writes
metadata:
  type: project
  keywords: [writeBatch, WriteBatch, jpOwner, exists, access call limit, 20 calls, rules emulator, goals_rules.test.js, saveSmallGoals, starter tree save, permission-denied, FakeFirebaseFirestore]
  provenance: agent-unverified
  slug: a-starter-tree-batch-of-more-than-10-skills-under-jpowner-had-no-rules-test-until-a-late-fix
  phase: 3
  tags: [starter-tree, firestore-rules, batch, testing]
  created: 2026-12-10
---

`GoalStore.saveSmallGoals` writes every kept skill of a starter tree in one `WriteBatch`, for the all-or-none save of decision D2.
Each write under `users/{uid}/jp_goals` runs `jpOwner`, which calls `exists()` twice.
Firebase documents a cap of 20 access calls per batched write and says only some repeated calls are cached.
A batch of 11 or more skills could fail with `permission-denied` if the backend does not cache them.
Templates can propose more than 10 skills: Everyday talk reads lessons 1 to 25 and Pass an exam reads lessons 26 to 50.

Why no test caught it: the screen tests use `FakeFirebaseFirestore`, which runs no rules.
The rules tests in `firebase/rules-tests/goals_rules.test.js` had never batched.
The audit could not confirm either outcome by reading, so it stayed Minor with this rule: if the emulator rejects the batch, stop and ask the operator. The choices are to split the batch, which breaks all-or-none, or to change the rule.
Late fix `p3-latefix-1` added a 25-document batch test to that file. The land gate (rules emulator included) exited 0 after it.

Rule: when a save path first uses a batch under a rule that calls `exists()` or `get()`, add an emulator test at the largest size the product can produce. A fake-store screen test cannot show it.

Plan note: the Task 8 file list omitted `lib/quiet_room/goals/goal_store.dart`, yet one batch needs the store's private collection reference. Task 8 added `saveSmallGoals` there and shared `_smallDoc` and `_smallData` with `saveSmallGoal`. List the store file when a slice asks for a batch.

Hypothesis label: I did not read the late-fix test or its assertion, so I do not know whether it proves success at 25 or only guards it. The emulator may differ from production on cached access calls.
Provenance note: no worktree sat at the landed tip. Rungs 1 to 3 of landed-tip grounding failed (cwd HEAD was `exp/extraction-lab`, the `_refinery` worktree was reaped, the ref `integration/starter-tree/phase-3` has no live worktree). Facts come from pinned audit verdicts. Verify before acting: Grep `saveSmallGoals` in `lib/quiet_room/goals/goal_store.dart` and `writeBatch` in `firebase/rules-tests/goals_rules.test.js`.
Related: [[jpowner-gate-leaves-a-recreate-users-profile-window-after-account-delete]].

> archived 2026-12-23: resolved — moved to archive
