---
name: a-history-rewrite-runbook-must-save-ignored-files-push-a-restore-by-url-and-pin-the-full-rewrite-command-in-its-order-test
description: "Four gaps found in the course history rewrite runbook, fixed before land, apply to any filter-repo runbook"
metadata:
  type: project
  keywords: [git filter-repo, history rewrite, runbook, mirror clone, force push, git status --ignored, gh pr create, order test, backup restore, course-material-history]
  provenance: code-verified
  slug: a-history-rewrite-runbook-must-save-ignored-files-push-a-restore-by-url-and-pin-the-full-rewrite-command-in-its-order-test
  phase: 6
  tags: [runbook, git, docs-test, operator-step]
  created: 2026-12-06
---

Task 21 wrote `docs/runbooks/course-material-history.md` and `test/course_history_runbook_test.dart`. The audit found four gaps. The fix rounds closed them. All four read right at the landed tip `af7da29`.

- **Ignored files.** `git status --short` does not list git-ignored files. The runbook deletes the old checkout in the last step. Step 2 now runs `git status --short --ignored`, so env files, keystores and service-account JSON get saved first.
- **Restore from a mirror backup.** The backup comes from `git clone --mirror`. The audit believed a push through the name `origin` then takes mirror semantics (reasoned from git's clone code, not run). The restore bullet now pushes to the repo URL. Treat the failure mode as unconfirmed.
- **Pull requests.** A rewritten branch leaves each open pull request on the old commits. The runbook closes and re-creates them. Record title, body, base and head from `gh pr view` first, because the only checkout at that step is a bare mirror whose HEAD is the default branch.
- **Order test needle.** The test finds a step by a text needle. The needle `git filter-repo ` also matches the install check `git filter-repo --version`, so a "rewrite before push" assertion pinned the wrong step. The test now matches the full command inside backticks and asserts it differs from the version-check step.

Rules:
- Name a destructive step by its full command in an order test, never by a prefix.
- A runbook that deletes a checkout must say what lives outside git in it.
- The plan said "same steps as the 10/26 password removal", and no record of that run exists in the repo. The worker wrote standard filter-repo steps. The operator should compare them with what was done then before running.

Related: [[a-test-that-reads-a-doc-section-by-heading-breaks-when-the-doc-rewrite-task-renames-it]].

Grounding: read at the `_refinery` worktree whose branch HEAD is the landed tip (rung 2). Verify still present before acting: Grep `--ignored` in `docs/runbooks/course-material-history.md` and `_filterRepoCommand` in `test/course_history_runbook_test.dart`.
