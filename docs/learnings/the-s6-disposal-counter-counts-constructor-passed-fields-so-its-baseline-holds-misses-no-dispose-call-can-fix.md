---
name: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
description: "Resolved in phase 2, the S6 disposal counter counted fields the class does not own, and now skips constructor-passed fields."
metadata:
  type: project
  keywords: [disposal counter, S6, owned objects, constructor-passed field, double dispose, baseline, ratchet, StreamController, TextEditingController]
  provenance: agent-unverified
  slug: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
  phase: 1
  tags: [standards-enforcement, resolved, disposal]
  created: 2026-12-25
---

The plan's S6 row said 4 of 45 owned objects were undisposed (sweep at an earlier commit).
The Task 3 counter follows the slice literally: every class field of the five released types counts, unless the class calls `.dispose()` or `.close()` on it.
In phase 1 it printed 9 misses, and the phase 1 gate-audit showed a disposal count of 9.
Two of those misses were not owned by their class:
- a `required this.controller` field on a stateless widget in the quiet_room_auth login widget
- a constructor-passed `StreamController` (`_Watch.out`) in the quiet_room_mastery `jp_remote.dart`

The only way to clear those two is to dispose an object the class does not own, which is a double-dispose bug.
The S6 heading says "Every widget owns what it creates", so the literal count is wider than the rule.

The plan-faithfulness seat raised this as an `ask` with two forks:
1. Keep the literal count and accept constructor-passed fields in the baseline until an exemption or an `// owned elsewhere` marker exists.
2. Narrow the counter to skip a field the constructor receives.

The operator ruled on 2026-12-25 to skip constructor-passed fields, so the counter now prints 7.
Phase 2 took fork 2: `tool/standards/disposal.dart` skips a `this.x` or `super.x` parameter and an initializer-list field set from a constructor argument.
`tool/standards_counts.txt` now records the disposal count as 7.

What to do next time:
- Read each counted miss as a field the class creates and never disposes.
- If a new counter flags an object its class does not own, get a ruling before the baseline is recorded.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. The two field sites come from audit findings at auditSha b6b18917. The gate-audit confirms only the count. Verify `tool/standards/disposal.dart` and the two sites before acting.
