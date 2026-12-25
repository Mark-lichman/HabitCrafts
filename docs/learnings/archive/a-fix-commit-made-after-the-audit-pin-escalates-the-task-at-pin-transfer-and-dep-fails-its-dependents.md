---
name: a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents
description: "Hypothesis: a commit after the audited pin changes the tree, so pin transfer escalates and dependent tasks fail."
metadata:
  promoted: dev/2026-12-07-design-update@phase-2
  type: project
  keywords: [pin transfer, tree-mismatch, escalate, dep-failed, absorb, ace charge, audited pin, held land, approved tree, tip probe, false alarm, manual land, end state unverified, held escalation]
  provenance: agent-unverified
  slug: a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents
  phase: 1
  tags: [war, pin-transfer, escalation]
  created: 2026-12-01
---

This is a hypothesis note. The root cause was not refuted by an inward pass.

Observed in phase 1, Task 3. The audit approved pin 65e5c9d with several "absorb" findings marked autoFixable.

The pin-transfer probe then saw a branch tip (31fdc5d) with a different tree from the approved tree. Its trailers carried `aceCharge 3:1`. The probe reported "branch tip carries content committed after approval" and escalated.

Task 4 (depends on 3) and Task 6 (depends on 3 and 4) then failed as dep-failed. The phase landed as `held:escalation` with the leave-Learning fold, the check scheduler and the daily lesson not landed.

Likely cause: the absorb fixes were committed after the audit pin and were never re-audited.

Evidence gap: the probe listed no changed files (count 0), so the exact post-approval diff was not seen. Check `git diff 65e5c9d 31fdc5d` before acting.

If a task carries "absorb" findings, expect a post-pin fix commit. Re-audit it, or land the audited pin and hand the fix to a later task, before dependents queue behind it.

Recurrence in phase 6, Task 22 (read from the audit log, not from git). The last audit approved pin 98e6a50 with absorb findings, and an ace commit 6204f00 followed. Pin transfer reported `tree-mismatch`. The approved tree (`b9fbc4e`) differed from the tip tree (`1be8372`), and the tip trailers carried `aceSubset 22:3`. The probe again listed no files (count 0). The phase landed `held:escalation` with Tasks 28, 31, 20 and 21 merged and Task 22 (the doc rewrite) not landed.
- Primary evidence: two trees differ, and an ace trailer sits on the tip. This matches phase 1. The root cause of the escalation rule itself is still not refuted, so this stays a hypothesis.
- The ace had scope only for its own file list. The stale doc sentence pinned by `test/quiet_room_today_links_test.dart` sat outside it, so the same finding came back in four audits. See [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]].
- Two phases show the same shape: approve with absorb findings, then an ace commit, then a tree mismatch. Plan for it when a task ends with absorb findings.

Second recurrence in phase 6, Task 33 (read from the audit log, not from git). The phase held again with Task 33 (the OPM model redraw) not landed. This time the audited pin was the branch tip, so the escalation may be a false alarm.
- Audit pin `0ce8b86` raised absorb findings. An ace commit `244a5aa` (trailer `aceCharge 33:1`) followed. A second audit then ran at pin `244a5aa` with `pinMismatch: false` and returned `approve`. The branch tip equals that audited pin.
- Pin transfer still reported `tree-mismatch` and escalated with "branch tip carries content committed after approval". The tip probe named the first pin's tree (`d4c6b0b`) as the approved tree. It listed four changed files: `docs/opm-lesson-extraction.drawio`, `docs/opm-lesson-extraction.gen.js`, `docs/opm-lesson-extraction.md`, `pipeline/jp/tests/test_opm_sync.py`. That closes the evidence gap noted above for this case.
- The pin-transfer record carried a different `approved_tree` (`abf551b`), which is the tree of the integration tip. Task 22 in the same phase had a re-audit at its last pin and passed with `git-verified`.
- Hypothesis, not refuted: the approved tree is taken from an earlier pin and is not refreshed by the second audit when the ace commit lands in a task with no fix round. Before an operator treats the tip as unaudited, compare the tip SHA with the last `headSha` in the audit log. If they match, land the tip by hand.

Resolution of phase 6 (operator ruling 2026-12-06, from the resolution input, not re-read from git).
- Run 2 held on Task 22 (ace commit 6204f00 over approved 98e6a50). Run 3 held the same way on Task 33 (ace commit 244a5aa over approved 0ce8b86). A relaunch tends to hold again on its last ace task, so do not expect a relaunch to clear this hold.
- The Lead read the 19-line fix and landed by hand: merged Task 33 into integration (c77ea86), land merge 9276130 on `dev/2026-11-30-learning-mastery`, full gate green, then the land-advance CAS push.
- The held phase skipped the phase-close sweep, so 22 stale-wording findings carried unfixed. They were filed as one issue (#318). Check that a held land files the carried findings, because nothing else will.
- Before the relaunch, the local task branches were merge-slot rebase copies with equal patch-ids. They were repointed to the origin tips, and the old run's worktrees were removed to free the branches.
- Provenance stays agent-unverified: the unaudited-commit claim for 244a5aa conflicts with the second audit at that pin noted above, and this pass did not resolve it.

Recurrence in design-update phase 2, Task 7 (read from the audit log, not re-read from git). The phase landed `held:escalation` with Tasks 6, 8, 9, 15 and 18 merged and Task 7 not landed.
- Audit pin `b7525c9` raised absorb findings. An ace commit `cdeb1ba` (trailer `aceCharge 7:1`) followed. The tip probe listed two changed files: `lib/components/pages/quiet_room_mastery/core_skills.dart` and `test/quest_log_test.dart`.
- A second audit at `cdeb1ba` returned `approve` with `pinMismatch: false`. Pin transfer still said `tree-mismatch`, with the tree of `b7525c9` as the approved tree. This is the same false-alarm shape as Task 33 above.
- Tasks 9, 15 and 18 of the same phase also had absorb findings and ace commits. They landed. The shape alone does not predict the hold.
- Cost: `test/quest_log_test.dart` exists only on the Task 7 branch. End state 5 names that file, so every gate-audit seat attested End state 5 as `unverified`. Grep at the landed tip `934fa09` finds no such file. See [[end-state-check-naming-a-later-phase-test-stays-unverified]] for the cross-phase form of the same gap.
- Before the operator relaunches, compare the branch tip with the last `headSha` in the audit log. If they match, land by hand.

Resolution in design-update phase 2 (read from the audit log of the relaunch, landed tip `ae7431d`). This relaunch cleared the hold, so "a relaunch holds again" is not a law.
- The relaunch adopted the integration branch. Tasks 6, 8, 9, 15 and 18 returned `recovered:pre-merged` with no findings. Task 7 ran its audits again.
- Pin transfer for Task 7 returned `git-verified` and `transferred`. The branch rebased onto the moved base `934fa09` as three commits, and the tip became `f430770`. The patch id (`c6f5a717`) was the same before and after the rebase.
- The rebased tip is a new sha, so the engine ran a fresh audit round at `f430770`. It rated the unstudied-arm finding Minor `absorb`, and a late-fix task (`p2-latefix-2`) took it before the merge.
- The worker report still named `cdeb1ba` as its tip. A plan-faithfulness seat noted that git showed the rebased `f430770`, and the diff of the three task files between the two was empty. Git rules over the worker report.
- End state 5 then attested `met` at the merge tip, because `test/quest_log_test.dart` was on the branch. The earlier `unverified` was an effect of the hold, not of the test.
- Likely cause of the different outcome: the first run's tree mismatch came from the ace commit with a stale base, and the relaunch rebased onto the new base and re-audited the rebased tip. This is a hypothesis from the audit log and not an evidence-trail diagnosis.

Recurrence in onboarding phase 3, Task 7 (read from the audit log, not re-read from git). This one has no absorb finding and no ace commit, so it weakens the "ace commit" cause above.
- The audits at pin `24b6483` ended `approve` with 0 fix rounds. The only finding was a Nit note. The task branch held two commits (`98cdc3b`, `24b6483`), both `+` in the cherry list.
- Pin transfer returned `tree-mismatch` and escalated with "branch tip carries content committed after approval". Its own record showed `head_sha`, `source_sha` and `content_sha` all equal to `24b6483`. The patch id and content id were equal before and after the rebase. The rebase was a no-op. The record's `approved_tree` (`e9b8e85`) differed from `content_tree` and `head_tree` (`2e3be2f`).
- So the tip equaled the audited pin and the trees still differed. Hypothesis, not refuted: the approved tree is taken from an earlier tip of the task branch, for example one that existed before the recovery relaunch. This pass could not read git.
- Effects: Task 9 (`deps: [7]`) returned `dep-failed`. The phase landed `held:escalation` with Tasks 6, 8, seed-1 and 18 merged. End state 3 named `test/course_starter_test.dart` and `test/materials_test.dart`, which exist only on the Task 7 branch, so flutter reported "Does not exist" and both gate-audit seats attested it `unverified` and not unmet.
- Tasks 6, 8 and seed-1 came back `recovered:pre-merged` on the adopted integration branch. Task 18 merged normally in the same run, so the hold hit only the dependency chain of Task 7.
- Before the operator relaunches, compare the branch tip with the last `headSha` in the audit log. Here they match, so land by hand after the full gate.

Related: [[ace-commits-after-the-audited-pin-stay-out-of-a-manual-land]], [[recovery-relaunch-can-hold-on-pin-transfer-finish-by-hand]].

merged into [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]]

> archived 2026-12-25: resolved — moved to archive
