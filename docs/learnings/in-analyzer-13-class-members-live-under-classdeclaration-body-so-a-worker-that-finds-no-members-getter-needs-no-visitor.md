---
name: in-analyzer-13-class-members-live-under-classdeclaration-body-so-a-worker-that-finds-no-members-getter-needs-no-visitor
description: "In analyzer 13 a class reads its members through body.members, so a visitor for constructors is not needed."
metadata:
  type: project
  keywords: [analyzer 13, ClassDeclaration, body.members, ClassBody, ConstructorDeclaration, AST visitor, tool/standards, parseString, no members getter]
  provenance: code-verified
  slug: in-analyzer-13-class-members-live-under-classdeclaration-body-so-a-worker-that-finds-no-members-getter-needs-no-visitor
  phase: 2
  tags: [standards-enforcement, analyzer, dart-tooling]
  created: 2026-12-25
---

The `analyzer` dev dependency is version 13 in this repo. In that version `ClassDeclaration` has no `members` getter. The members sit one level down, in `ClassDeclaration.body`, which is a `ClassBody` with a public `members` list.

The Task seed-3 worker did not find `members`. It wrote a 15-line `_ConstructorFinder` visitor and walked every method body for each owned field. The simplicity audit seat read the package source, found `body.members`, and a fix commit replaced the visitor with a direct read.

At the landed tip `_passedIn` in `tool/standards/disposal.dart` reads `owner.body.members.whereType<ConstructorDeclaration>()`. A worker report that still names `_ConstructorFinder` is stale.

What to do next time:
- In a Dart counter under `tool/standards/`, read class members as `declaration.body.members`.
- A mixin has no constructor, so check `owner is ClassDeclaration` first and return an empty result for a mixin.
- If a worker says an analyzer API is missing, grep the package source in the pub cache before adding a visitor. The worker report may not match the final code.

Related: [[the-s6-disposal-counter-counts-constructor-passed-fields-so-its-baseline-holds-misses-no-dispose-call-can-fix]], [[the-analyzer-dev-dependency-now-has-four-users-so-a-retire-two-checks-answer-in-the-plan-and-pubspec-is-stale]].

Locate-cue: verify still present before acting. The `owner.body.members` read is in `tool/standards/disposal.dart`, found at the phase 2 landed tip. A change of the `analyzer` version in `pubspec.yaml` can move this API.
