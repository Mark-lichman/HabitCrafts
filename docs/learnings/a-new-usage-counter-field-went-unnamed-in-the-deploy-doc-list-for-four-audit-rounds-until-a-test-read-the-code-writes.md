---
name: a-new-usage-counter-field-went-unnamed-in-the-deploy-doc-list-for-four-audit-rounds-until-a-test-read-the-code-writes
description: "The countChecks field in jp_usage was missing from the docs/deploy.md field list until a script test read the field names from the function code."
metadata:
  type: project
  keywords: [countChecks, jp_usage, usage fields, docs/deploy.md, usage_fields_doc.test.sh, tx.set usageRef, extractions, voices, crops, stale list, doc guard, MONTHLY_EXTRACTION_CAP]
  provenance: agent-unverified
  slug: a-new-usage-counter-field-went-unnamed-in-the-deploy-doc-list-for-four-audit-rounds-until-a-test-read-the-code-writes
  phase: 1
  tags: [pattern, docs, firebase, navigation-and-journeys]
  created: 2026-12-23
---

Task 20 added the count-only model call. It writes a new field, `countChecks`, to `users/{uid}/jp_usage/{yyyy-mm}` beside `extractions`.

`docs/deploy.md` lists the usage fields as a prose list. Task 20 edited the same file for the timeout bullet and left the list alone. Three separate audit rounds raised the same Minor at three different pins. The plan Files list did not name the sentence, so the finding was filed as absorb at phase close each time.

The fix came in the polish task. `tool/usage_fields_doc.test.sh` reads the field names from the function code and asserts each one is named in the bracketed list in `docs/deploy.md`. It also asserts `countChecks` is among the code fields.

Two limits, both noted by audit and accepted:
- It extracts a field only from the single-line form `tx.set(usageRef, { <field>:`. A `tx.update`, another ref name, or a second key in one object would not be seen.
- No CI step runs a `tool/*.test.sh` script, so it guards only when run by hand. The same limit holds for [[a-new-function-codebase-leaves-the-codebase-list-stale-in-the-runbook-ci-diagram-and-deploy-doc-so-pin-each-list-to-firebase-json]].

Two other restated lists stay unbound: the runbook sentence in `docs/runbooks/course-material-upload.md` and the comment above the `jp_usage` match in `firebase/firestore.rules`. Both are correct today.

Rule: when a task adds a field that code writes, grep every doc that lists such fields and name the task that owns each. Prefer a test that reads the code over a count in prose.

Security note from the same task: each counted extraction now makes two model calls, so the 20 a month cap allows up to 40 provider calls. The count call is 1:1 with a capped extraction, so spend stays bounded.

Grounding: rung 4. No worktree held the landed tip f639e4d. The `_refinery` worktree was read at f12c85e, the second parent of the land merge. `countChecks` in `docs/deploy.md` and `tool/usage_fields_doc.test.sh` were found there. Verify still present before acting.
