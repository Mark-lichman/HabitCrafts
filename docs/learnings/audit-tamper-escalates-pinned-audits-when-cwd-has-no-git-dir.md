---
name: audit-tamper-escalates-pinned-audits-when-cwd-has-no-git-dir
description: A WAR run launched from a non-git cwd escalated both tasks on AUDIT-TAMPER although every audit pin resolved clean
metadata:
  promoted: dev/2026-11-19-jp-web-sync@phase-1
  type: project
  keywords: [AUDIT-TAMPER recurrence, gate-evidence escalate, unverifiable fingerprint, git common dir, escalate, held:escalation, cwd, audit-tree-fingerprint, detached worktree, Lead launch cwd, audit-pin resolved]
  provenance: agent-unverified
  slug: audit-tamper-escalates-pinned-audits-when-cwd-has-no-git-dir
  phase: 1
  tags: [war, escalation, launch-cwd]
  created: 2026-11-19
---

Rule: a WAR Lead session must launch with its cwd inside a worktree (or checkout) of the target repo.
If every seat escalates with "AUDIT-TAMPER: unverifiable fingerprint (no git common dir from cwd ...)", check the Lead cwd first. It is a launch fault, not a code fault.

Cause: `hooks/audit-tree-fingerprint.sh` cannot resolve `$MAIN` when the cwd is not in a git repo, so it sets that AUDIT-TAMPER reason. The hook still does this in plugin 0.21.47.
Fix that worked: `git worktree add --detach` of the target repo under the session scratchpad, move the session cwd there, and relaunch. After that no seat escalated AUDIT-TAMPER.

Pattern seen four times (jp-web-sync phases 1 and 3, learning-mastery-build phase 0, sheet-upload-and-extraction phase 1). Each time the task first returned `audit-pin:resolved` with a clean pin, then `escalate` on every seat with zero fix rounds. Gate-evidence and integrated-tip seats escalated the same way. The phase held `held:escalation` with no code defect behind the hold. Each time the named cwd was a non-git folder (home, a scratch folder, Desktop), and the fix was not applied before the run.

How to apply: do not read the AUDIT-TAMPER escalate as a verdict on the code. Read the earlier pinned verdicts instead; they stay usable while the phase is held. Real findings from those pinned passes: [[sign-out-last-sync-must-pass-the-same-owner-guard-as-every-sync-path]] and [[an-extraction-function-must-count-usage-after-it-checks-the-file-and-clean-up-its-result-when-the-material-is-gone]].

Grounding tip for servitors: in this repo the checkout's `.git` is a gitlink file, so read it and list worktree entries under the main repo it names. Match a task worktree by its `HEAD` branch (`war/<slug>/<task>`), not by the gitdir path. Task code may live only on the task branch while the integration branch holds none.

Related: [[recovery-relaunch-can-hold-on-pin-transfer-finish-by-hand]] covers finishing a `held:escalation` phase by hand.
