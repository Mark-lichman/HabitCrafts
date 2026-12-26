---
name: a-task-that-de-mirrors-counts-from-one-doc-leaves-the-same-magnitudes-in-the-module-map-the-testing-readme-and-a-seam-comment
description: "Task 9 dropped dated counts from standards.md, and four other sites still state counts that no check binds."
metadata:
  type: project
  keywords: [de-mirror, count claim, S8, module map, 9 action blocks, 25 pure functions, 63,000 lines, seam file, snapshot rot, testing README, magnitude]
  provenance: code-verified
  slug: a-task-that-de-mirrors-counts-from-one-doc-leaves-the-same-magnitudes-in-the-module-map-the-testing-readme-and-a-seam-comment
  phase: 2
  tags: [standards-enforcement, docs, snapshot-rot, s8]
  created: 2026-12-25
---

S8 of `docs/standards.md` says a claim of a count or a state ships with the command that checks it.
Phase 2 Task 9 removed the dated line counts from `docs/standards.md` (the split 92,334 minus 28,603) and gave the measure as a command.
The same kind of claim stayed in four other places, each with no command and no check:
- `lib/custom_code/analysis_options.yaml` line 14 says the root file governs "~63,000 lines of FlutterFlow" output. That is the figure Task 9 dropped from the doc.
- `docs/architecture/02-module-map.md` line 24 says "9 action blocks" and line 25 says "25 pure functions".
- `docs/testing/README.md` line 47 says "the 25 functions in `lib/flutter_flow/custom_functions.dart`".

Audit seats marked the seam comment `note`. The late-fix pass left the module map and README counts "for a ruling" and did not change them.
Each is a snapshot that goes stale when a function or block is added.

What to do next time:
- When a task de-mirrors a count in one file, grep the count's number and its noun across `docs/`, `lib/` comments and `tool/` before you close the task. Do the same for the sibling number in the same sentence.
- Reword the line without the number, or add the command that measures it.
- The red-team file `docs/red-team/2026-12-23-navigation-and-journeys.md` line 56 already offered the choice: de-mirror every architecture count, or state that the module map counts are deferred and may be stale.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]].

Locate-cue: verify still present before acting. Each line above was read in the `_refinery` worktree on `integration/standards-enforcement/phase-2` (HEAD `78a76be`, the non-base parent of landed tip `881d1ad`, rung 2 by branch). That "no check binds these counts" comes from the late-fix pass note, and I did not search `test/` for a binding.
