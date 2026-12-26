---
name: a-done-when-command-that-calls-bare-pytest-exits-127-in-the-refiner-shell-so-use-the-venv-python
description: Task 28 escalated because its done-when ran bare pytest, which is not on the refiner PATH
metadata:
  type: project
  keywords: [pytest command not found, exit 127, done-when, assert-done-when, pipeline/.venv/Scripts/python, venv, refiner PATH, done-unmet, dep-failed, Task 28]
  provenance: code-verified
  slug: a-done-when-command-that-calls-bare-pytest-exits-127-in-the-refiner-shell-so-use-the-venv-python
  phase: 6
  tags: [plan-mismatch, tooling, done-when, windows]
  created: 2026-12-05
---

The plan's Task 28 `Done when:` line is `pytest pipeline/jp/tests`. The refiner runs it in a bare shell. The log says `pytest: command not found`, and `assert-done-when` exits 127, which routes to done-unmet.
Pytest exists only in `pipeline/.venv/Scripts/`. The same 234 tests passed (32 skipped) at the task tip with `pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests -q`, and the gate itself was green. The task did not merge.

Evidence trail: the done-when log gives the 127 verbatim. The merge seat reported the tests passing through venv python. Its two reports disagree on whether a venv-first PATH helps the bare command, so do not rely on a PATH fix. The seat made no edit, rebase or commit, so it did not cause the failure.

Cost: Task 28 escalated, so Tasks 20, 21 and 22 all became `dep-failed`. The whole course-removal chain held on a command spelling.

The plan already uses the safe form on another `Done when:` line (`pipeline/.venv/Scripts/python -m pytest pipeline/jp/tests -q`). End state 10 and the backstop 6 runner text also say bare `pytest`, but those are checks for a person, not floors.

Rule: write every `Done when:` that needs a Python tool as `pipeline/.venv/Scripts/python -m <tool>`. Grep the plan for bare `pytest` before launch.

Related: [[test-floor-pattern-needs-leading-star-for-nested-pytest]], [[packaging-floor-script-hangs-in-windows-git-bash-when-its-file-list-heredoc-nears-64-kib]].

Grounding: read at the `_refinery` worktree whose branch ref equals the landed tip 4ba73de (rung 2). Verify still present before acting: Grep `pytest` in `docs/plans/2026-11-30-learning-mastery-build.md` (the bare form sits at the Task 28 Done when line).

> archived 2026-12-26: resolved — moved to archive
