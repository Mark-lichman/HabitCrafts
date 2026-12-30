---
name: the-phones-installed-build-can-sit-above-the-plans-base-build-so-a-bump-to-83-was-refused-as-a-downgrade-until-the-build-moved-to-92
description: "The plan named base build 82 from main, but the phone ran build 91, so +83 was a downgrade and the release moved to +92."
metadata:
  type: project
  keywords: [build number, versionCode, INSTALL_FAILED_VERSION_DOWNGRADE, adb install -r, pubspec version, 1.4.4-trees+92, phone build, release bump, live base, quietroom]
  provenance: code-verified
  slug: the-phones-installed-build-can-sit-above-the-plans-base-build-so-a-bump-to-83-was-refused-as-a-downgrade-until-the-build-moved-to-92
  phase: 6
  tags: [release, pubspec, phone-build, plan-mismatch]
  created: 2026-12-30
---

The plan took its live base from main: `1.4.3-sheets+82`. Task 6.1 bumped to `1.4.4-trees+83`.

The operator's phone ran `com.reddevinc.habitcrafts.quietroom` at versionCode 91 (1.4.3-sheets). Hand builds for the phone had pushed it above main's pubspec build.

Android refuses `adb install -r` of a lower versionCode. Build 83 was below 91, so the install was refused as a downgrade. The operator then ruled the version to `1.4.4-trees+92`, and seed-4 landed it.

Rule: the base build in a plan is main's pubspec, not the phone. Before a release bump, read the installed versionCode on the phone and pick a build above both. The phone number is the higher floor when hand builds ran since the last release.

Evidence: the version and the test comment are read at the landed tip. The refusal message itself is from the test comment and the audit adjudication, and was not re-run by this seat.

Test shape that landed: `test/release_trees_test.dart` asserts the version triple is above the base triple, the build is above the base build, and the build is above the phone's installed build. It never asserts "base plus one", so a later release keeps it green (see [[a-test-that-pins-the-pubspec-patch-to-the-base-plus-one-turns-red-at-the-next-release-bump-so-compare-the-version-triple-instead]]).

The constant for the phone build is a floor snapshot, not a truth. At the next release, raise it to the then-installed versionCode, or the test guards a stale number.

Related: [[hypothesis-pip-reporting-from-versions-none-means-the-provision-step-could-not-reach-the-index-so-task-6-1-was-env-blocked-and-the-release-rows-stayed-open]] holds the earlier 6.1 history that recorded +83.

Locate cue: verify still present before acting. `pubspec.yaml` (`version: 1.4.4-trees+92`) and `test/release_trees_test.dart` (`_phoneInstalledBuild`, `_baseBuild`) @ phase 6.

Grounding: rung 2. The `_refinery` worktree of this run had HEAD equal to the landed tip 8dcac4d.
