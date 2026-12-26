---
name: the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale
description: "The plan's S11 answer for analyzer says retire two Dart checks, but four counters import analyzer."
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
The recorded answer says: if analyzer goes unmaintained, delete "the two Dart checks" and their counts, and S4 and S6 fall back to review.
That was true when only the catch-endings (S4) and disposal (S6) counters existed.
Tasks 4 and 6 then added `tool/standards/one_way.dart` (S13) and `tool/standards/unreachable.dart` (S9), each importing analyzer.
Followed as written, the retirement would leave two counters importing a missing package.

The polish task widened the `pubspec.yaml` comment to name S4, S6, S9 and S13.
The plan body line (`docs/plans/2026-12-23-standards-enforcement.md`, near line 50) was left as written on purpose, because it records the user's 2026-12-23 decision. The tree outranks it.
Audit recorded this as a rung conflict, with the committed tree as the higher authority.

What to do next time:
- When a plan ties a dependency to a retire-if answer, list the users by grep when each new user lands, not by the plan's count.
- Update the pubspec comment in the task that adds the user. Here the polish task did it after the fact.
- When a plan text and the tree disagree, trust the tree and leave the dated decision record alone.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. The four importers come from the audit finding at auditSha 40ddfbc9. Verify with a grep for `package:analyzer` under `tool/standards/` before acting.
