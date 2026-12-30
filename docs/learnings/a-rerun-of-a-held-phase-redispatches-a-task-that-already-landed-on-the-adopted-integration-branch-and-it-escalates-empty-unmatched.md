---
name: a-rerun-of-a-held-phase-redispatches-a-task-that-already-landed-on-the-adopted-integration-branch-and-it-escalates-empty-unmatched
description: On the phase 5 rerun, task 5.1 had no commits left, escalated at pin transfer, and held a phase whose work was all landed
metadata:
  type: project
  keywords: [rerun, held phase, adopted integration branch, empty-unmatched, pin transfer, recovered pre-merged, held:escalation, task 5.1, already merged, close by hand]
  provenance: agent-unverified
  slug: a-rerun-of-a-held-phase-redispatches-a-task-that-already-landed-on-the-adopted-integration-branch-and-it-escalates-empty-unmatched
  phase: 5
  tags: [war, pin-transfer, escalation, rerun, held-phase]
  created: 2026-12-29
---

The first run of phase 5 of plan two-trees-and-design-gaps held, and the operator reran it on the same integration branch.
In the rerun, task 5.1 (the Big tree and Little tree rename) was dispatched again. Its branch tip was already an ancestor of the integration tip.
The task had zero commits and an empty diff. The audit approved it, and its end state check for condition 19 passed at the final tip.
Pin transfer still refused it. The probe said `empty-unmatched`, and the engine escalated it. The phase ended as `held:escalation` with all work landed.

Seeds 1 and 3 were also already merged on the adopted branch. The engine closed them as `recovered:pre-merged`. Task 5.1 got no such verdict.
Hypothesis, not confirmed: the recovery path matched the seeded tasks but not a plan task whose branch had no commits. I did not read the engine code to check this.

This is the same mechanism as [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]]. The new cause is the rerun, not a stale plan.

Rule: before a rerun on an adopted integration branch, list which tasks are already ancestors of its tip.
Drop them from the rerun, or expect to close them by hand. Do not read `held:escalation` on a rerun as proof that code is missing.
First read each escalation probe. If it says the task tip is an ancestor of the integration tip, the work landed.

Resolution (phase 5, second rerun, run bb997728): the hypothesis held. The rerun again ended `held:escalation` only because it re-dispatched task 5.1, which had merged in the first run at 93668fd.
The Lead checked with git: `git merge-base --is-ancestor` showed the 5.1 tip inside integration tip 51b8ca2. Pin transfer refused 5.1 as `empty-unmatched`.
The manual land worked. This is the escalation-completion land recipe the Lead used:
1. Detach the `_refinery` worktree at origin/working (1f6ac63).
2. Run `git merge --no-ff 51b8ca2`. It made 8cd9379.
3. Run the full resolved gate on 8cd9379. It passed.
4. Run one `land-advance` (exit 0), then `sync-follower` (exit 0).
Origin then showed 8cd9379, then the learnings commit 212c031.
Rule add-on: when every escalation probe says "ancestor of the integration tip", do not fix code. Land the integration tip by hand with this recipe.
This resolution came from the Lead's git checks. I did not re-run them.

Evidence: the phase 5 audit log and the escalation detail. I did not read git state at the tip. The refinery worktree folder was gone and my working directory was a different branch.
