---
name: a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow
description: "A doc guard test with sed mutation arms keyed to line wraps failed on a reflow with no doc defect."
metadata:
  type: project
  keywords: [doc guard test, mutation arm, sed, line wrap, reflow, must_fail, false red, standards_fence_doc, mutation changed nothing]
  provenance: agent-unverified
  slug: a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow
  phase: 1
  tags: [standards-enforcement, doc-test, shell]
  created: 2026-12-25
---

`tool/standards_fence_doc.test.sh` guards the S1 fence paragraph and the S12 command in `docs/standards.md`.
It mutates a copy of the doc with `sed`, then checks the guard fails on each mutated copy.
Its first S1 arms started with `^` and paired a folder with ` (` on one line, so they depended on where the doc wrapped its lines.
A reflow of S1 would make a mutation change nothing, and the "mutation changed nothing" guard would fail the suite with no doc defect.
The main check joins the paragraph with `tr`, so only the mutation arms were fragile.

The polish task removed the line addresses from the four S1 arms.
Audit seats then raised two residuals:
- `s1_no_devices` still ended its pattern with a space after the code span, which is also a wrap point.
- With no line address, each arm edits every line of the doc, not only S1. That is harmless because the check reads only S1 and the S12 command, but a comment should say so, or a maintainer may re-add the address.

What to do next time:
- Write mutation arms as a substitution on one code span with no line anchor and no edge whitespace.
- Keep the "mutation changed nothing" guard. It fails loud, never silent.
- Say in a comment why the arms carry no address.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. Facts come from audit findings at auditSha 1a384a6c and 40ddfbc9. Whether the trailing-space residual was fixed by the terminal commit 3b8339d3 was not confirmed. Verify the file before acting.
