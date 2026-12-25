---
name: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
description: "Open ruling, the S6 disposal counter counts fields the class does not own, so some baseline misses cannot be fixed."
metadata:
  type: project
  keywords: [disposal counter, S6, owned objects, constructor-passed field, double dispose, baseline, ratchet, StreamController, TextEditingController]
  provenance: agent-unverified
  slug: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
  phase: 1
  tags: [standards-enforcement, ruling-open, disposal]
  created: 2026-12-25
---

The plan's S6 row said 4 of 45 owned objects were undisposed (sweep at an earlier commit).
The Task 3 counter follows the slice literally: every class field of the five released types counts, unless the class calls `.dispose()` or `.close()` on it.
It printed 9 misses, and the integrated gate-audit shows `disposal 9` in the counts check.
Two of the 9 are not owned by their class:
- a `required this.controller` field on a stateless widget in the quiet_room_auth login widget
- a constructor-passed `StreamController` (`_Watch.out`) in the quiet_room_mastery `jp_remote.dart`

The only way to clear those two is to dispose an object the class does not own, which is a double-dispose bug.
The S6 heading says "Every widget owns what it creates", so the literal count is wider than the rule.

The plan-faithfulness seat raised this as an `ask` with two forks:
1. Keep the literal count and accept constructor-passed fields in the baseline until an exemption or an `// owned elsewhere` marker exists.
2. Narrow the counter to skip a field the constructor receives.

No ruling appears in the audit log, and the escalation list is empty. Treat the question as open.

What to do next time:
- Before a follow-up plan fixes S6 breaks, rule on the fork. Otherwise the plan will try to clear a miss that has no valid fix.
- Do not read 9 as 9 missing dispose calls.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry had HEAD equal to the tip, but its directory was already reaped. The two field sites come from audit findings at auditSha b6b18917. The gate-audit confirms only the count. Verify `tool/standards/disposal.dart` and the two sites before acting.
