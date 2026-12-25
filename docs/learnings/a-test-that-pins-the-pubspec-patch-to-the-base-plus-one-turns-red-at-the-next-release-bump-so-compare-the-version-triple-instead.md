---
name: a-test-that-pins-the-pubspec-patch-to-the-base-plus-one-turns-red-at-the-next-release-bump-so-compare-the-version-triple-instead
description: "A release test that needs the patch to equal base plus one fails at the next bump, so it should compare the version triple."
metadata:
  type: project
  keywords: [pubspec version, version bump test, patch equals base plus one, compare triple, release test, build number, navigation_docs_test, brittle test]
  provenance: code-verified
  slug: a-test-that-pins-the-pubspec-patch-to-the-base-plus-one-turns-red-at-the-next-release-bump-so-compare-the-version-triple-instead
  phase: 10
  tags: [tests, release, pubspec, brittle-test]
  created: 2026-12-25
---

Plan Task 16 bumps `pubspec.yaml` above the live base 1.4.2+71, and a test checks the bump. The first draft asserted `patch == _basePatch + 1` and checked the build with `greaterThan`.

That test passes for 1.4.3-sheets+82. It fails for any later release such as 1.4.4 or 1.5.0, with a message about the next free patch. The bump is right and the test is stale. The audit raised it twice (Minor, rounds 1 and 2).

Fix that landed: compare the parsed (major, minor, patch) triple to the base triple with `_compareTriple` and require it to be greater. Keep `greaterThan` for the build, and keep the pre-release tag form check. The test still fails when the pubspec is not bumped, and it survives a later bump.

Rule: a "was bumped" test must assert "above the base", never "base plus one". Any release test that pins an exact next value breaks the next unrelated release.

Locate cue: verify still present before acting. Found at `test/navigation_docs_test.dart` (`_compareTriple`, the constants `_basePatch` and `_baseBuild`) @ phase 10. The base constants stay at 1.4.2+71 because that is the live base the plan names.

Grounding: read from the `_refinery` worktree of this run, whose HEAD equals the landed tip 1ca6c06 (rung 2).
