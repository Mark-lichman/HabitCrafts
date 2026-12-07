---
name: closing-the-old-goals-rules-in-the-first-rules-deploy-breaks-older-builds-and-the-export-must-stay-off-the-client-bucket
description: The old goals collection closes with the first rules deploy, not when the export and delete run
metadata:
  type: project
  keywords: [goals collection, retire, firestore.rules, rules deploy, version skew, older build, Create Habit, export bucket, deploy.md, admin-exports, jp_goals]
  provenance: code-verified
  slug: closing-the-old-goals-rules-in-the-first-rules-deploy-breaks-older-builds-and-the-export-must-stay-off-the-client-bucket
  phase: 4
  tags: [deploy, firestore-rules, version-skew, security, docs]
  created: 2026-12-05
---

Task 18 retired the old top-level `goals` collection. `firebase/firestore.rules` now holds `match /goals/{document} { allow read, write: if false; }`, and the new owner-only `users/{uid}/jp_goals` rules sit in the same file.

Rules deploy whole (`firebase deploy --only firestore:rules,storage`). So the first rules deploy of this release closes `goals`, and the operator cannot hold that back. A build older than this release reads `goals` on home and profile, and its Create Habit runs a goals query before its habit write. After the deploy those screens show a spinner and habit creation stops, until the phone updates.
The first draft of `docs/deploy.md` listed "deploy the rules" as a step to run only once every device had updated. That was false. The fix moved it out of the gated list. Only the export, the check and the delete wait for the release to reach every device.
The audit left one operator question open: close in the first rules deploy as built, or keep `goals` open for one release and close it at the retirement step. The record shows no ruling.

Export security: the first draft exported to the default Firebase Storage bucket. `firebase/storage.rules` gives every signed-in user read there, so the export of every user's old goals would be readable by any signed-in client. The doc now exports to `gs://tiny-habits-jf61nl-admin-exports`, outside Firebase Storage, and removes the export after the delete.
Rule: when a doc orders deploy steps, check which step the tooling cannot split. When data leaves a locked collection, check who can read the destination.

Also found: two `goals` composite indexes in `firebase/firestore.indexes.json` were dead config after the queries went. The close-out sweep removed them, and none remain at the tip.

Verify still present before acting: Read `firebase/firestore.rules` lines 61 to 62 and the "Retiring the old `goals` collection" section of `docs/deploy.md` @ phase 4. Read on the `_refinery` worktree (HEAD `fad19b2`, same tree as the landed tip, rung 2).
Related: [[land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools]].
