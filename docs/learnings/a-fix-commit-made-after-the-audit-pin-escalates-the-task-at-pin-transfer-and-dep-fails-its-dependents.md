---
name: a-fix-commit-made-after-the-audit-pin-escalates-the-task-at-pin-transfer-and-dep-fails-its-dependents
description: "Hypothesis: a commit after the audited pin changes the tree, so pin transfer escalates and dependent tasks fail."
metadata:
  type: project
  keywords: [pin transfer, tree-mismatch, escalate, dep-failed, absorb, ace charge, audited pin, held land, approved tree, tip probe, false alarm, manual land]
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

Related: [[ace-commits-after-the-audited-pin-stay-out-of-a-manual-land]], [[recovery-relaunch-can-hold-on-pin-transfer-finish-by-hand]].
