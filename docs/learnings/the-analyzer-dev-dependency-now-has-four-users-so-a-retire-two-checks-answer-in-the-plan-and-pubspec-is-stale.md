---
name: the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale
description: The S11 answer says retire two analyzer checks, but four counters import analyzer
metadata:
  type: project
  keywords: [analyzer, S11, dev dependency, retire dependency, pubspec comment, guardrail, one new package, Dart checks]
  provenance: agent-unverified
  slug: the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale
  phase: 1
  tags: [standards-enforcement, dependency, plan-code-mismatch]
  created: 2026-12-25
---

The plan allows one new package, the `analyzer` dev dependency, tied to an S11 answer.
The plan's answer says: if analyzer goes unmaintained, delete "the two Dart checks", and S4 and S6 fall back to review.
That was true when only the catch-endings (S4) and disposal (S6) counters existed.
Four files under `tool/standards/` now import `package:analyzer`: `catch_endings.dart`, `disposal.dart`, `one_way.dart` (S13) and `unreachable.dart` (S9).
Followed as written, the plan's retirement would leave two counters importing a missing package.

The `dev_dependencies` comment above `analyzer: 13.0.0` in `pubspec.yaml` names S4, S6, S9 and S13, so it is current.
The plan body (`docs/plans/2026-12-23-standards-enforcement.md`, the "One new dev dependency" bullet) was left as written on purpose, because it records the user's 2026-12-23 decision. The tree outranks it.

What to do next time:
- When a plan ties a dependency to a retire-if answer, list the users by grep when each new user lands, not by the plan's count.
- Update the pubspec comment in the task that adds the user.
- When a plan text and the tree disagree, trust the tree and leave the dated decision record alone.

Verify still present before acting: grep `package:analyzer` under `tool/standards/` and read the `analyzer` comment in `pubspec.yaml`.
