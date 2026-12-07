---
name: a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account
description: A singleton that caches a load must drop a failure and follow the account once its source can fail
metadata:
  type: project
  keywords: [ItemCatalog.load, cached future, static singleton, CourseUnavailable, account switch, owner key, failed load stays cached, course source, offline first launch, LessonCatalog, JpGrammarData]
  provenance: code-verified
  slug: a-static-cached-future-that-reads-a-source-moved-off-the-bundle-keeps-one-failed-load-and-the-first-account
  phase: 5
  tags: [course-material, caching, account, regression, cascading-impact]
  created: 2026-12-05
---

Task 19 of the learning-mastery plan moved course material from the app bundle to the signed-in account.
Before that, a catalog load could not fail in practice. After it, `LessonCatalog.lessons()` and `grammar()` throw `CourseUnavailable` when the user is signed out, offline on first load, or has no course yet.

`LessonCatalog` was given the right guards first: it drops a failed future so the next call retries, and it forgets parsed files when the owner changes.
Two downstream singletons were not: `ItemCatalog.load` in `lib/components/pages/quiet_room_mastery/item_catalog.dart` and `JpGrammarData` in `lib/components/pages/quiet_room_grammar/jp_study_kit.dart`.
At the audit pin, one early failed call, such as the signed-out start route, stayed cached until the app was killed. A second account kept the first account's items.
Three audit seats raised it as Major.

Fix that landed (read at the landed content): `ItemCatalog.load` no longer holds a `??=` future. It keeps `_built`, the catalog with the parsed `grammar` and `lessons` docs it came from. It reuses the catalog only when both docs are `identical` to what `LessonCatalog` holds now.
A failed load throws and stores nothing. It also re-checks `LessonCatalog.source.owner` after the awaits and reloads if the account changed mid-load.
So the key is the identity of the parsed course, not a uid copied into a second cache. A new account parses new docs, and the catalog rebuilds.

Rule: when a plan makes a data source able to fail or vary by account, grep every `static Future` or `??=` cache that reads it, not only the class the slice names.
Prefer one cache owner, and derive downstream caches from the identity of its parsed result.
Test both: a failing source then a working source must succeed, and an owner change must return the new account's items.

Related: [[a-new-state-predicate-must-replace-the-old-status-test-at-every-display-site-not-only-the-pages-the-slice-names]], [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]], [[course-manifest-keys-reach-the-device-cache-path-with-no-name-check]].

Grounding: Read at the `_refinery` worktree of this run (HEAD 3bf9852, the phase integration tip carried unchanged by landed merge 7c84b60; rung 2 by branch). I did not re-read `JpGrammarData`'s fix body. Verify still present before acting: Grep `_built` in `lib/components/pages/quiet_room_mastery/item_catalog.dart`.
