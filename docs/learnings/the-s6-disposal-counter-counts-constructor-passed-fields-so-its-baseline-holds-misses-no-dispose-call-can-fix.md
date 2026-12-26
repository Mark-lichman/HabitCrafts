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

The phase 1 counter followed the plan slice literally. It counted every field of the five released types unless the class called `.dispose()` or `.close()` on it. It printed 9 misses.

Two of the 9 were not owned by their class:
- a `required this.controller` field on the stateless `_Field` widget in the quiet_room_auth login widget
- a constructor-passed `StreamController` (`_Watch.out`) in the quiet_room_mastery `jp_remote.dart`

Clearing those two would need a dispose of an object the class does not own, which is a double-dispose bug. The S6 heading says "Every widget owns what it creates", so the literal count was wider than the rule.

What the phase 2 fix does:
- `_passedIn` in `tool/standards/disposal.dart` returns the fields a constructor receives.
- A `this.x` or `super.x` parameter counts as received.
- An initializer `: _x = x` counts as received, also in the forms `(x)` and `x!`, when `x` is a parameter of that constructor.
- An initializer such as `: _x = x ?? StreamController()` is not skipped, because the class may create the object.
- A mixin declares no constructor, so its set is empty.
- `tool/standards_counts.txt` now reads `disposal 7`.

What to do next time:
- Read 7 as 7 fields the class creates and never releases. Each one is a real missing dispose.
- Before a follow-up plan fixes S6 breaks, run the counter. Do not trust the plan's older 4 of 45 sweep or the old 9.
- The `x ?? Create()` case is documented in the `_passedIn` comment. The test file named in this lesson has no fixture for it at the phase 2 tip, so a later edit to `_fieldName` could skip that form with no test failing.
- The `super.x` fixture in `test/tool/disposal_test.dart` is not valid Dart (a final field with no initializer). The test only parses it, so it passes. A real `super.x` forwards to a field the superclass owns, so that arm fires only on a same-named redeclared field.
- The land gate runs `tool/check_standards_counts.test.sh` on fixture counters only. It does not run the real counter. The `disposal 7` row rests on the CI `standards-checks` job.

Related: [[the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale]], [[in-analyzer-13-class-members-live-under-classdeclaration-body-so-a-worker-that-finds-no-members-getter-needs-no-visitor]].

Locate-cue: verify still present before acting. `_passedIn` is in `tool/standards/disposal.dart` and the `disposal 7` row is in `tool/standards_counts.txt`, both read at the phase 2 landed tip. The `required this.controller` field is in `lib/components/pages/quiet_room_auth/quiet_room_login_widget.dart` and `_Watch(this.out, ...)` is in `lib/components/pages/quiet_room_mastery/jp_remote.dart`.
