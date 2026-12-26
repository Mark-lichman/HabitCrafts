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

Rules deploy whole (`firebase deploy --only firestore:rules,storage`). So the release's first rules deploy closes the old top-level `goals` collection, and the operator cannot hold that back.
A build older than the release reads `goals` on home and profile, and its Create Habit runs a goals query before its habit write. After the deploy those screens spin and habit creation stops until the phone updates.
Only the export, the check and the delete can wait for every device to update.

Export security: `firebase/storage.rules` lets every signed-in user read the default Firebase Storage bucket (`allow read: if signedIn() && top != 'users'`). An export of every user's goals must not land there.

Rule: when a doc orders deploy steps, check which step the tooling cannot split. When data leaves a locked collection, check who can read the destination.

Landed in phase 4: `firebase/firestore.rules` holds `match /goals/{document} { allow read, write: if false; }` next to the owner-only `users/{uid}/jp_goals` rules. The "Retiring the old `goals` collection" section of `docs/deploy.md` keeps the rules deploy out of the gated steps, exports to `gs://tiny-habits-jf61nl-admin-exports`, and removes the export after the delete. The dead `goals` indexes are gone from `firebase/firestore.indexes.json`.

Open: the audit asked whether to keep `goals` open for one release and close it at the retirement step instead. No ruling is on record.

Related: [[land-gate-runs-rules-emulator-tests-without-the-pinned-firebase-tools]].
