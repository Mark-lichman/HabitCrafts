---
name: hypothesis-a-shift-past-31-bits-is-0-on-the-web-build-so-a-large-int-sentinel-must-fit-in-31-bits
description: "Hypothesis, a left shift by more than 31 bits may be 0 on the web build, so a large sentinel must fit in 31 bits."
metadata:
  type: project
  keywords: [dart2js, web build, left shift, 1 << 40, int sentinel, kNoDueDay, js_number, 32-bit int, VM tests cannot see, no due day]
  provenance: agent-unverified
  slug: hypothesis-a-shift-past-31-bits-is-0-on-the-web-build-so-a-large-int-sentinel-must-fit-in-31-bits
  phase: 4
  tags: [web, dart, gotcha, starter-tree, onboarding]
  created: 2026-12-13
---

Status: hypothesis. Two audit seats read the SDK and no one ran a web build.

In round 1 of Task 12, `proposeStarterTree` placed the tree with a "no due day" sentinel declared as `1 << 40`.
Both seats read the dart2js runtime. Its left shift returns 0 when the shift count is over 31.
They did not read the compile-time constant folder, so the claim rests on the runtime body.
If the sentinel is 0 on the web, every skill is left out, `dueDayForAll` falls back to the current due day, and the "Move the due day to" link repeats the current day.
The Dart VM keeps 64-bit ints, so no VM test can show it. The journey must work on the web and the phone (End state 8).

The fix before land renamed the sentinel to `kNoDueDay = 1 << 30`, made it public, and pinned it in `test/starter_tree_test.dart` with `lessThanOrEqualTo(0x7fffffff)` and "greater than a 100 year day count".
That test is the guard: it fails on the VM if anyone widens the shift.

Rule: in code that runs on the web, keep a "bigger than any real value" int constant inside 31 bits. Write the bound in a test, because a VM test cannot show a 32-bit wrap.
The repo's other large clamp, `1 << 30` in `weeksIn` (`lib/quiet_room/goals/goal_checks.dart`), is safe for the same reason.
Related: [[web-datetime-may-keep-microseconds-on-the-pinned-sdk-so-the-cut-rationale-is-stale]].

Grounding: Read and Grep on the `_refinery` worktree of the onboarding run, HEAD `4b6f24b`, the second parent of the landed merge `503b475` (rung 2). Verify still present before acting: Grep `kNoDueDay` in `lib/quiet_room/goals/starter_tree.dart` and `test/starter_tree_test.dart`. The web behavior itself is not code-verified: referent found, cause not run.
