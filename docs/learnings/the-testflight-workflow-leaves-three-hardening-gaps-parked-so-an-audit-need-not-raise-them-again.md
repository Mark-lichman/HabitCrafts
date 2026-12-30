---
name: the-testflight-workflow-leaves-three-hardening-gaps-parked-so-an-audit-need-not-raise-them-again
description: "Three TestFlight workflow hardening gaps were audited and parked, so they are known and not new findings."
metadata:
  type: project
  keywords: [testflight, ios-testflight.yml, pyjwt, requests, transitive packages, github environment, repository secrets, RUNNER_TEMP, hardening]
  provenance: code-verified
  slug: the-testflight-workflow-leaves-three-hardening-gaps-parked-so-an-audit-need-not-raise-them-again
  phase: 1
  tags: [ios, testflight, ci, security]
  created: 2026-12-28
---

Three gaps in the TestFlight workflow were raised by the security seat in phase 1 and ruled Nit, disposition note. They are accepted for now.

1. The version-pick step installs `pyjwt[crypto]` and `requests` pinned by version only. Their transitive packages resolve unpinned and unhashed while the API key file is on disk. A `--require-hashes` file would close it.
2. The signing secrets are repository secrets, not secrets of a GitHub Environment limited to main. A writer can read a repository secret from a workflow pushed on any branch. The repo has no `environment:` precedent and one writer.
3. If a step fails before its `rm`, the decoded `.p12`, profile and plist stay in `RUNNER_TEMP`. The runner is hosted and discarded after the job, so nothing later reads them.

What already holds: the job runs only from main, the checkout sets `persist-credentials: false`, permissions are `contents: read`, and secrets reach steps through `env` only.

Rule: an audit of this workflow can cite these three as known. Raise one again only if the runner, the secret scope or the trigger changes.

Locate: `.github/workflows/ios-testflight.yml` (the pip install line, the cleanup step). Verify still present before acting. Read at the phase 1 refinery worktree, integration tip cf227f4.
