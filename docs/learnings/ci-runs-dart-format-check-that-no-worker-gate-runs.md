---
name: ci-runs-dart-format-check-that-no-worker-gate-runs
description: CI fails on unformatted Dart but the worker gate never runs dart format, so every task drifted
metadata:
  type: project
  keywords: [dart format, set-exit-if-changed, analyze-and-test, CI red, formatting drift, worker gate, End state 15, End state 13, 80 columns, phase close sweep, phaseClose, test name split-argument form]
  provenance: code-verified
  slug: ci-runs-dart-format-check-that-no-worker-gate-runs
  phase: 7
  tags: [ci, gate, recurring, jp-sync]
  created: 2026-11-19
---

`.github/workflows/ci.yml` runs `dart format --output=none --set-exit-if-changed .` in the `analyze-and-test` job.
The worker gate lists `flutter test`, `flutter analyze`, `pytest` and the rules tests. It has no format step, so a local green run does not show the red CI step.

Still live on main (2026-12-26): the CI step is there, and `docs/plans/2026-12-19-navigation-and-journeys.md` still records that no worker gate runs it.

Recurred in six phases across the jp-sync and lessons-and-learning-tree plans. Auditors raised it as Minor or Major on new test files and on fix commits. A fix round that adds a long test name re-creates the drift. An "Ignore for now" list carried it forward instead of fixing it. No auditor ran the formatter, so each red was inferred from column counts. The last known site (a test name in `test/daily_practice_test.dart`) is now in the split-argument form.

Rule: run `dart format --output=none --set-exit-if-changed .` before every commit, and add it to the worker gate list.
Run the check after every fix commit, not just the first.
When a phase has several seeds on one test file, put one `dart format` commit after the last merge. A phase-close sweep should format the whole tree once as its own commit.
Beware a stand-alone format commit on a file a sibling task also edits: see [[a-task-edit-to-a-file-a-sibling-task-owns-conflicts-at-pin-transfer]].
An empty late-fix diff for a format fix is a valid no-op, not a failure.
The repo's formatted form for an overflowing test name is the split-argument form: the name on its own line, then `(tester) async {` or `() {`.

Verify still present before acting: the `dart format` step in `.github/workflows/ci.yml` (`analyze-and-test` job).

## Comment width (merged 2026-12-25)
`dart format` never reflows comments, so no gate catches a long comment line. When a commit or report claims a comment width limit, grep `^.{101,}$` over every file the phase touched and trust the hits, not the claim. Merged from [[a-claimed-comment-width-limit-needs-a-grep-because-dart-format-leaves-comments-alone]].
