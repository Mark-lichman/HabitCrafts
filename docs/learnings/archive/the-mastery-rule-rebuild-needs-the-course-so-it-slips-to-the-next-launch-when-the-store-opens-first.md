---
name: the-mastery-rule-rebuild-needs-the-course-so-it-slips-to-the-next-launch-when-the-store-opens-first
description: A rebuild that fails for want of a course waited for the next launch until phase 6 added a same-run retry
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-5
  type: project
  keywords: [upgradeMasteryRule, sharedJpStore, _sharedStore, rebuildForMasteryRule, ItemCatalog.load, CourseUnavailable, mastery rule flag, offline first launch, signed out, open question, retry same run]
  provenance: code-verified
  slug: the-mastery-rule-rebuild-needs-the-course-so-it-slips-to-the-next-launch-when-the-store-opens-first
  phase: 5
  tags: [course-material, mastery, startup-order, open-question]
  created: 2026-12-05
---

Task 3 added a one-time rebuild of cached item states from the log when the mastery rule changes. `upgradeMasteryRule` in `lib/components/pages/quiet_room_mastery/jp_store_sqlite.dart` runs it on the first open of the shared store. It loads the item catalog with `ItemCatalog.load()`.
Before Task 19 that load read the bundle and could not fail. After it, the load reads the signed-in account's course and throws `CourseUnavailable` when the user is signed out or offline before the first course load.

`upgradeMasteryRule` catches the error, reports it and leaves the flag unset. The store still opens. But `sharedJpStore` caches the open future in `_sharedStore`, so no later call in the same run retries the rebuild.
Screens read the pre-rebuild states until the next app launch. The code comment says it "tries again on the next open", which means the next launch, not the next screen.

Impact is low if Phase 1 builds already set the flag on Mark's devices. It matters for a new device, or after a rule change.
The cascading-impact seat asked the operator one question and got no answer in the phase record: retry in the same run once a course loads, or accept the next-launch wait. It was open at phase 5 (see the phase 6 note below).

Resolved in phase 6 (Task 31, landed tip `af7da29`): the operator question is answered by a same-run retry. `sharedJpStore` now starts `_retryMasteryRule` when `upgradeMasteryRule` returns `MasteryRuleUpgrade.noCourse`. The loop waits 15 seconds, doubling to a 5 minute cap (`masteryRuleRetryWait`), and any later `sharedJpStore` call wakes it early. It stops when the rebuild is done, fails for another reason, or the shared store is replaced. Test: `test/mastery_rebuild_retry_test.dart`.
Residual (audit nit, read at the tip): `upgradeMasteryRule` sets `noCourse` when the lookup closure throws for any reason. A JSON parse error in the course therefore also gets the quiet retry, and each retry reloads the course because `ItemCatalog.load` stores nothing on failure. The cost is small because of the backoff cap. Narrow it to `CourseUnavailable` if a broken course file ever loops noisily.

Rule: when a startup step moves its data source from the bundle to the account, list every first-open job that reads that source. Decide whether each one retries in the same run or may wait.

Related: [[a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account]].

Grounding: Read at the `_refinery` worktree of this run (HEAD 3bf9852, the phase integration tip carried unchanged by landed merge 7c84b60; rung 2 by branch). Verify still present before acting: Grep `upgradeMasteryRule` in `lib/components/pages/quiet_room_mastery/jp_store_sqlite.dart`.

> archived 2026-12-14: resolved — moved to archive
