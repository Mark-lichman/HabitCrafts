---
name: a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow
description: "A doc guard test with sed mutation arms keyed to line wraps failed on a reflow with no doc defect, fixed in phase 2."
metadata:
  promoted: dev/2026-12-25-standards-enforcement@phase-1
  type: project
  keywords: [doc guard test, mutation arm, sed, line wrap, reflow, must_fail, false red, standards_fence_doc, mutation changed nothing, ambient env variable, SRC, module_map_placement, CRLF awk, unreached check_map branch, mutation case count]
  provenance: code-verified
  slug: a-doc-guard-test-whose-mutation-arms-anchor-on-the-docs-hard-line-wraps-fails-red-on-a-harmless-reflow
  phase: 2
  tags: [standards-enforcement, doc-test, shell]
  created: 2026-12-25
---

**RESOLVED (instance), kept as concept anchor.**

A doc guard test whose `sed` or `awk` mutation arms anchor on the doc's line wraps fails red on a harmless reflow: the mutation changes nothing, or deletes a line that moved. Write each arm as a substitution on one code span, with no line address and no edge whitespace. Map one test case to each early exit of the checked function.

Fixed where: `tool/standards_fence_doc.test.sh` (the `must_fail` helper takes its source as an optional fourth argument, plus the `s1_no_devices_reflowed` case) and `tool/module_map_placement.test.sh` (the limit-line arm is now a span substitution, a case covers the "no bullet limits custom_functions.dart" branch, and the awk strips CR).

Still open: the S1 arms in `tool/standards_fence_doc.test.sh` carry no line address, so each edits every line of the doc. That is harmless, since the check reads only S1 and the S12 command. No comment says why, so a maintainer may re-add an address.

**Why:** the main check joins the paragraph and ignores wraps, so only the mutation arms were fragile. The "mutation changed nothing" guard then fails the suite with no doc defect. A helper that read an ambient `SRC` variable let every arm pass with no test when `SRC` named a missing file.

**How to apply:**
- Write mutation arms as span substitutions with no line anchor. Keep the "mutation changed nothing" guard. It fails loud, never silent.
- Pass a test helper's inputs as arguments. Do not default them from a generic environment name such as `SRC`.
- Count the early exits of the checked function and map one case to each. A proof that says "each arm has a case" needs that count.
- Strip CR before comparing whole lines, since docs are CRLF in a Windows checkout.
- Say in a comment why the arms carry no address.
- Neither script runs in CI, so a red result shows up only at the WAR land gate. See [[an-enforced-by-line-can-name-a-shell-or-node-test-that-no-ci-job-runs-so-ci-stays-green-on-the-drift-it-promises-to-catch]].
