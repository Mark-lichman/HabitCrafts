---
name: a-provisioning-profile-bundle-id-must-strip-the-application-identifier-prefix-not-the-team-id
description: "A profile's bundle id is its application-identifier minus the App ID prefix, which can differ from the team id."
metadata:
  type: project
  keywords: [provisioning profile, bundle id, ApplicationIdentifierPrefix, TeamIdentifier, testflight, PlistBuddy, app id prefix, manual signing]
  provenance: code-verified
  slug: a-provisioning-profile-bundle-id-must-strip-the-application-identifier-prefix-not-the-team-id
  phase: 1
  tags: [ios, testflight, ci]
  created: 2026-12-28
---

A profile's `application-identifier` entitlement starts with the App ID prefix.

For some older App IDs the prefix is not the team id.

The first draft of the TestFlight workflow stripped `"$team."` from that value. On a prefix that differs, the bundle id check then failed with a message that named the wrong cause. The run stopped safely, so the flaw was in the message and not in the signing.

Task 1.5 fixed it in a fix round. The workflow now reads `:ApplicationIdentifierPrefix:0` and strips `"$prefix."`.

Rule: when a script derives a bundle id from a profile, read the prefix key. Never reuse the team id for it.

Locate: `.github/workflows/ios-testflight.yml` (the `install_profile` step, the `prefix=` line and the two `_bundle_id=` echo lines). Verify still present before acting. Read at the phase 1 refinery worktree, integration tip cf227f4, the parent of the landed tip.

Related: [[workflow-scripts-must-sit-in-an-approved-folder]].
