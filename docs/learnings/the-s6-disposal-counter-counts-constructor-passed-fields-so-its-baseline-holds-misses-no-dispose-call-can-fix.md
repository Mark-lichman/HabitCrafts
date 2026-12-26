---
name: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
description: "Resolved in phase 2, the S6 disposal counter now skips constructor-passed fields and the baseline reads 7."
metadata:
  promoted: dev/2026-12-25-standards-enforcement@phase-1
  type: project
  keywords: [disposal counter, S6, owned objects, constructor-passed field, double dispose, baseline, ratchet, StreamController, TextEditingController, this.x, super.x, _passedIn]
  provenance: code-verified
  slug: the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix
  phase: 2
  tags: [standards-enforcement, resolved, disposal]
  created: 2026-12-25
---

Resolved in phase 2. The operator ruled on 2026-12-25 to skip a field the constructor receives.

Rule: S6 counts only objects a class creates. A field the constructor receives belongs to the caller, so disposing it would be a double-dispose bug. The S6 heading says "Every widget owns what it creates".

The phase 1 counter counted every field of the five released types and printed 9. Two were passed in: `required this.controller` on `_Field` in `lib/components/pages/quiet_room_auth/quiet_room_login_widget.dart`, and `_Watch(this.out, ...)` in `lib/components/pages/quiet_room_mastery/jp_remote.dart`.

Fixed in `_passedIn` in `tool/standards/disposal.dart`. A `this.x` or `super.x` parameter, or an initializer such as `: _x = x`, counts as received. An initializer such as `: _x = x ?? StreamController()` is not skipped, because the class may create the object. `test/tool/disposal_test.dart` now has a fixture for that case. `tool/standards_counts.txt` reads `disposal 7`.

How to apply:
- Read 7 as 7 fields the class creates and never releases. Each one is a real missing dispose.
- Before a follow-up plan fixes S6 breaks, run the counter. Do not trust the plan's older 4 of 45 sweep or the old 9.
- The `super.x` fixture in `test/tool/disposal_test.dart` (`_Child`) is not valid Dart, since its final field has no initializer. The test only parses it, so it passes.
- The land gate runs `tool/check_standards_counts.test.sh` on fixture counters only. The `disposal 7` row rests on the CI `standards-checks` job.

Related: [[the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale]], [[in-analyzer-13-class-members-live-under-classdeclaration-body-so-a-worker-that-finds-no-members-getter-needs-no-visitor]].
