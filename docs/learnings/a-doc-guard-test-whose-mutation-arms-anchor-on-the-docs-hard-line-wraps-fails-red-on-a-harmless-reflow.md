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

`tool/standards_fence_doc.test.sh` guards the S1 fence paragraph and the S12 command in `docs/standards.md`.
It mutates a copy of the doc with `sed`, then checks the guard fails on each mutated copy.
Its first S1 arms started with `^` and paired a folder with ` (` on one line, so they depended on where the doc wrapped its lines.
A reflow of S1 would make a mutation change nothing, and the "mutation changed nothing" guard would fail the suite with no doc defect.
The main check joins the paragraph with `tr`, so only the mutation arms were fragile.

Phase 1 removed the line addresses from the four S1 arms. Audit seats then raised two residuals. Phase 2 fixed the first and left the second.

Fixed in phase 2:
- `s1_no_devices` no longer ends its pattern with a space after the code span.
- A reflow case now wraps the S1 line right after the devices_page span, requires the reflowed doc to pass, and requires the `s1_no_devices` arm to still change it and fail it.
- The reflow case passes its source as an optional fourth argument to `must_fail` (`local src="${4:-$DOC}"`). The audit found an earlier draft read an ambient `SRC` variable. An exported `SRC` that named a missing file made every arm pass with no test, because `sed` wrote an empty copy and `check_doc` failed on it.

Still open:
- With no line address, each arm edits every line of the doc, not only S1. That is harmless because the check reads only S1 and the S12 command. No comment says so, so a maintainer may re-add an address.

What to do next time:
- Write mutation arms as a substitution on one code span with no line anchor and no edge whitespace.
- Keep the "mutation changed nothing" guard. It fails loud, never silent.
- Pass a test helper's inputs as arguments. Do not default them from a generic environment name such as `SRC`.
- Say in a comment why the arms carry no address.

Recurrence in phase 2 (late fix `p2-latefix-1`, new file `tool/module_map_placement.test.sh`): the same defect class appeared in a second guard test, and three residuals stood at the phase 2 tip.
- Arm 8 deletes the exact line `  generated-side logic only (S5)` with `awk '$0 != from'`. That line is the second half of a wrapped bullet in `docs/architecture/02-module-map.md`, so a harmless reflow makes the arm fail with "kept the limit line". The arm should be a substitution on one span, with no line address.
- Arms 8 and 9 compare whole lines with `$0` and never strip CR. The map is CRLF in a Windows checkout (`git ls-files --eol` showed `i/lf w/crlf`), while `section_bullets` strips CR with `tr`. The audit could not run the test, so whether Git Bash awk keeps the CR is unconfirmed. If it does, arm 9 makes a copy equal to the map and fails with "passed the check".
- `check_map` has no case for its last branch, "no bullet limits custom_functions.dart to generated-side logic". Cases 2 to 9 reach seven of the eight early exits. Someone can delete that guard and the suite stays green. The worker's mutation proof said each arm had a changed copy, so it overstated the coverage.
- Count the early exits of the checked function and map one case to each. A proof that says "each arm has a case" needs that count.
- No CI job runs this script, so a red result shows up only at the WAR land gate. See [[an-enforced-by-line-can-name-a-shell-or-node-test-that-no-ci-job-runs-so-ci-stays-green-on-the-drift-it-promises-to-catch]].

Phase 2 grounding: read in the `_refinery` worktree on `integration/standards-enforcement/phase-2` (HEAD `78a76be`, the non-base parent of landed tip `881d1ad`, rung 2 by branch). The arm 8 `awk -v from="  $ONLY" '$0 != from'` line and the missing tenth case were present as described. Verify still present before acting: Grep `kept the limit line` in `tool/module_map_placement.test.sh`.

Locate-cue: verify still present before acting. The `must_fail` helper with its `${4:-$DOC}` source and the `s1_no_devices_reflowed` case are in `tool/standards_fence_doc.test.sh`, read at the phase 2 landed tip.
