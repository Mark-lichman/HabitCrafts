---
name: a-done-when-grep-that-counts-a-yaml-key-by-name-also-counts-the-same-key-in-a-different-section-so-the-count-after-the-specced-edit-is-still-two
description: "A Done when that greps one lint key to count 1 also matches the key in the linter rules, so Task 8 escalated."
metadata:
  type: project
  keywords: [done when, grep -cE, analysis_options, always_declare_return_types, linter rules, analyzer errors, plan defect, escalate, dep-failed, lint promotion]
  provenance: code-verified
  slug: a-done-when-grep-that-counts-a-yaml-key-by-name-also-counts-the-same-key-in-a-different-section-so-the-count-after-the-specced-edit-is-still-two
  phase: 2
  tags: [standards-enforcement, plan-defect, done-when, lint]
  created: 2026-12-25
---

Phase 2 Task 8 (lint promotion) escalated as a plan defect with no edit made. Tasks 9 and 10 then failed as dep-failed, so the phase held and End state 4 (`ENFORCED_BY_OK`) stayed unmet.

The defect:
- The Done when ran `grep -cE '^\s*always_declare_return_types: ' lib/custom_code/analysis_options.yaml` and wanted `1`.
- The key appears twice in that file: once under `linter: rules:` as `always_declare_return_types: true`, and once under `analyzer: errors:` as `always_declare_return_types: warning # count: 0`.
- The slice moves the second line to `error` and says the first "is a different key form and stays". After the specced edit the grep still prints 2.
- Deleting the first line is not a valid fix. The audit read that neither the flutter_lints nor the lints package in the include chain names the rule, so the lint would switch off and the promotion would do nothing.
- The pattern has no way to tell the two sections apart.

Two non-equivalent fixes, for the plan author to choose:
- Keep both lines and change the Done when to count only inside `analyzer: errors:`, or to expect 2.
- Change the linter rules to list form (`- always_declare_return_types`). This breaks the slice's "stays" clause.

What to do next time:
- Run a Done when grep on the unmodified file before dispatch. A key that appears in two sections needs a section-aware check.
- Count a promoted lint with a pattern that includes the new value, such as `always_declare_return_types: error`, not the key alone.
- A plan-defect escalation on one lint task fails every dep-chained task. Plan the lint tasks so a late task does not need the first to land.

Locate-cue: verify still present before acting. Both lines are in `lib/custom_code/analysis_options.yaml` at the phase 2 landed tip (lines 77 and 123), because Task 8 never landed. If Task 8 has since landed, the count has changed.

Follow-up (audit-log read, agent-unverified): the operator rewrote the Task 8 check (plan commit `77015c5`) and relaunched phase 2. The rewritten check passed both audits at pin `4e693d7`. Task 8 then held a second time at pin transfer on a post-audit ace commit, so Tasks 9 and 10 failed as dep-failed again. See [[task-whose-defect-is-already-fixed-at-the-base-escalates-at-pin-transfer]]. A fixed Done when does not guarantee the task lands.

Related: [[a-negated-grep-done-when-passes-when-grep-aborts-so-pair-it-with-a-positive-check]].

> archived 2026-12-26: resolved — moved to archive
