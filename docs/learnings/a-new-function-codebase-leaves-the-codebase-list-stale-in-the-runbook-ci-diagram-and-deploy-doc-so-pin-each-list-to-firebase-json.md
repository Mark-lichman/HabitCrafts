---
name: a-new-function-codebase-leaves-the-codebase-list-stale-in-the-runbook-ci-diagram-and-deploy-doc-so-pin-each-list-to-firebase-json
description: "Adding sheet_functions left four docs and a CI loop naming three codebases until a test pinned each list to firebase.json."
metadata:
  type: project
  keywords: [firebase.json, codebases, sheet_functions, speech_functions, runbook step 9, ci.yml install loop, system context diagram, deploy.md, npm install ignore-scripts, stale count, course_history_runbook_test]
  provenance: agent-unverified
  slug: a-new-function-codebase-leaves-the-codebase-list-stale-in-the-runbook-ci-diagram-and-deploy-doc-so-pin-each-list-to-firebase-json
  phase: 1
  tags: [pattern, docs, firebase, sheet-upload-and-extraction]
  created: 2026-12-19
---

Task 2 added a fourth codebase to `firebase/firebase.json`. No plan task owned these places that name the codebases, so each audit round found them stale:
- `docs/runbooks/course-material-history.md` step 9, the npm install list before the rules tests.
- `docs/architecture/01-system-context.md`, the function node label.
- `docs/deploy.md`, which says three codebases and that an unnamed deploy gets all three. Task 8 owns it.
- The `.github/workflows/ci.yml` install loop, which the Functions emulator needs for every codebase in `firebase.json`.
The gate command in the WAR prompt also restates the list, and it lives outside the repo, so no test binds it.

Late fix p1-latefix-4 fixed the runbook and the diagram and added a "function codebase lists" test group to `test/course_history_runbook_test.dart`. The group pins the runbook, the CI loop and the diagram to `firebase.json`. It counts only installs that carry `--ignore-scripts`.
Late fix p1-latefix-3 added `tool/deploy_doc_codebases.test.sh` for `docs/deploy.md`. No CI step runs a `tool/*.test.sh` script, so it guards only when run by hand.

Rule: when a plan adds a function codebase, list every doc, loop and diagram that names the codebases, and give each an owner. Prefer a test that reads `firebase.json` over a count in prose. Drop snapshot counts such as "three codebases".
Also open: the diagram shows no edge from Cloud Functions to the extraction model provider, only the Azure Speech edge.

Related: [[rules-test-ci-job-installs-function-codebases-without-lockfile-or-token-limits]], [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Grounding: rung 4. The reaped worktrees and the cwd checkout (branch exp/extraction-lab) could not be read at the landed tip. Facts come from pinned audits at 2900236 and e06fda9. Verify before acting: Grep `function codebase lists` in `test/course_history_runbook_test.dart`.
